extends Node
## The ENet host owns all flight state and assigns a pilot slot to each guest.

const PolishNightmare = preload("res://scripts/polish_nightmare.gd")
const Directory = preload("res://scripts/lobby_directory.gd")
const LanDiscovery = preload("res://scripts/lan_discovery.gd")

signal changed
signal partner_lost
signal phase_received(revision: int, data: Dictionary)
signal frame_received(revision: int, data: Array)
signal pause_requested
signal dock_requested(peer_id: int, revision: int, action: String, item: String)
signal dock_received(revision: int)

enum { OFFLINE, HOST, GUEST }
const PORT = 30741
const MAX_PILOTS = 4
const PROTOCOL = "NW11"
const MAX_FRAME_BYTES = 524288
const FRAME_CHUNK_BYTES = 1000
const FRAME_COMPRESSION = FileAccess.COMPRESSION_ZSTD
const SERVER = 1

var mode = OFFLINE
var note = ""
var polish_nightmare = false
var running = false
var profile_path = "user://online.cfg"
var profile_id = ""
var pilot_name = "Pilot"
var address = ""
var port = PORT
var friends = {}
var local_loadout = []
var local_preferences: Dictionary = {}
var local_ready = false
var guests = {}
var roster: Array = []
var flight_peers: Array = []
var directory = Directory.new()
var directory_url = ""
var public_lobby = false
var lan_available = false
var _lan = LanDiscovery.new()

# The first wingmate is the default for the existing friend actions.
var partner_id: int:
	get: return SERVER if mode == GUEST and has_partner() else (guests.keys()[0] if not guests.is_empty() else 0)
var partner_name: String:
	get: return member(partner_id).get("name", "")
var partner_ready: bool:
	get: return member(partner_id).get("ready", false)
var friend_request: String:
	get: return member(partner_id).get("friend_request", "")

var _peer: ENetMultiplayerPeer
var _pending = {}
var _host = {}
var _room_key = ""
var _listing_key = ""
var _join_key = ""
var _expected_host = ""
var _join_address = ""
var _join_port = PORT
var _allow_public = false
var _challenge_key = ""
var _flight_revision = 0
var _pause_revision = 0
var _deadline = 0
var _closing = false
var _departures_pending = false
var _frame_serial = 0
var _partial_serial = -1
var _partial_offset = 0
var _partial_frame := PackedByteArray()
var _match_queue: Array = []
var _matching = false
var _search_revision = 0

func _ready():
	if OS.has_feature("web"):
		set_process(false)
		return
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected_to_server)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)
	var data = ConfigFile.new()
	data.load(profile_path)
	profile_id = data.get_value("profile", "id", "")
	if not _is_key(profile_id):
		profile_id = _new_key()
	pilot_name = _clean_name(data.get_value("profile", "name", "Pilot"))
	address = data.get_value("profile", "address", local_address())
	port = clampi(data.get_value("profile", "port", PORT), 1024, 65535)
	directory_url = data.get_value("profile", "directory", ProjectSettings.get_setting("nightwake/online/directory_url", ""))
	add_child(directory)
	directory.status_changed.connect(changed.emit)
	var saved = data.get_value("profile", "friends", {})
	if saved is Dictionary:
		for id in saved:
			var friend = saved[id]
			if id is String and _is_key(id) and friend is Dictionary:
				var token = friend.get("token", "")
				var endpoint = friend.get("address", "")
				var endpoint_port = friend.get("port", PORT)
				if token is String and _is_key(token) and endpoint is String and endpoint_port is int:
					friends[id] = {"name": _clean_name(friend.get("name", "")), "token": token,
						"address": endpoint if _is_address(endpoint) else "", "port": clampi(endpoint_port, 1024, 65535)}


func _exit_tree():
	if _peer != null:
		_peer.close()

func _process(_dt):
	var now := Time.get_ticks_msec()
	if _deadline != 0 and now >= _deadline:
		_join_failed("Connection timed out. Check the address and the host's UDP port.")
	for id in _pending.keys():
		if now >= _pending[id].deadline:
			_pending.erase(id)
			_peer.disconnect_peer(id)
	if mode == HOST and public_lobby:
		var pilots := 1 + guests.size()
		var available := not running and pilots < MAX_PILOTS
		_lan.poll(PROTOCOL,pilot_name,port,pilots,available)
		directory.advertise(directory_url,PROTOCOL,pilot_name,port,pilots,available,_listing_key)

