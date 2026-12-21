extends SceneTree

const Instruments = preload("res://scripts/instruments.gd")

func _initialize() -> void:
	var hud = Instruments.new()
	hud.polish_nightmare = false
	var ok := true
	for hp in [-1.0, 0.0, 1.01, 6.0]:
		ok = not Instruments.hull_is_critical(hp) and ok
	for hp in [0.1, 0.5, 1.0]:
		ok = Instruments.hull_is_critical(hp) and ok
	ok = hud.low_hull_badge() == "! LOW" and ok
	hud.polish_nightmare = true
	ok = hud.low_hull_badge() == "! ALARM" and ok
	hud.free()
	if not ok:
		push_error("Critical hull warning state or text was incorrect")
	else:
		print("Low hull warning: 9 checks passed")
	quit(0 if ok else 1)
