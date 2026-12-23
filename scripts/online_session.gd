extends Node
## The ENet host owns all flight state and assigns a pilot slot to each guest.

const PolishNightmare = preload("res://scripts/polish_nightmare.gd")
const Directory = preload("res://scripts/lobby_directory.gd")
const LanDiscovery = preload("res://scripts/lan_discovery.gd")

signal changed
signal card_trade_received(peer_id: int, kind: String, token: String, give: String, receive: String)
signal partner_lost
signal phase_received(revision: int, data: Dictionary)
signal frame_received(revision: int, data: Array)
signal seat_counts_received(revision: int, counts: PackedInt32Array)
signal pause_requested
signal dock_requested(peer_id: int, revision: int, action: String, item: String)
signal dock_received(revision: int)

enum { OFFLINE, HOST, GUEST }
const PORT = 30741
const MAX_PILOTS = 4
# Team bests and owner-only action counts for live achievement estimates.
const PROTOCOL = "NW23"
const INPUT_TIMEOUT_MS := 350
const ACTION_COUNTS := ["crystals","dashes","hits","purchases","revives"]
const Collection := preload("res://scripts/flight_collection.gd")
const Cards := preload("res://scripts/ship_cards.gd")
const MAX_INVITE_LENGTH = 380
const SHORT_INVITE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const SHORT_INVITE_LENGTH = 6
const ROUTER_LEASE_SECONDS := 900
const ROUTER_REFRESH_MS := 300000
const ROUTER_SETUP_FAILED := "Could not open an internet port. Try Manual hosting."
const INVITE_HOST_BYTES = 8
const INVITE_KEY_BYTES = 16
const INVITE_IPV4 = 1
const INVITE_DEFAULT_PORT = 2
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
var _destination: Dictionary = {}
var flight_peers: Array = []
var directory = Directory.new()
var directory_url = ""
var public_lobby = false
var wifi_lobby = false
var lan_available = false
var wifi_rooms: Array = []
var host_endpoint = ""
var host_game_port = PORT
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

var _peer: MultiplayerPeer
var _ws_url := ""
var _pending = {}
var _host = {}
var _room_key = ""
var _listing_key = ""
var _join_key = ""
var _expected_host = ""
var _join_address = ""
var _join_port = PORT
var _allow_public = false
# Memory only. A direct invite's room key should never be written to the pilot profile.
var _last_lobby: Dictionary = {}
var _challenge_key = ""
var _flight_revision = 0
var _flight_first_revision := 0
var _pause_revision = 0
var _deadline = 0
var _closing = false
var _departures_pending = false
var _frame_serial = 0
var _complete_serial := -1
var _frame_window: Dictionary = {}
var _match_queue: Array = []
var _matching = false
var _search_revision = 0
var _short_invite = ""
var _invite_url = ""
var _invite_listing: Dictionary = {}
var _invite_renew_at = 0
var _invite_directory_ready = false
var _router_thread: Thread
var _router_transport: ENetMultiplayerPeer
var _router_gateway: RefCounted
var _router_port := 0
var _router_renew_at := 0
var _router_cancelled := false

func _ready():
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
	if _router_transport != null:
		_router_transport.close()
	if _router_thread != null:
		var result = _router_thread.wait_to_finish()
		if _router_transport != null:
			_router_gateway = result.get("gateway")
	if _router_gateway != null:
		_router_gateway.delete_port_mapping(_router_port, "UDP")

func _process(_dt):
	var now := Time.get_ticks_msec()
	_poll_router(now)
	if _deadline != 0 and now >= _deadline:
		_join_failed("WebSocket connection timed out. Check the URL and TCP port." if is_websocket() else "Connection timed out. Check the address and the host's UDP port.")
	for id in _pending.keys():
		if now >= _pending[id].deadline:
			_pending.erase(id)
			_peer.disconnect_peer(id)
	if mode == HOST and (public_lobby or wifi_lobby or not _short_invite.is_empty()):
		var pilots := 1 + guests.size()
		var available := not running and pilots < MAX_PILOTS
		var local_invite := [] if _short_invite.is_empty() else [_short_invite, profile_id, _room_key]
		_lan.poll(PROTOCOL, pilot_name, host_game_port, pilots, available, not public_lobby,
			public_lobby or wifi_lobby, local_invite)
		if public_lobby:
			directory.advertise(directory_url, PROTOCOL, pilot_name, host_game_port, pilots, available, _listing_key)
		if not _invite_url.is_empty() and now >= _invite_renew_at:
			_invite_renew_at = now + Directory.HEARTBEAT_MS
			_publish_short_invite(_invite_url, _invite_listing)

func local_address() -> String:
	if OS.has_feature("web"): return "127.0.0.1"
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