func local_address() -> String:
	for candidate in IP.get_local_addresses():
		if candidate.count(".") == 3 and not candidate.begins_with("127.") and not candidate.begins_with("169.254."):
			return candidate
	return "127.0.0.1"

func save_profile(display_name: String, endpoint: String, endpoint_port: int):
	pilot_name = _clean_name(display_name)
	address = endpoint
	port = endpoint_port
	var data = ConfigFile.new()
	data.set_value("profile", "id", profile_id)
	data.set_value("profile", "name", pilot_name)
	data.set_value("profile", "address", address)
	data.set_value("profile", "port", port)
	data.set_value("profile", "friends", friends)
	data.set_value("profile", "directory", directory_url)
	if data.save(profile_path) != OK:
		note = _localized("Your online profile could not be saved.")


func has_partner() -> bool:
	return not _host.is_empty() if mode == GUEST else not guests.is_empty()

func member(id: int) -> Dictionary:
	return _host if mode == GUEST and id == SERVER else guests.get(id, {})

func is_friend(id := 0) -> bool:
	var pilot := member(partner_id if id == 0 else id)
	return pilot.get("authenticated", false) and friends.has(pilot.profile)

func invite_code() -> String:
	return "%s|%s|%d|%s|%s" % [PROTOCOL, address, port, profile_id, _room_key]

func host(endpoint: String, endpoint_port: int, listed := false) -> bool:
	if mode != OFFLINE:
		return false
	if not _is_address(endpoint) or endpoint_port < 1024 or endpoint_port > 65535:
		_set_note("Enter a host IP address or hostname and a UDP port from 1024 to 65535.")
		return false
	var transport := ENetMultiplayerPeer.new()
	if transport.create_server(endpoint_port, MAX_PILOTS - 1) != OK:
		_set_note(_localized("Could not host on UDP port %d. Try a different port.") % endpoint_port)
		return false
	_peer = transport
	_room_key = _new_key()
	_listing_key = _new_key()
	mode = HOST
	public_lobby = listed
	lan_available = listed and _lan.listen()
	note = _localized("Lobby open. Copy the invite and share it with your wingmate.")
	save_profile(pilot_name, endpoint, endpoint_port)
	if multiplayer is SceneMultiplayer:
		multiplayer.server_relay = false
	multiplayer.multiplayer_peer = _peer
	_publish_roster()
	return true

func join_invite(code: String) -> bool:
	var parts = code.strip_edges().split("|")
	if parts.size() != 5 or not _is_key(parts[3]) or not _is_key(parts[4]) or not parts[2].is_valid_int():
		_set_note("Paste the full invite code from your wingmate's lobby.")
		return false
	if parts[0] != PROTOCOL:
		_set_note("This invite uses a different version of Nightwake.")
		return false
	return _join(parts[1], parts[2].to_int(), parts[3], parts[4])

func join_friend(id: String) -> bool:
	if not friends.has(id):
		return false
	var friend = friends[id]
	if friend.address.is_empty():
		_set_note("Join this friend with an invite code the first time they host.")
		return false
	return _join(friend.address, friend.port, id, "")

func join_address(endpoint: String, endpoint_port: int) -> bool:
	return _join(endpoint, endpoint_port, "", "", true)

func find_public(random := false):
	if mode != OFFLINE or _matching:
		return
	_matching = true
	_search_revision += 1
	var attempt: int = _search_revision
	_set_note("Searching for public servers…")
	directory.rooms.clear()
	var response: Dictionary
	if directory_url.is_empty():
		response = await _lan.search(get_tree(),PROTOCOL)
	else:
		response = await directory.search(directory_url,PROTOCOL)
	if attempt != _search_revision:
		return
	_matching = false
	if not response.get("ok", false):
		_set_note(response.get("error", "Could not reach the public server directory."))
		return
	var rooms: Array = response.rooms
	if rooms.is_empty():
		_set_note("No public servers have open seats right now.")
		return
	if random:
		rooms.shuffle()
		_match_queue = rooms
		_join_next_public()
	else:
		directory.rooms = rooms
		_set_note("Select a public server to join.")

func is_searching() -> bool:
	return _matching

func _join_next_public():
	_matching = false
	while not _match_queue.is_empty():
		var room: Dictionary = _match_queue.pop_back()
		if _join(room.address, room.port, "", "", true, 3000):
			return
	_set_note("Could not join an open public server. Refresh the list and try again.")

