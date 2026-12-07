extends SceneTree

const Deck := preload("res://FlightDeck.tscn")

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)

func touch(viewport: SubViewport, finger: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = point
	event.pressed = pressed
	viewport.push_input(event, true)

func run() -> void:
	var display := Deck.instantiate()
	root.add_child(display)
	await process_frame
	var viewport := display.get_node("GameViewport") as SubViewport
	var game = viewport.get_node("FlightGame")
	game.mobile_flight_buttons = true
	game.touch_joystick_enabled = true
	game.launch(1)
	expect(game.mobile_flight_button_rows().size() == 6, "Solo preview has pause, dash and four action buttons")
	touch(viewport, 1, Vector2(260, 400), true)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = Vector2(360, 400)
	viewport.push_input(drag, true)
	expect(game.touch_direction(0).is_equal_approx(Vector2.RIGHT), "Touch stick moves a pilot")
	var dash_point := Vector2(1080, 596)
	touch(viewport, 2, dash_point, true)
	expect(game.pilots[0].cool > 0.0 and game.pilots[0].boost > 0.0, "Dash button triggers a real dash")
	touch(viewport, 2, dash_point, false)
	expect(game.touch_direction(0).is_equal_approx(Vector2.RIGHT), "Tapping and releasing dash leaves the movement finger active")
	touch(viewport, 3, Vector2(1080, 116), true)
	expect(game.state == "pause", "Pause button opens the pause menu")
	expect(game.touch_sticks.is_empty(), "Pausing clears active touch sticks")
	game.launch(2)
	expect(game.mobile_flight_button_rows().size() == 1, "Local co-op retains shared pause without stealing pilot action areas")
	game.mobile_flight_buttons = false
	touch(viewport, 4, Vector2(1080, 116), true)
	expect(game.state == "flight", "Desktop builds do not intercept touches as Android buttons")
	print("Android touch regression: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures else 0)