func share_short_invite() -> String:
	if mode != HOST or is_automatic_host() or is_websocket():
		return ""
	if not _short_invite.is_empty():
		return _short_invite if _invite_url.is_empty() or _invite_directory_ready else ""
	if not wifi_lobby and directory.valid_url(directory_url):
		var url: String = directory_url
		var room_key: String = _room_key
		for attempt in range(3):
			var code := _new_short_invite()
			var listing := {"code": code, "protocol": PROTOCOL, "port": host_game_port,
				"host": profile_id, "key": _room_key, "owner": _listing_key, "open": true}
			var status := await _publish_short_invite(url, listing)
			if _room_key != room_key or status not in [204, 409]:
				return ""
			if status == 204:
				_invite_url = url
				_invite_listing = listing
				_invite_renew_at = Time.get_ticks_msec() + Directory.HEARTBEAT_MS
				_invite_directory_ready = true
				_short_invite = code
				return code
		return ""
	if wifi_lobby or LanDiscovery.is_local_ipv4(host_endpoint) or host_endpoint.to_lower() == "localhost":
		if not lan_available:
			lan_available = _lan.listen()
		if lan_available:
			_short_invite = _new_short_invite()
	return _short_invite

func _new_short_invite() -> String:
	var code := ""
	for value in Crypto.new().generate_random_bytes(SHORT_INVITE_LENGTH):
		code += SHORT_INVITE_ALPHABET[value & 31]
	return code

func _publish_short_invite(url: String, listing: Dictionary) -> int:
	var status: int = await directory.publish_invite(url, listing)
	# A publication may finish after the host has already closed this lobby.
	if status == 204 and listing.key != _room_key:
		_withdraw_short_invite(url, listing)
	elif listing.key == _room_key and listing.code == _short_invite:
		_invite_directory_ready = status == 204
	return status

func _withdraw_short_invite(url: String, listing: Dictionary):
	var withdrawal := listing.duplicate()
	withdrawal.open = false
	directory.publish_invite(url, withdrawal)

func invite_code() -> String:
	if mode != HOST:
		return ""
	if is_websocket(): return websocket_invite()
	var endpoint: PackedByteArray = host_endpoint.to_ascii_buffer()
	var flags := 0
	if host_endpoint.is_valid_ip_address() and not host_endpoint.contains(":"):
		var octets := PackedByteArray()
		for octet in host_endpoint.split("."):
			var value: int = octet.to_int()
			if str(value) != octet:
				break
			octets.append(value)
		if octets.size() == 4:
			flags |= INVITE_IPV4
			endpoint = octets
	if host_game_port == PORT:
		flags |= INVITE_DEFAULT_PORT
	# Flags, host ID prefix, optional port, endpoint, and the full room key.
	var payload := PackedByteArray([flags])
	payload.append_array(profile_id.left(INVITE_HOST_BYTES * 2).hex_decode())
	if host_game_port != PORT:
		payload.append(host_game_port >> 8)
		payload.append(host_game_port & 0xff)
	payload.append_array(endpoint)
	payload.append_array(_room_key.hex_decode())
	return PROTOCOL + "-" + _invite_base64(payload)