func _join(endpoint: String, endpoint_port: int, host_id: String, key: String, open := false, timeout := 12000) -> bool:
	if mode != OFFLINE:
		return false
	if not _is_address(endpoint) or endpoint_port < 1024 or endpoint_port > 65535:
		_set_note("Enter a valid server address and UDP port.")
		return false
	var transport := ENetMultiplayerPeer.new()
	if transport.create_client(endpoint, endpoint_port) != OK:
		_set_note(_localized("Could not reach %s. Check the host address.") % endpoint)
		return false
	_peer = transport
	_join_key = key
	_expected_host = host_id
	_join_address = endpoint
	_join_port = endpoint_port
	_allow_public = open
	mode = GUEST
	_deadline = Time.get_ticks_msec() + timeout
	note = _localized("Connecting to %s…") % endpoint
	save_profile(pilot_name, address, port)
	if multiplayer is SceneMultiplayer:
		multiplayer.server_relay = false
	multiplayer.multiplayer_peer = _peer
	changed.emit()
	return true

func close(message := "", retry := false):
	var had_partner := has_partner()
	_closing = true
	if public_lobby:
		directory.withdraw(directory_url, PROTOCOL, port, _listing_key)
	if not retry:
		_match_queue.clear()
		_matching = false
		_search_revision += 1
	if _peer != null:
		_peer.close()
		multiplayer.multiplayer_peer = null
	_peer = null
	mode = OFFLINE
	public_lobby = false
	lan_available = false
	_lan.close()
	_departures_pending = false
	_partial_frame.clear()
	_room_key = ""
	_join_key = ""
	_expected_host = ""
	_join_address = ""
	_challenge_key = ""
	_pending.clear()
	_host.clear()
	guests.clear()
	roster.clear()
	end_flight()
	_deadline = 0
	note = _localized(message)
	_closing = false
	if had_partner:
		partner_lost.emit()
	changed.emit()

func start_flight(crew: Array):
	running = true
	flight_peers = [SERVER]
	for profile in crew:
		for id in guests:
			if guests[id].profile == profile:
				flight_peers.append(id)
				break
	_peer.refuse_new_connections = true
	reset_controls()

func end_flight():
	running = false
	flight_peers.clear()
	if mode == HOST:
		_peer.refuse_new_connections = false
	for pilot in guests.values():
		pilot.ready = false
	local_ready = false
	_flight_revision = 0
	_pause_revision = 0
	reset_controls()

func crew_profiles() -> Array:
	return guests.values().map(func(pilot): return pilot.profile)

func pilot_slot(id: int) -> int:
	return flight_peers.find(id)

func controls(slot: int) -> Dictionary:
	if slot <= 0 or slot >= flight_peers.size():
		return {}
	return guests.get(flight_peers[slot], {}).get("controls", {})

func reset_controls():
	for pilot in guests.values():
		pilot.controls = {}

func refresh_roster():
	if mode == HOST:
		_publish_roster()

func _publish_roster():
	roster = [{"id": SERVER, "name": pilot_name, "loadout": local_loadout, "ready": true}]
	for id in guests:
		var pilot: Dictionary = guests[id]
		roster.append({"id": id, "name": pilot.name, "loadout": pilot.loadout, "ready": pilot.ready})
	for id in guests:
		_receive_roster.rpc_id(id, roster)
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func _receive_roster(pilots: Array):
	if mode == GUEST and has_partner() and pilots.size() <= MAX_PILOTS:
		roster = pilots
		if not running: changed.emit()

func _peer_connected(id: int):
	if mode == HOST:
		_pending[id] = {"deadline": Time.get_ticks_msec() + 8000, "challenge": _new_key()}

func _peer_disconnected(id: int):
	if _closing or mode != HOST:
		return
	_pending.erase(id)
	if not guests.has(id):
		return
	note = _localized("%s left the lobby.") % guests[id].name
	guests.erase(id)
	if not _departures_pending:
		_departures_pending = true
		_finish_departures.call_deferred()

func _finish_departures():
	if not _departures_pending: return
	_departures_pending = false
	if running: partner_lost.emit()
	else: _publish_roster()

func _join_failed(message: String):
	var retry := not _match_queue.is_empty()
	close(message, retry)
	if retry:
		_matching = true
		_retry_public.call_deferred(_search_revision)

func _retry_public(attempt: int):
	if _matching and attempt == _search_revision:
		_join_next_public()

func _connected_to_server():
	if mode == GUEST:
		_knock.rpc_id(SERVER)

func _connection_failed():
	if mode == GUEST and not _closing:
		_join_failed("Connection failed. Check the server address and UDP port.")

