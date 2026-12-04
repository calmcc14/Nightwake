extends Node
## Announces opted-in lobbies and finds joinable endpoints on a shared directory.

signal status_changed

const HEARTBEAT_MS = 8000
const MAX_RESULTS = 20

var rooms: Array = []
var status = ""
var _heartbeat: HTTPRequest
var _search: HTTPRequest
var _next_at = 0
var _last_listing = []
var _queued_withdrawals = []
var _publishing = false

func _ready():
	_heartbeat = _request_node()
	_search = _request_node()

func _request_node() -> HTTPRequest:
	var request := HTTPRequest.new()
	request.timeout = 4.0
	request.body_size_limit = 16384
	request.max_redirects = 0
	add_child(request)
	return request

func valid_url(url: String) -> bool:
	return url.length() <= 253 and (url.begins_with("https://") or url.begins_with("http://")) and not (
		url.contains("?") or url.contains("#") or url.contains(" ") or url.contains("@"))

func publish_invite(url: String, listing: Dictionary) -> int:
	var reply := await _invite_request(url, "/invites", listing)
	return reply[1] if not reply.is_empty() else 0

func resolve_invite(url: String, protocol: String, code: String) -> Dictionary:
	var reply := await _invite_request(url, "/invites/lookup", {"protocol": protocol, "code": code})
	if reply.is_empty() or reply[1] != 200:
		return {}
	var lobby = JSON.parse_string(reply[3].get_string_from_utf8())
	if not lobby is Dictionary:
		return {}
	var game_port = lobby.get("port")
	if not game_port is float or game_port != floorf(game_port) or game_port < 1024 or game_port > 65535:
		return {}
	lobby.port = int(game_port)
	return lobby

func _invite_request(url: String, route: String, payload: Dictionary) -> Array:
	if not valid_url(url):
		return []
	var request := _request_node()
	var reply: Array = []
	var result := request.request(url.trim_suffix("/") + route, ["Content-Type: application/json"],
		HTTPClient.METHOD_POST, JSON.stringify(payload))
	if result == OK:
		reply = await request.request_completed
	request.queue_free()
	return reply if not reply.is_empty() and reply[0] == HTTPRequest.RESULT_SUCCESS else []

func advertise(url: String, protocol: String, name: String, port: int, pilots: int, open: bool, key: String):
	if not valid_url(url):
		return
	var listing := [url, protocol, name, port, pilots, open, key]
	var now := Time.get_ticks_msec()
	if listing == _last_listing and now < _next_at:
		return
	if _publishing or not _queued_withdrawals.is_empty():
		return
	_last_listing = listing
	_next_at = now + HEARTBEAT_MS
	_publish(url, protocol, name, port, pilots, open, key)

func withdraw(url: String, protocol: String, port: int, key: String):
	_last_listing.clear()
	_next_at = 0
	status = ""
	if valid_url(url):
		_queued_withdrawals.append([url,protocol,port,key])
		_flush_withdrawals()

func _flush_withdrawals():
	if _publishing or _queued_withdrawals.is_empty():
		return
	var listing: Array = _queued_withdrawals.pop_front()
	_publish(listing[0],listing[1],"",listing[2],0,false,listing[3],true)

func _publish(url: String, protocol: String, name: String, port: int, pilots: int, open: bool, key: String, withdrawing := false):
	_publishing = true
	var payload := JSON.stringify({"protocol": protocol, "name": name, "port": port, "pilots": pilots, "open": open, "key": key})
	var error := _heartbeat.request(url.trim_suffix("/") + "/lobbies", ["Content-Type: application/json"], HTTPClient.METHOD_POST, payload)
	var listed := false
	if error == OK:
		var reply: Array = await _heartbeat.request_completed
		listed = reply[0] == HTTPRequest.RESULT_SUCCESS and reply[1] == 204
	_publishing = false
	_flush_withdrawals.call_deferred()
	if withdrawing or _last_listing.is_empty() or _last_listing.back() != key:
		return
	var message := "Public directory unavailable. Players can still join by address or invite."
	if listed:
		message = "Listed in public servers." if open else "Public lobby is full."
	if message != status:
		status = message
		status_changed.emit()

func search(url: String, protocol: String) -> Dictionary:
	rooms.clear()
	if not valid_url(url):
		return {"error": "Enter the shared public directory URL to find public servers."}
	if _search.request(url.trim_suffix("/") + "/lobbies?protocol=" + protocol.uri_encode()) != OK:
		return {}
	var reply: Array = await _search.request_completed
	if reply[0] != HTTPRequest.RESULT_SUCCESS or reply[1] != 200:
		return {}
	var entries = JSON.parse_string(reply[3].get_string_from_utf8())
	if not entries is Array:
		return {}
	var found: Array = []
	for entry in entries.slice(0, MAX_RESULTS):
		if not entry is Dictionary:
			continue
		var ip = entry.get("address")
		var port = entry.get("port")
		var name = entry.get("name")
		var pilots = entry.get("pilots")
		if not ip is String or not ip.is_valid_ip_address() or not name is String:
			continue
		if not port is float or port != floorf(port) or port < 1024 or port > 65535:
			continue
		if not pilots is float or pilots != floorf(pilots) or pilots < 1 or pilots > 3:
			continue
		found.append({"address": ip, "port": int(port), "name": name.left(24), "pilots": int(pilots)})
	return {"ok": true, "rooms": found}