func _invite_base64(payload: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(payload).replace("+", "-").replace("/", "_").rstrip("=")

func _decode_invite(encoded: String) -> Dictionary:
	if encoded.is_empty() or encoded.length() % 4 == 1:
		return {}
	for character in encoded:
		if character not in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_":
			return {}
	var base64 := encoded.replace("-", "+").replace("_", "/")
	base64 += "=".repeat(posmod(-base64.length(), 4))
	var payload := Marshalls.base64_to_raw(base64)
	var port_offset := 1 + INVITE_HOST_BYTES
	var key_offset := payload.size() - INVITE_KEY_BYTES
	if key_offset <= port_offset or _invite_base64(payload) != encoded:
		return {}
	var flags := payload[0]
	if flags & ~(INVITE_IPV4 | INVITE_DEFAULT_PORT):
		return {}
	var endpoint_offset := port_offset
	var endpoint_port := PORT
	if not (flags & INVITE_DEFAULT_PORT):
		endpoint_offset += 2
		if key_offset <= endpoint_offset:
			return {}
		endpoint_port = (payload[port_offset] << 8) | payload[port_offset + 1]
	var endpoint_bytes := payload.slice(endpoint_offset, key_offset)
	var endpoint: String
	if flags & INVITE_IPV4:
		if endpoint_bytes.size() != 4:
			return {}
		endpoint = "%d.%d.%d.%d" % [endpoint_bytes[0], endpoint_bytes[1], endpoint_bytes[2], endpoint_bytes[3]]
	else:
		endpoint = endpoint_bytes.get_string_from_ascii()
		if endpoint.length() != endpoint_bytes.size() or not _is_address(endpoint):
			return {}
	var host_prefix := payload.slice(1, port_offset).hex_encode()
	# Use the full saved ID when available so both pilots can prove their friendship.
	for id in friends:
		if id.to_lower().begins_with(host_prefix):
			host_prefix = id
			break
	return {"address": endpoint, "port": endpoint_port, "host": host_prefix, "key": payload.slice(key_offset).hex_encode()}

func host(endpoint: String, endpoint_port: int, listed := false) -> bool:
	if OS.has_feature("web"): return false
	if mode != OFFLINE or _matching:
		return false
	if not _is_address(endpoint) or endpoint_port < 1024 or endpoint_port > 65535:
		_set_note("Enter a host IP address or hostname and a UDP port from 1024 to 65535.")
		return false
	var transport := ENetMultiplayerPeer.new()
	if transport.create_server(endpoint_port, MAX_PILOTS - 1) != OK:
		_set_note(_localized("Could not host on UDP port %d. Try a different port.") % endpoint_port)
		return false
	_open_host(transport, endpoint, endpoint_port, listed, false)
	return true

func host_wifi() -> bool:
	if OS.has_feature("web"): return false
	if mode != OFFLINE or _matching:
		return false
	var transport := ENetMultiplayerPeer.new()
	var game_port := PORT
	if transport.create_server(game_port, MAX_PILOTS - 1) != OK:
		if transport.create_server(0, MAX_PILOTS - 1) != OK:
			_set_note("Could not open a Wi-Fi lobby.")
			return false
		game_port = transport.host.get_local_port()
	_open_host(transport, local_address(), game_port, false, true)
	return true

func host_internet() -> bool:
	if OS.has_feature("web"): return false
	if mode != OFFLINE or _matching:
		return false
	if _router_thread != null or _router_gateway != null:
		_set_note("Finishing the previous router setup. Try again in a moment.")
		return false
	var transport := ENetMultiplayerPeer.new()
	if transport.create_server(0, MAX_PILOTS - 1) != OK:
		_set_note(ROUTER_SETUP_FAILED)
		return false
	_router_port = transport.host.get_local_port()
	_router_thread = Thread.new()
	if _router_thread.start(_discover_router.bind(_router_port)) != OK:
		_router_thread = null
		transport.close()
		_set_note(ROUTER_SETUP_FAILED)
		return false
	_router_transport = transport
	_router_cancelled = false
	_matching = true
	_set_note("Opening a temporary internet portâ€¦")
	return true

func is_automatic_host() -> bool:
	return mode == HOST and _router_renew_at != 0

func _discover_router(game_port: int) -> Dictionary:
	# Some export templates omit UPnP. Keep the other connection options available there.
	if not ClassDB.can_instantiate("UPNP"):
		return {}
	var router = ClassDB.instantiate("UPNP")
	if router.discover() != OK:
		return {}
	var gateway = router.get_gateway()
	if gateway == null:
		return {}
	var endpoint: String = gateway.query_external_address()
	if not _is_public_ipv4(endpoint) or _renew_router_port(gateway, game_port) != OK:
		return {}
	return {"gateway": gateway, "endpoint": endpoint}

static func _is_public_ipv4(endpoint: String) -> bool:
	if not endpoint.is_valid_ip_address() or endpoint.contains(":") or LanDiscovery.is_local_ipv4(endpoint):
		return false
	var octets := endpoint.split(".")
	var first := octets[0].to_int()
	var second := octets[1].to_int()
	return first > 0 and first < 224 and not (first == 100 and second >= 64 and second <= 127)

static func _renew_router_port(gateway: RefCounted, game_port: int) -> int:
	return gateway.add_port_mapping(game_port, game_port, "Nightwake co-op", "UDP", ROUTER_LEASE_SECONDS)

func _poll_router(now: int):
	if _router_thread != null:
		if _router_thread.is_alive():
			return
		var result = _router_thread.wait_to_finish()
		_router_thread = null
		if _router_transport != null:
			var transport := _router_transport
			_router_transport = null
			_router_gateway = result.get("gateway")
			if _router_cancelled:
				transport.close()
			elif _router_gateway == null:
				transport.close()
				_matching = false
				_set_note(ROUTER_SETUP_FAILED)
			else:
				_matching = false
				_router_renew_at = now + ROUTER_REFRESH_MS
				_open_host(transport, result.endpoint, _router_port, false, false)
		elif is_automatic_host() and result != OK:
			_set_note("Could not renew the internet port. New connections may fail.")
	if _router_gateway == null:
		return
	if _router_renew_at == 0:
		_router_thread = Thread.new()
		if _router_thread.start(_router_gateway.delete_port_mapping.bind(_router_port, "UDP")) == OK:
			_router_gateway = null
		else:
			_router_thread = null
	elif now >= _router_renew_at:
		_router_thread = Thread.new()
		_router_renew_at = now + ROUTER_REFRESH_MS
		if _router_thread.start(_renew_router_port.bind(_router_gateway, _router_port)) != OK:
			_router_thread = null
			_set_note("Could not renew the internet port. New connections may fail.")

func _open_host(transport: MultiplayerPeer, endpoint: String, game_port: int, listed: bool, wifi: bool):
	_peer = transport
	host_endpoint = endpoint
	host_game_port = game_port
	_room_key = _new_key()
	_listing_key = _new_key()
	mode = HOST
	public_lobby = listed
	wifi_lobby = wifi
	lan_available = (listed or wifi) and _lan.listen()
	note = _localized("Lobby open. Copy the invite and share it with your wingmate.")
	if wifi:
		note = _localized("Ask your wingmates to choose Find Wi-Fi games.") if lan_available else _localized("Wi-Fi discovery is unavailable. Share an invite code to connect.")
	elif not is_automatic_host():
		save_profile(pilot_name, endpoint, game_port)
	if multiplayer is SceneMultiplayer:
		multiplayer.server_relay = false
	multiplayer.multiplayer_peer = _peer
	_publish_roster()

func is_websocket() -> bool:
	return _peer is WebSocketMultiplayerPeer

func websocket_invite() -> String:
	if mode != HOST or not is_websocket(): return ""
	return PROTOCOL+"-WS|"+_ws_url+"|"+profile_id+"|"+_room_key

func _configure_websocket(peer: WebSocketMultiplayerPeer):
	peer.inbound_buffer_size = 1048576
	peer.outbound_buffer_size = 1048576
	peer.max_queued_packets = 1024

func host_websocket(endpoint: String, endpoint_port: int) -> bool:
	if OS.has_feature("web") or mode != OFFLINE or _matching: return false
	var bind := "127.0.0.1" if endpoint == "localhost" else endpoint
	if not LanDiscovery.is_local_ipv4(bind) or endpoint_port < 1024 or endpoint_port > 65535:
		_set_note("Enter a private LAN IPv4 address or localhost and TCP port 1024–65535.")
		return false
	var transport := WebSocketMultiplayerPeer.new()
	_configure_websocket(transport)
	if transport.create_server(endpoint_port, bind) != OK:
		_set_note("Could not open a local WebSocket lobby on that address and TCP port.")
		return false
	_ws_url = "ws://%s:%d"%[endpoint,endpoint_port]
	_open_host(transport, endpoint, endpoint_port, false, false)
	return true

func join_websocket(url: String, invite_key: String) -> bool:
	var fields := invite_key.split(":")
	if fields.size()!=2 or not _is_key(fields[0]) or not _is_key(fields[1]):
		_set_note("A complete WebSocket invite is required.")
		return false
	return _join_websocket(url, fields[0], fields[1])

func _join_websocket(url: String, host_id: String, key: String) -> bool:
	if mode != OFFLINE or _matching or (_router_transport != null and not _router_cancelled): return false
	# Unencrypted URLs are restricted to local hosts; HTTPS sites require WSS.
	var pattern := RegEx.new()
	pattern.compile("^(ws|wss)://([A-Za-z0-9.-]+)(?::([0-9]{1,5}))?(/[A-Za-z0-9._~/-]*)?$")
	var parsed := pattern.search(url)
	if url.length()>280 or parsed==null or not _is_key(host_id) or not _is_key(key):
		_set_note("Enter a complete valid WebSocket invite.")
		return false
	var endpoint:=parsed.get_string(2)
	var secure:=parsed.get_string(1)=="wss"
	var game_port:=int(parsed.get_string(3)) if not parsed.get_string(3).is_empty() else (443 if secure else 80)
	if game_port<1 or game_port>65535 or (not secure and endpoint!="localhost" and not LanDiscovery.is_local_ipv4(endpoint)):
		_set_note("Use a private LAN WebSocket address or a secure wss:// endpoint.")
		return false
	var transport:=WebSocketMultiplayerPeer.new()
	_configure_websocket(transport)
	if transport.create_client(url)!=OK:
		_set_note("Could not open the WebSocket connection.")
		return false
	_ws_url=url
	_connect_guest(transport,endpoint,game_port,host_id,key,false,12000)
	return true

func join_invite(code: String) -> bool:
	var value := code.strip_edges()
	if value.begins_with(PROTOCOL+"-WS|"):
		var ws := value.split("|")
		return ws.size()==4 and _join_websocket(ws[1],ws[2],ws[3])
	if OS.has_feature("web"):
		_set_note("Browser multiplayer requires a WebSocket invite.")
		return false
	if mode != OFFLINE or _matching:
		return false
	if value.length() > MAX_INVITE_LENGTH:
		_set_note("Paste the full invite code from your wingmate's lobby.")
		return false
	if _is_short_invite(value.to_upper()):
		_resolve_short_invite(value.to_upper())
		return true
	var legacy := value.contains("|")
	var parts := value.split("|" if legacy else "-", true, 5 if legacy else 1)
	var invite := {}
	if legacy and parts.size() == 5 and _is_key(parts[3]) and _is_key(parts[4]) and parts[2].is_valid_int():
		invite = {"address": parts[1], "port": parts[2].to_int(), "host": parts[3], "key": parts[4]}
	elif not legacy and parts.size() == 2:
		invite = _decode_invite(parts[1])
	if invite.is_empty():
		_set_note("Paste the full invite code from your wingmate's lobby.")
		return false
	if parts[0] != PROTOCOL:
		_set_note("This invite uses a different version of Nightwake.")
		return false
	return _join(invite.address, invite.port, invite.host, invite.key)

func _is_short_invite(code: String) -> bool:
	if code.length() != SHORT_INVITE_LENGTH:
		return false
	for character in code:
		if character not in SHORT_INVITE_ALPHABET:
			return false
	return true

func _resolve_short_invite(code: String):
	_matching = true
	_search_revision += 1
	var attempt: int = _search_revision
	_set_note("Looking up invite codeâ€¦")
	var response: Dictionary = await _lan.search(get_tree(), PROTOCOL, code)
	if attempt != _search_revision:
		return
	var rooms: Array = response.get("rooms", [])
	var invite: Dictionary = rooms[0] if rooms.size() == 1 else {}
	if rooms.is_empty() and directory.valid_url(directory_url):
		invite = await directory.resolve_invite(directory_url, PROTOCOL, code)
	if attempt != _search_revision:
		return
	_matching = false
	var endpoint = invite.get("address")
	var game_port = invite.get("port")
	var host_id = invite.get("host")
	var key = invite.get("key")
	if endpoint is String and _is_address(endpoint) and game_port is int and host_id is String and _is_key(host_id) and key is String and _is_key(key):
		_join(endpoint, game_port, host_id, key)
	else:
		_set_note("Invite code unavailable. Check the code or ask for a direct invite.")

func join_friend(id: String) -> bool:
	if not friends.has(id):
		return false
	var friend = friends[id]
	if friend.address.is_empty():
		_set_note("Join this friend with an invite code the first time they host.")
		return false
	return _join(friend.address, friend.port, id, "")

func last_host_name() -> String:
	return _last_lobby.get("name","")

func forget_last_lobby():
	_last_lobby.clear()
	changed.emit()

func rejoin_last_lobby() -> bool:
	if mode != OFFLINE or _matching or _last_lobby.is_empty():
		return false
	if _last_lobby.has("ws"): return _join_websocket(_last_lobby.ws,_last_lobby.host,_last_lobby.key)
	return _join(_last_lobby.address, _last_lobby.port, _last_lobby.host, _last_lobby.key, _last_lobby.open)

func join_address(endpoint: String, endpoint_port: int) -> bool:
	return _join(endpoint, endpoint_port, "", "", true)

func find_public(random := false, wifi := false):
	if OS.has_feature("web"): return
	if mode != OFFLINE or _matching:
		return
	_matching = true
	_search_revision += 1
	var attempt: int = _search_revision
	var results: Array = wifi_rooms if wifi else directory.rooms
	results.clear()
	_set_note("Looking for Wi-Fi gamesâ€¦" if wifi else "Searching for public serversâ€¦")
	var response: Dictionary
	if wifi or directory_url.is_empty():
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
		_set_note("No Wi-Fi games found. Try By address with the host's IP and UDP port." if wifi else "No public servers have open seats right now.")
		return
	if random:
		rooms.shuffle()
		_match_queue = rooms
		_join_next_public()
	else:
		results.append_array(rooms)
		_set_note("Select a Wi-Fi game to join." if wifi else "Select a public server to join.")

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
	if OS.has_feature("web"): return false
	if mode != OFFLINE or (_router_transport != null and not _router_cancelled):
		return false
	if not _is_address(endpoint) or endpoint_port < 1024 or endpoint_port > 65535:
		_set_note("Enter a valid server address and UDP port.")
		return false
	var transport := ENetMultiplayerPeer.new()
	if transport.create_client(endpoint, endpoint_port) != OK:
		_set_note(_localized("Could not reach %s. Check the host address.") % endpoint)
		return false
	_connect_guest(transport,endpoint,endpoint_port,host_id,key,open,timeout)
	return true

func _connect_guest(transport: MultiplayerPeer, endpoint: String, endpoint_port: int, host_id: String, key: String, open: bool, timeout: int):
	_peer = transport
	_join_key = key
	_expected_host = host_id
	_join_address = endpoint
	_join_port = endpoint_port
	_allow_public = open
	mode = GUEST
	_deadline = Time.get_ticks_msec() + timeout
	note = _localized("Connecting to %sâ€¦") % endpoint
	save_profile(pilot_name, address, port)
	if multiplayer is SceneMultiplayer:
		multiplayer.server_relay = false
	multiplayer.multiplayer_peer = _peer
	changed.emit()

func close(message := "", retry := false):
	var had_partner := has_partner()
	_closing = true
	_router_cancelled = true
	_router_renew_at = 0
	if public_lobby:
		directory.withdraw(directory_url, PROTOCOL, host_game_port, _listing_key)
	if not _invite_url.is_empty():
		_withdraw_short_invite(_invite_url, _invite_listing)
	_short_invite = ""
	_invite_url = ""
	_invite_listing = {}
	_invite_directory_ready = false
	if not retry:
		_match_queue.clear()
		_matching = false
		_search_revision += 1
	if _peer != null:
		_peer.close()
		multiplayer.multiplayer_peer = null
	_peer = null
	_ws_url = ""
	mode = OFFLINE
	public_lobby = false
	wifi_lobby = false
	lan_available = false
	_lan.close()
	_departures_pending = false
	_frame_window.clear()
	_complete_serial = -1
	_room_key = ""
	_join_key = ""
	_expected_host = ""
	_join_address = ""
	_challenge_key = ""
	_pending.clear()
	_host.clear()
	guests.clear()
	roster.clear()
	_destination.clear()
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
	_flight_first_revision = 0
	_pause_revision = 0
	reset_controls()

func crew_profiles() -> Array:
	return guests.values().map(func(pilot): return pilot.profile)

func pilot_slot(id: int) -> int:
	return flight_peers.find(id)

func controls(slot: int) -> Dictionary:
	if slot <= 0 or slot >= flight_peers.size():
		return {}
	var sample: Dictionary = guests.get(flight_peers[slot], {}).get("controls", {})
	if _sample_is_fresh(sample):
		return sample
	# Expire continuous input, including auto-aim, without discarding pending actions.
	sample.erase("at")
	sample.erase("move")
	sample.erase("aim")
	sample.erase("auto_aim")
	return sample

func has_fresh_controls(slot: int) -> bool:
	return _sample_is_fresh(controls(slot))

func _sample_is_fresh(sample: Dictionary) -> bool:
	return sample.has("at") and Time.get_ticks_msec() - int(sample.at) < INPUT_TIMEOUT_MS

func reset_controls():
	for pilot in guests.values():
		pilot.controls = {}

func refresh_roster():
	if mode == HOST:
		_publish_roster()

func set_destination(plan: Dictionary, saved: Dictionary = {}):
	if mode != HOST or running:
		return
	var destination := plan.duplicate()
	if not saved.is_empty():
		destination.resume = {"map": saved.run_map, "danger": saved.run_danger,
			"mode": saved.get("run_mode","Standard"), "circuit": saved.get("run_circuit",0)}
	if destination != _destination:
		_destination = destination
		_publish_roster(false)

func _publish_roster(notify_host := true):
	roster = [{"id": SERVER, "name": pilot_name, "loadout": local_loadout, "ready": true,
		"destination": _destination.duplicate(true), "ship_cards":local_preferences.get("ship_cards",[]).duplicate(),
		"ship_card_badges":local_preferences.get("ship_card_badges",[]).duplicate()}]
	for id in guests:
		var pilot: Dictionary = guests[id]
		roster.append({"id": id, "name": pilot.name, "loadout": pilot.loadout, "ready": pilot.ready,
			"ship_cards":pilot.preferences.get("ship_cards",[]).duplicate(), "ship_card_badges":pilot.preferences.get("ship_card_badges",[]).duplicate()})
	for id in guests:
		_receive_roster.rpc_id(id, roster)
	if notify_host: changed.emit()

@rpc("authority", "call_remote", "reliable")
func _receive_roster(pilots: Array):
	if mode == GUEST and has_partner() and pilots.size() <= MAX_PILOTS:
		roster = pilots
		for pilot in roster:
			if pilot is Dictionary:
				var card_view := sanitize_card_preferences(pilot)
				pilot.ship_cards=card_view.ship_cards
				pilot.ship_card_badges=card_view.ship_card_badges
		if not running: changed.emit()

func _peer_connected(id: int):
	if mode == HOST:
		if _pending.size()+guests.size() >= MAX_PILOTS-1:
			_peer.disconnect_peer(id)
			return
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
		_join_failed("WebSocket connection failed. Check the URL and TCP port." if is_websocket() else "Connection failed. Check the server address and UDP port.")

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
	var open_lobby: bool = public_lobby
	if wifi_lobby and _peer is ENetMultiplayerPeer:
		var udp_peer = _peer.get_peer(sender)
		open_lobby = LanDiscovery.is_local_ipv4(udp_peer.get_remote_address())
	var admitted := key == _room_key or by_friend or (open and open_lobby)
	_pending.erase(sender)
	if running or guests.size() >= MAX_PILOTS-1 or version != PROTOCOL or not _is_key(id) or id == profile_id or id in crew_profiles() or not admitted:
		_rejected.rpc_id(sender)
		if _peer is ENetMultiplayerPeer: _peer.get_peer(sender).peer_disconnect_later()
		else: _peer.disconnect_peer(sender)
		return
	guests[sender] = {"profile": id, "name": _clean_name(display_name), "ready": false,
		"loadout": [], "preferences": {}, "authenticated": by_friend, "controls": {}}
	_welcome.rpc_id(sender, profile_id, pilot_name, _friend_proof(token, challenge, "host") if by_friend else "", open_lobby)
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
	var matches_host: bool = id == _expected_host
	if _expected_host.length() == INVITE_HOST_BYTES * 2:
		matches_host = id.to_lower().begins_with(_expected_host)
	var expected := matches_host and (not _join_key.is_empty() or authenticated)
	# An address can be reused. A rejoin must land in the remembered pilot's room,
	# even if somebody else now hosts a public game on the same IP and port.
	if _allow_public and not _expected_host.is_empty() and not matches_host:
		_join_failed("That lobby now belongs to another pilot. Find a new game or ask for an invite.")
		return
	if not _is_key(id) or not (expected or (_allow_public and listed)):
		_join_failed("This lobby belongs to a different pilot. Ask for a fresh invite code.")
		return
	_host = {"profile": id, "name": _clean_name(display_name), "authenticated": authenticated}
	_last_lobby = {"host": id, "name": _host.name, "address": _join_address, "port": _join_port,
		"key": _join_key, "open": _allow_public}
	if is_websocket(): _last_lobby.ws = _ws_url
	_deadline = 0
	_match_queue.clear()
	_update_friend(SERVER)
	_send_loadout()
	note = _localized("Joined %s's lobby. Choose your loadout and ready up.") % _host.name
	changed.emit()

func set_loadout(loadout: Array, ready: bool, preferences: Dictionary = {}):
	# In-flight crews are fixed. Only three equipped keys and the allow-listed
	# gameplay preferences can leave this device; private Locker banks never do.
	if running or loadout.size()!=3: return
	for key in loadout:
		if not key is String or key.is_empty() or key.length()>24: return
	local_loadout = loadout.duplicate()
	var sanitized := sanitize_preferences(preferences)
	var cards_changed := card_loadout_changed(local_preferences,sanitized)
	local_preferences = sanitized
	local_ready = ready and not (local_ready and cards_changed)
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
		var sanitized := sanitize_preferences(preferences)
		var cards_changed := card_loadout_changed(pilot.preferences,sanitized)
		pilot.preferences = sanitized
		pilot.ready = ready and not (pilot.ready and cards_changed)
		_publish_roster()

# Only published keys leave the owning seat. Host applies fixed catalog
# effects, never values supplied by a remote client. Membership authenticates
# the sender; this is not an anti-cheat proof of a remote save's ownership.
func sanitize_card_preferences(preferences:Dictionary)->Dictionary:
	var result := {"ship_cards":[],"ship_card_badges":[]}
	var cards=preferences.get("ship_cards",[])
	if cards is Array:
		for key in cards.slice(0,Cards.KEYS.size()):
			if key is String and key in Cards.KEYS and key not in result.ship_cards and result.ship_cards.size()<3:result.ship_cards.append(key)
	var badges=preferences.get("ship_card_badges",[])
	if badges is Array:
		for badge in badges.slice(0,2):
			if badge is String and badge in ["founder","veteran"] and badge not in result.ship_card_badges:result.ship_card_badges.append(badge)
	# Order has no gameplay meaning. Canonical order also prevents a readiness
	# reset when a pilot merely changes the presentation order.
	result.ship_cards.sort()
	result.ship_card_badges.sort()
	return result

func card_loadout_changed(before:Dictionary,after:Dictionary)->bool:
	return before.get("ship_cards",[])!=after.get("ship_cards",[]) or before.get("ship_card_badges",[])!=after.get("ship_card_badges",[])

func sanitize_preferences(preferences: Dictionary) -> Dictionary:
	var sanitized := {"blueprints":[],"appearance":{},"wishlist":[],"pet":"","collection_items":[],"unlocked_pets":[]}
	sanitized.merge(sanitize_card_preferences(preferences))
	var pet = preferences.get("pet","")
	var pets = preferences.get("unlocked_pets",[])
	if pets is Array:
		for key in pets.slice(0,Collection.PETS.size()):
			if key is String and Collection.PETS.has(key) and key not in sanitized.unlocked_pets:
				sanitized.unlocked_pets.append(key)
	if pet is String and pet in sanitized.unlocked_pets: sanitized.pet=pet
	var items = preferences.get("collection_items",[])
	if items is Array:
		for key in items.slice(0,Collection.GOODS.size()):
			if key is String and Collection.GOODS.has(key) and key not in sanitized.collection_items:
				sanitized.collection_items.append(key)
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


# No inventory or private Card collection is exchanged in the lobby. Only
# these authenticated, one-for-one proposal messages cross the wire.
func send_card_trade(id: int, kind: String, token: String, give: String, receive: String) -> bool:
	if running or not is_friend(id) or not _valid_card_trade(kind,token,give,receive):return false
	_card_trade.rpc_id(id,kind,token,give,receive)
	return true

func _valid_card_trade(kind: String, token: String, give: String, receive: String) -> bool:
	return kind in ["offer","prepared","commit","done","abort","decline"] and _is_key(token) and give in Cards.KEYS and receive in Cards.KEYS and give!=receive

@rpc("any_peer","call_remote","reliable")
func _card_trade(kind: String, token: String, give: String, receive: String):
	var sender := multiplayer.get_remote_sender_id()
	if running or not is_friend(sender) or not _valid_card_trade(kind,token,give,receive):return
	card_trade_received.emit(sender,kind,token,give,receive)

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
	if mode == GUEST and not is_websocket():
		friend.address = _join_address
		friend.port = _join_port
	save_profile(pilot_name, address, port)

# A boss telegraph (or a fog countdown) refreshes the HUD without ending flight.
# Accept input stamped before that refresh, but never across a pause, dock, or restart.
func current_flight_input(revision: int) -> bool:
	return _flight_first_revision > 0 and revision >= _flight_first_revision and revision <= _flight_revision

func send_input(revision: int, movement: Vector2, aim: Vector2, auto_aim: bool, dash: bool):
	if mode == GUEST and running and has_partner():
		_controls.rpc_id(SERVER, revision, movement, aim, auto_aim)
		if dash: _dash.rpc_id(SERVER, revision)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _controls(revision: int, movement: Vector2, aim: Vector2, auto_aim: bool):
	var pilot := _flight_sender()
	if not pilot.is_empty() and current_flight_input(revision) and movement.is_finite() and aim.is_finite():
		pilot.controls.merge({
			"move": movement.limit_length(), "aim": aim.limit_length(),
			"auto_aim": auto_aim, "at": Time.get_ticks_msec()
		}, true)

@rpc("any_peer", "call_remote", "reliable")
func _dash(revision: int):
	var pilot := _flight_sender()
	if not pilot.is_empty() and current_flight_input(revision):
		pilot.controls.dash = true

func send_flight_action(revision: int, action_name: String):
	if mode == GUEST and running and has_partner():
		_flight_action.rpc_id(SERVER, revision, action_name)

@rpc("any_peer", "call_remote", "reliable")
func _flight_action(revision: int, action_name: String):
	var pilot := _flight_sender()
	if not pilot.is_empty() and current_flight_input(revision) and action_name in ["brake","recall","cannon","ping"]:
		var actions: Array = pilot.controls.get("actions", [])
		if actions.size() < 8:
			actions.append(action_name)
			pilot.controls.actions = actions

func send_pause(revision: int):
	if mode == GUEST and running and has_partner():
		_pause.rpc_id(SERVER, revision)

@rpc("any_peer", "call_remote", "reliable")
func _pause(revision: int):
	if not _flight_sender().is_empty() and revision > 0 and (current_flight_input(revision) or revision == _pause_revision):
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

func send_phase(revision: int, data: Dictionary, dock_revisions := {}, public_pilots := []):
	if mode != HOST:
		return
	if data.state == "flight":
		if _flight_revision == 0: _flight_first_revision = revision
		_flight_revision = revision
	else:
		_flight_first_revision = 0
		_flight_revision = 0
	_pause_revision = revision if data.state == "pause" else 0
	for id in guests:
		var packet:=data.duplicate()
		var slot:=pilot_slot(id)
		packet.pilot=slot
		packet.guest_dock_revision=dock_revisions.get(id,0)
		if data.has("pilots"):
			if public_pilots.size()!=data.pilots.size() or slot<1 or slot>=public_pilots.size(): continue
			packet.pilots=public_pilots.duplicate()
			packet.pilots[slot]=data.pilots[slot]
		_phase.rpc_id(id,revision,packet)

func send_seat_counts(id: int, revision: int, counts: PackedInt32Array):
	if mode==HOST and running and guests.has(id):
		_seat_counts.rpc_id(id,revision,counts)

@rpc("authority","call_remote","reliable")
func _seat_counts(revision: int, counts: PackedInt32Array):
	if mode==GUEST and running and has_partner() and counts.size()==ACTION_COUNTS.size():
		seat_counts_received.emit(revision,counts)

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

# Independent, numbered chunks avoid ENet's ordered-unreliable sequencing discarding
# useful earlier fragments. Keep at most two snapshots, never rewind the simulation.
@rpc("authority", "call_remote", "unreliable", 2)
func _frame(revision: int, serial: int, size: int, total: int, offset: int, chunk: PackedByteArray):
	if mode != GUEST or not running or serial <= _complete_serial or size <= 0 or size > MAX_FRAME_BYTES or total <= 0 or total > MAX_FRAME_BYTES:
		return
	if offset < 0 or offset >= total or offset % FRAME_CHUNK_BYTES != 0 or chunk.size() != mini(FRAME_CHUNK_BYTES,total-offset):
		return
	if not _frame_window.has(serial):
		if _frame_window.size() == 2:
			var oldest: int = _frame_window.keys().min()
			if serial < oldest: return
			_frame_window.erase(oldest)
		_frame_window[serial] = {"revision":revision, "size":size, "total":total, "parts":{}, "received":0}
	var snapshot: Dictionary = _frame_window[serial]
	if snapshot.revision != revision or snapshot.size != size or snapshot.total != total or snapshot.parts.has(offset):
		return
	snapshot.parts[offset] = chunk
	snapshot.received += chunk.size()
	if snapshot.received != total: return
	var packed := PackedByteArray()
	# Aligned, bounded nonoverlapping chunks that sum to total cover every offset.
	for start in range(0,total,FRAME_CHUNK_BYTES):
		packed.append_array(snapshot.parts[start])
	_frame_window.erase(serial)
	var bytes := packed.decompress(size,FRAME_COMPRESSION)
	if bytes.size()!=size: return
	var data = bytes_to_var(bytes)
	if data is Array:
		_complete_serial = serial
		for previous in _frame_window.keys():
			if previous < serial: _frame_window.erase(previous)
		frame_received.emit(revision,data)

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