func _server_disconnected():
	if mode == GUEST and not _closing:
		_join_failed("The host disconnected.")

@rpc("any_peer", "call_remote", "reliable")
func _knock():
	var sender := multiplayer.get_remote_sender_id()
	if mode == HOST and _pending.has(sender):
		_challenge.rpc_id(sender, _pending[sender].challenge)

@rpc("authority", "call_remote", "reliable")
func _challenge(value: String):
	if mode != GUEST or has_partner() or not _challenge_key.is_empty() or not _is_key(value):
		return
	_challenge_key = value
	var token: String = friends.get(_expected_host, {}).get("token", "")
	_hello.rpc_id(SERVER, PROTOCOL, profile_id, pilot_name, _join_key, _friend_proof(token, value, "guest"), _allow_public)

@rpc("any_peer", "call_remote", "reliable")
func _hello(version: String, id: String, display_name: String, key: String, proof: String, open: bool):
	var sender := multiplayer.get_remote_sender_id()
	if mode != HOST or not _pending.has(sender):
		return
	var challenge: String = _pending[sender].challenge
	var token: String = friends.get(id, {}).get("token", "") if _is_key(id) else ""
	var by_friend := not token.is_empty() and proof == _friend_proof(token, challenge, "guest")
	var admitted := key == _room_key or by_friend or (open and public_lobby)
	_pending.erase(sender)
	if running or version != PROTOCOL or not _is_key(id) or id == profile_id or id in crew_profiles() or not admitted:
		_rejected.rpc_id(sender)
		_peer.get_peer(sender).peer_disconnect_later()
		return
	guests[sender] = {"profile": id, "name": _clean_name(display_name), "ready": false,
		"loadout": [], "preferences": {}, "authenticated": by_friend, "controls": {}}
	_welcome.rpc_id(sender, profile_id, pilot_name, _friend_proof(token, challenge, "host") if by_friend else "", public_lobby)
	_update_friend(sender)
	note = _localized("%s joined your lobby.") % guests[sender].name
	_publish_roster()

@rpc("authority", "call_remote", "reliable")
func _rejected():
	if mode == GUEST and not has_partner():
		_join_failed("This lobby is private, full, in flight, or using a different game version.")

@rpc("authority", "call_remote", "reliable")
func _welcome(id: String, display_name: String, proof: String, listed: bool):
	if mode != GUEST or has_partner():
		return
	var token: String = friends.get(_expected_host, {}).get("token", "")
	var authenticated := not token.is_empty() and proof == _friend_proof(token, _challenge_key, "host")
	var expected := id == _expected_host and (not _join_key.is_empty() or authenticated)
	if not _is_key(id) or not (expected or (_allow_public and listed)):
		_join_failed("This lobby belongs to a different pilot. Ask for a fresh invite code.")
		return
	_host = {"profile": id, "name": _clean_name(display_name), "authenticated": authenticated}
	_deadline = 0
	_match_queue.clear()
	_update_friend(SERVER)
	_send_loadout()
	note = _localized("Joined %s's lobby. Choose your loadout and ready up.") % _host.name
	changed.emit()

func set_loadout(loadout: Array, ready: bool, preferences: Dictionary = {}):
	local_loadout = loadout.duplicate()
	local_preferences = preferences.duplicate(true)
	local_ready = ready
	_send_loadout()
	if mode == HOST:
		_publish_roster()
	else:
		changed.emit()

func _send_loadout():
	if mode == GUEST and has_partner() and local_loadout.size() == 3:
		_receive_loadout.rpc_id(SERVER, local_loadout[0], local_loadout[1], local_loadout[2], local_ready, local_preferences)

@rpc("any_peer", "call_remote", "reliable")
func _receive_loadout(hull: String, build: String, weapon: String, ready: bool, preferences: Dictionary):
	var sender := multiplayer.get_remote_sender_id()
	if mode == HOST and guests.has(sender) and not running and hull.length() <= 24 and build.length() <= 24 and weapon.length() <= 24:
		var pilot: Dictionary = guests[sender]
		pilot.loadout = [hull, build, weapon]
		pilot.preferences = sanitize_preferences(preferences)
		pilot.ready = ready
		_publish_roster()

