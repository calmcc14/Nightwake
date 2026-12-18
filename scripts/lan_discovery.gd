extends RefCounted
## Discovers opted-in lobbies on the local IPv4 network.

const PORT = 30742
# A second local game can host even while another process owns the first beacon port.
const BEACON_PORTS := [PORT, PORT + 1, PORT + 2]
const SCAN_MS := 1100
const RETRY_MS := 320
const MAX_RESULTS = 20
const MAGIC = "Nightwake lobby"

var _listener := PacketPeerUDP.new()

func listen() -> bool:
	if _listener.is_bound(): return true
	for beacon_port in BEACON_PORTS:
		if _listener.bind(beacon_port, "0.0.0.0") == OK: return true
	return false

func close():
	_listener.close()

func poll(protocol: String, pilot_name: String, game_port: int, pilots: int, available: bool, local_only: bool,
		visible: bool, invite: Array):
	if not _listener.is_bound():
		return
	for _index in mini(8,_listener.get_available_packet_count()):
		var packet := _listener.get_packet()
		if not available or packet.size()>100: continue
		var sender := _listener.get_packet_ip()
		if local_only and not is_local_ipv4(sender): continue
		var fields := packet.get_string_from_utf8().split("|")
		if fields.size() not in [3, 4] or fields[0]!=MAGIC or fields[1]!=protocol or fields[2].length()!=32 or not fields[2].is_valid_hex_number(false):
			continue
		var result := [MAGIC, protocol, fields[2], pilot_name, game_port, pilots]
		if fields.size() == 4:
			if invite.is_empty() or fields[3] != invite[0] or not is_local_ipv4(sender): continue
			result.append_array(invite.slice(1))
		elif not visible:
			continue
		if _listener.set_dest_address(sender,_listener.get_packet_port())==OK:
			_listener.put_packet(JSON.stringify(result).to_utf8_buffer())

static func is_local_ipv4(address: String) -> bool:
	var ipv4 := address.trim_prefix("::ffff:")
	if not ipv4.is_valid_ip_address() or ":" in ipv4: return false
	var parts := ipv4.split(".")
	if parts.size() != 4:
		return false
	var first := parts[0].to_int()
	var second := parts[1].to_int()
	return first == 10 or first == 127 or (first == 172 and second >= 16 and second <= 31) or (
		first == 192 and second == 168) or (first == 169 and second == 254)

func search(tree: SceneTree, protocol: String, code := "") -> Dictionary:
	var socket := PacketPeerUDP.new()
	if socket.bind(0,"0.0.0.0") != OK:
		return {"error": "Local server discovery could not start."}
	socket.set_broadcast_enabled(true)
	var nonce := Crypto.new().generate_random_bytes(16).hex_encode()
	var request := (MAGIC+"|"+protocol+"|"+nonce).to_utf8_buffer()
	if not code.is_empty():
		request.append_array(("|" + code).to_utf8_buffer())
	# UDP discovery is lossy. Reuse one nonce for the bounded scan so retries deduplicate.
	var next_send := Time.get_ticks_msec()
	var deadline := next_send + SCAN_MS
	var local_addresses := IP.get_local_addresses()
	var found := {}
	while Time.get_ticks_msec()<deadline and found.size()<MAX_RESULTS:
		if Time.get_ticks_msec() >= next_send:
			for endpoint in ["255.255.255.255", "127.0.0.1"]:
				for beacon_port in BEACON_PORTS:
					if socket.set_dest_address(endpoint, beacon_port) == OK: socket.put_packet(request)
			next_send = Time.get_ticks_msec() + RETRY_MS
		for _index in mini(48,socket.get_available_packet_count()):
			var packet := socket.get_packet()
			if packet.size()>384 or socket.get_packet_port() not in BEACON_PORTS: continue
			var fields = JSON.parse_string(packet.get_string_from_utf8())
			if not fields is Array or fields.size() != (6 if code.is_empty() else 8) or fields.slice(0,3)!=[MAGIC,protocol,nonce]: continue
			var name = fields[3]
			var port = fields[4]
			var pilots = fields[5]
			if not name is String or not port is float or port!=floorf(port) or port<1024 or port>65535: continue
			if not pilots is float or pilots!=floorf(pilots) or pilots<1 or pilots>3: continue
			var ip := socket.get_packet_ip()
			if not ip.is_valid_ip_address(): continue
			if ip in local_addresses: ip = "127.0.0.1"
			var lobby := {"address":ip,"port":int(port),"name":name.left(24),"pilots":int(pilots)}
			if not code.is_empty():
				lobby.merge({"host": fields[6], "key": fields[7]})
			found[[ip,int(port)]]=lobby
			if found.size()>=MAX_RESULTS: break
		await tree.process_frame
	socket.close()
	return {"ok":true,"rooms":found.values()}
