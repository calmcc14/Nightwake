extends RefCounted
## Discovers opted-in lobbies on the local IPv4 network.

const PORT = 30742
const SCAN_MS = 650
const MAX_RESULTS = 20
const MAGIC = "Nightwake lobby"

var _listener := PacketPeerUDP.new()

func listen() -> bool:
	return _listener.bind(PORT,"0.0.0.0") == OK

func close():
	_listener.close()

func poll(protocol: String, pilot_name: String, game_port: int, pilots: int, available: bool):
	if not _listener.is_bound():
		return
	for _index in mini(8,_listener.get_available_packet_count()):
		var packet := _listener.get_packet()
		if not available or packet.size()>100: continue
		var fields := packet.get_string_from_utf8().split("|")
		if fields.size()!=3 or fields[0]!=MAGIC or fields[1]!=protocol or fields[2].length()!=32 or not fields[2].is_valid_hex_number(false):
			continue
		var response := JSON.stringify([MAGIC,protocol,fields[2],pilot_name,game_port,pilots])
		if _listener.set_dest_address(_listener.get_packet_ip(),_listener.get_packet_port())==OK:
			_listener.put_packet(response.to_utf8_buffer())

func search(tree: SceneTree, protocol: String) -> Dictionary:
	var socket := PacketPeerUDP.new()
	if socket.bind(0,"0.0.0.0") != OK:
		return {"error": "Local server discovery could not start."}
	socket.set_broadcast_enabled(true)
	var nonce := Crypto.new().generate_random_bytes(16).hex_encode()
	var request := (MAGIC+"|"+protocol+"|"+nonce).to_utf8_buffer()
	for endpoint in ["255.255.255.255","127.0.0.1"]:
		if socket.set_dest_address(endpoint,PORT)==OK: socket.put_packet(request)
	var deadline := Time.get_ticks_msec()+SCAN_MS
	var found := {}
	while Time.get_ticks_msec()<deadline and found.size()<MAX_RESULTS:
		for _index in mini(32,socket.get_available_packet_count()):
			var packet := socket.get_packet()
			if packet.size()>256 or socket.get_packet_port()!=PORT: continue
			var fields = JSON.parse_string(packet.get_string_from_utf8())
			if not fields is Array or fields.size()!=6 or fields.slice(0,3)!=[MAGIC,protocol,nonce]: continue
			var name = fields[3]
			var port = fields[4]
			var pilots = fields[5]
			if not name is String or not port is float or port!=floorf(port) or port<1024 or port>65535: continue
			if not pilots is float or pilots!=floorf(pilots) or pilots<1 or pilots>3: continue
			var ip := socket.get_packet_ip()
			if not ip.is_valid_ip_address(): continue
			found[[ip,int(port)]]={"address":ip,"port":int(port),"name":name.left(24),"pilots":int(pilots)}
			if found.size()>=MAX_RESULTS: break
		await tree.process_frame
	socket.close()
	return {"ok":true,"rooms":found.values()}