func sanitize_preferences(preferences: Dictionary) -> Dictionary:
	var sanitized := {"blueprints":[],"appearance":{},"wishlist":[]}
	var appearance = preferences.get("appearance")
	if appearance is Dictionary:
		for field in ["paint","trail"]:
			var value = appearance.get(field)
			if value is String and value.length()<30: sanitized.appearance[field]=value
	for field in ["blueprints","wishlist"]:
		var values = preferences.get(field)
		if not values is Array: continue
		var limit := 5 if field=="blueprints" else 200
		for value in values.slice(0,limit):
			if value is String and value.length()<48 and value not in sanitized[field]: sanitized[field].append(value)
	return sanitized


func request_friend(id := 0):
	if id == 0: id = partner_id
	var pilot := member(id)
	if pilot.is_empty() or running or is_friend(id) or not pilot.get("friend_request", "").is_empty():
		return
	pilot.friend_request = "outgoing"
	_friend_offer.rpc_id(id)
	changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func _friend_offer():
	var sender := multiplayer.get_remote_sender_id()
	var pilot := member(sender)
	if pilot.is_empty() or running or is_friend(sender):
		return
	var request: String = pilot.get("friend_request", "")
	if request.is_empty() or (request == "outgoing" and mode == GUEST):
		pilot.friend_request = "incoming"
		changed.emit()

func answer_friend(accept: bool, id := 0):
	if id == 0: id = partner_id
	var pilot := member(id)
	if running or pilot.get("friend_request", "") != "incoming":
		return
	var token := _new_key() if accept else ""
	pilot.friend_request = ""
	if accept: _remember_friend(id, token)
	_friend_answer.rpc_id(id, token)
	changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func _friend_answer(token: String):
	var sender := multiplayer.get_remote_sender_id()
	var pilot := member(sender)
	if pilot.get("friend_request", "") != "outgoing":
		return
	pilot.friend_request = ""
	if _is_key(token):
		_remember_friend(sender, token)
	else:
		note = _localized("%s declined the friend request.") % pilot.name
	changed.emit()

func remove_friend(id: String):
	if not friends.has(id):
		return
	var peers := [SERVER] if mode == GUEST else guests.keys()
	for peer_id in peers:
		var pilot := member(peer_id)
		if pilot.get("profile", "") == id and is_friend(peer_id):
			_friend_removed.rpc_id(peer_id)
			pilot.authenticated = false
	note = _localized("%s removed from your friends.") % friends[id].name
	friends.erase(id)
	save_profile(pilot_name, address, port)
	changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func _friend_removed():
	var sender := multiplayer.get_remote_sender_id()
	if is_friend(sender):
		var pilot := member(sender)
		pilot.authenticated = false
		friends.erase(pilot.profile)
		save_profile(pilot_name, address, port)
		changed.emit()

func _remember_friend(id: int, token: String):
	var pilot := member(id)
	friends[pilot.profile] = {"name": pilot.name, "token": token, "address": "", "port": PORT}
	pilot.authenticated = true
	note = _localized("%s added to your friends.") % pilot.name
	_update_friend(id)

func _update_friend(id: int):
	if not is_friend(id):
		return
	var pilot := member(id)
	var friend: Dictionary = friends[pilot.profile]
	friend.name = pilot.name
	if mode == GUEST:
		friend.address = _join_address
		friend.port = _join_port
	save_profile(pilot_name, address, port)

func send_input(revision: int, movement: Vector2, aim: Vector2, auto_aim: bool, dash: bool):
	if mode == GUEST and running and has_partner():
		_controls.rpc_id(SERVER, revision, movement, aim, auto_aim)
		if dash: _dash.rpc_id(SERVER, revision)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _controls(revision: int, movement: Vector2, aim: Vector2, auto_aim: bool):
	var pilot := _flight_sender()
	if not pilot.is_empty() and revision == _flight_revision and movement.is_finite() and aim.is_finite():
		pilot.controls.merge({
			"move": movement.limit_length(), "aim": aim.limit_length(),
			"auto_aim": auto_aim, "at": Time.get_ticks_msec()
		}, true)

@rpc("any_peer", "call_remote", "reliable")
func _dash(revision: int):
	var pilot := _flight_sender()
	if not pilot.is_empty() and revision == _flight_revision:
		pilot.controls.dash = true

func send_flight_action(revision: int, action_name: String):
	if mode == GUEST and running and has_partner():
		_flight_action.rpc_id(SERVER, revision, action_name)

@rpc("any_peer", "call_remote", "reliable")
func _flight_action(revision: int, action_name: String):
	var pilot := _flight_sender()
	if not pilot.is_empty() and revision == _flight_revision and action_name in ["brake","recall","cannon","ping"]:
		var actions: Array = pilot.controls.get("actions", [])
		if actions.size() < 8:
			actions.append(action_name)
			pilot.controls.actions = actions

