extends SceneTree
## Two real beacon listeners, one joining the scan after its first datagrams have gone.
const Lan = preload("res://scripts/lan_discovery.gd")
const VERSION := "Nightwake-QA"
var main := Lan.new()
var late := Lan.new()
var failures := 0

func _initialize():
	call_deferred("_run")

func expect(value: bool, label: String):
	if not value:
		failures += 1
		push_error(label)

func _process(_delta: float) -> bool:
	main.poll(VERSION, "Beacon A", 45101, 1, true, true, true, [])
	late.poll(VERSION, "Beacon B", 45102, 2, true, true, true, [])
	return false

func _run():
	expect(main.listen(), "First beacon binds")
	expect(main.listen(), "Starting the same beacon twice is harmless")
	var scanner := Lan.new()
	create_timer(0.14).timeout.connect(func(): expect(late.listen(), "Late beacon can bind a fallback port"))
	var response: Dictionary = await scanner.search(self, VERSION)
	var rooms: Array = response.get("rooms", [])
	expect(rooms.filter(func(r): return r.name == "Beacon A" and r.port == 45101 and r.pilots == 1).size() == 1, "Repeated probes list the first lobby only once")
	expect(rooms.filter(func(r): return r.name == "Beacon B" and r.port == 45102 and r.pilots == 2).size() == 1, "Retries discover a second lobby that opened after the first probe")
	late.close()
	response = await scanner.search(self, VERSION)
	rooms = response.get("rooms", [])
	expect(rooms.size() == 1 and rooms[0].name == "Beacon A", "Refresh removes the closed room without losing the first one")
	main.close()
	expect(Lan.is_local_ipv4("::ffff:192.168.1.2") and not Lan.is_local_ipv4("192.168.ufo.2"), "Mapped local IPv4 and malformed addresses remain distinct")
	print("LAN reliability checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