func send_pause(revision: int):
	if mode == GUEST and running and has_partner():
		_pause.rpc_id(SERVER, revision)

@rpc("any_peer", "call_remote", "reliable")
func _pause(revision: int):
	if not _flight_sender().is_empty() and revision > 0 and revision in [_flight_revision, _pause_revision]:
		pause_requested.emit()

func send_dock(revision: int, action: String, item: String):
	if mode == GUEST and running and has_partner():
		_dock.rpc_id(SERVER, revision, action, item)

@rpc("any_peer", "call_remote", "reliable")
func _dock(revision: int, action: String, item: String):
	if not _flight_sender().is_empty() and action.length() <= 8 and item.length() <= 48:
		dock_requested.emit(multiplayer.get_remote_sender_id(), revision, action, item)

func acknowledge_dock(id: int, revision: int):
	if mode == HOST and guests.has(id):
		_dock_receipt.rpc_id(id, revision)

@rpc("authority", "call_remote", "reliable")
func _dock_receipt(revision: int):
	if mode == GUEST and has_partner(): dock_received.emit(revision)

func send_phase(revision: int, data: Dictionary, dock_revisions := {}):
	if mode != HOST:
		return
	_flight_revision = revision if data.state == "flight" else 0
	_pause_revision = revision if data.state == "pause" else 0
	for id in guests:
		data.pilot = pilot_slot(id)
		data.guest_dock_revision = dock_revisions.get(id, 0)
		_phase.rpc_id(id, revision, data)

@rpc("authority", "call_remote", "reliable")
func _phase(revision: int, data: Dictionary):
	if mode == GUEST and has_partner():
		phase_received.emit(revision, data)

func send_frame(revision: int, data: Array):
	if mode != HOST or not running or guests.is_empty():
		return
	var bytes := var_to_bytes(data)
	if bytes.size() > MAX_FRAME_BYTES: return
	var compressed := bytes.compress(FRAME_COMPRESSION)
	if compressed.size() > MAX_FRAME_BYTES: return
	_frame_serial += 1
	for offset in range(0,compressed.size(),FRAME_CHUNK_BYTES):
		var chunk := compressed.slice(offset,offset+FRAME_CHUNK_BYTES)
		for id in guests:
			_frame.rpc_id(id,revision,_frame_serial,bytes.size(),compressed.size(),offset,chunk)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _frame(revision: int, serial: int, size: int, total: int, offset: int, chunk: PackedByteArray):
	if mode != GUEST or not running or size <= 0 or size > MAX_FRAME_BYTES or total <= 0 or total > MAX_FRAME_BYTES:
		return
	if offset<0 or offset>=total or chunk.size()!=mini(FRAME_CHUNK_BYTES,total-offset):
		return
	if offset==0:
		_partial_serial=serial
		_partial_offset=0
		_partial_frame.clear()
	if serial!=_partial_serial or offset!=_partial_offset:
		return
	_partial_frame.append_array(chunk)
	_partial_offset+=chunk.size()
	if _partial_offset!=total:
		return
	var bytes := _partial_frame.decompress(size,FRAME_COMPRESSION)
	_partial_frame.clear()
	if bytes.size()!=size: return
	var data = bytes_to_var(bytes)
	if data is Array: frame_received.emit(revision,data)

func _flight_sender() -> Dictionary:
	if mode != HOST or not running:
		return {}
	return guests.get(multiplayer.get_remote_sender_id(), {})

func _localized(source: String) -> String:
	return PolishNightmare.translate(source) if polish_nightmare else source

func _set_note(message: String):
	note = _localized(message)
	changed.emit()

func _new_key() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

func _friend_proof(token: String, challenge: String, role: String) -> String:
	if token.is_empty():
		return ""
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, token.hex_decode(),
		(challenge + role).to_utf8_buffer()).hex_encode()

func _is_key(value: String) -> bool:
	return value.length() == 32 and value.is_valid_hex_number(false)

func _is_address(value: String) -> bool:
	if value.is_empty() or value.length() > 253:
		return false
	if value.is_valid_ip_address():
		return true
	for character in value.to_lower():
		if character not in "abcdefghijklmnopqrstuvwxyz0123456789.-":
			return false
	return true

func _clean_name(value: String) -> String:
	var cleaned = value.left(64).replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges().left(24)
	return "Pilot" if cleaned.is_empty() else cleaned
