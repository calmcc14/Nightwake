extends SceneTree

const Deck = preload("res://FlightDeck.tscn")
const CURVATURE_POINTS := [Vector2(0.72, 0.32), Vector2(0.28, 0.16), Vector2(0.94, 0.83)]
var failures := 0

class ScoreRecorder extends Node:
	var notes := []

	func cue(key: String, _db: float, pitch: float = 1.0) -> void:
		notes.append([key, pitch])

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func glass_position(display, logical_position: Vector2) -> Vector2:
	var source: Vector2 = logical_position * display.size / Vector2(display.game_viewport.size_2d_override)
	var point := source
	for i in 12:
		point += source - display.source_position(point)
	return display.get_global_transform_with_canvas() * point

func click(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		root.push_input(event, true)

func check_score(game, expected_state: String) -> void:
	var cursor: int = game.audio.music_cursor
	game.beat = 0
	game.beat_timer = 0.0
	game._process(0.016)
	check(game.state == expected_state and game.audio.music_cursor != cursor,
		"The score plays on the %s screen" % expected_state)

func check_curvature(display, samples: Array[Vector2], screen: String) -> void:
	check(is_equal_approx(float(display.crt.get_shader_parameter("center_bulge")), 0.07),
		"%s uses the gentler CRT bulge" % screen)
	for i in CURVATURE_POINTS.size():
		check(display.source_position(display.size * CURVATURE_POINTS[i]).is_equal_approx(samples[i]),
			"%s uses the same pointer warp as the hangar" % screen)

func run_checks() -> void:
	var display = Deck.instantiate()
	var game = display.get_node("GameViewport/FlightGame")
	game.settings_path = "user://presentation-regression-%d.cfg" % OS.get_process_id()
	game.online.profile_path = "user://presentation-regression-online-%d.cfg" % OS.get_process_id()
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound = false
	game.music = false
	game.polish_nightmare = false
	game.hangar()
	await process_frame
	var samples: Array[Vector2] = []
	for point in CURVATURE_POINTS:
		samples.append(display.source_position(display.size * point))
	check_curvature(display, samples, "Hangar")
	var launch_button: Button = game.buttons[0]
	click(glass_position(display, launch_button.get_global_rect().get_center()))
	check(game.state == "crew", "A click on the curved hangar opens the crew screen")
	check_curvature(display, samples, "Crew")
	game.options()
	check_curvature(display, samples, "Settings")
	game.clear_ui()
	await process_frame

	var target := Button.new()
	target.position = Vector2(556, 110)
	target.size = Vector2(40, 10)
	game.ui.add_child(target)
	var clicks := [0]
	target.pressed.connect(func(): clicks[0] += 1)
	await process_frame
	var point := glass_position(display, target.get_global_rect().get_center())
	check(not target.get_global_rect().has_point(point), "The test button is visibly displaced by the CRT")
	var hover := InputEventMouseMotion.new()
	hover.position = point
	root.push_input(hover, true)
	check(display.game_viewport.gui_get_hovered_control() == target, "Hover follows the button on the curved display")
	click(point)
	check(clicks[0] == 1, "A pointer click hits the warped button at its visible position")
	game.tape_display_enabled = false
	game.apply_tape_display()
	click(target.get_global_rect().get_center())
	check(display.material == null and clicks[0] == 2, "Turning off the effect restores ordinary hit areas")
	target.free()

	var field := LineEdit.new()
	game.ui.add_child(field)
	field.grab_focus()
	var letter := InputEventKey.new()
	letter.keycode = KEY_N
	letter.unicode = "N".unicode_at(0)
	letter.pressed = true
	root.push_input(letter, true)
	check(field.text == "N", "Keyboard text input reaches the focused game field")
	field.free()

	var recorder := ScoreRecorder.new()
	game.SynthScore.play_ambient(recorder, 0)
	check(game.audio.tape_clips.pad.stereo and recorder.notes.size() == 3
		and recorder.notes.all(func(note): return note[0] == "pad")
		and recorder.notes[0][1] != recorder.notes[2][1], "The hangar score arranges harmonized pads with stereo tape")
	recorder.notes.clear()
	game.SynthScore.play_flight(recorder, 2, 0, false)
	check(recorder.notes.has(["snare", 1.0]), "Flight adds the sequenced drum part")
	recorder.notes.clear()
	game.SynthScore.play_results(recorder, 3, true)
	game.SynthScore.play_results(recorder, 3, false)
	check(recorder.notes.size() == 2 and recorder.notes[0][0] == "bell" and recorder.notes[1][0] == "pluck",
		"Victory and defeat use different lead instruments")
	recorder.free()

	game.tape_display_enabled = true
	game.apply_tape_display()
	game.launch(1)
	check_curvature(display, samples, "Flight")
	var target_point := Vector2(250, 400)
	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = glass_position(display, target_point)
	root.push_input(press, true)
	check(game.touch_sticks.has(0) and Vector2(game.touch_sticks[0].origin).is_equal_approx(target_point),
		"Touch steering starts at the visual point pressed on the CRT")
	var drag := InputEventScreenDrag.new()
	drag.position = glass_position(display, target_point + Vector2(90, 0))
	root.push_input(drag, true)
	check(game.touch_direction(0).is_equal_approx(Vector2.RIGHT), "Touch dragging follows the warped display")
	press.pressed = false
	root.push_input(press, true)

	game.music = true
	check_score(game, "flight")
	game.archive.capture()
	game.age += 1.0
	game.archive.capture()
	game.show_pause()
	check_curvature(display, samples, "Pause")
	check_score(game, "pause")
	var comfort_button: Button = game.buttons[2]
	check(comfort_button.text.contains("Controls & comfort"), "Pause advertises in-flight accessibility settings")
	comfort_button.pressed.emit()
	check_score(game, "pause_help")
	var before_age: float = game.age
	var before_score: int = game.score
	game.buttons[2].pressed.emit()
	check(game.state == "pause_help" and game.reduced_motion and game.buttons[2].has_focus()
		and display.crt.get_shader_parameter("animate_tracking") == false,
		"Reduced motion applies immediately and preserves focus without leaving Pause")
	game.buttons[1].pressed.emit()
	check(not game.music and game.audio.music_voices.all(func(voice): return not voice.playing),
		"Score mute applies immediately while paused")
	game.buttons[0].pressed.emit()
	check(game.sound and game.buttons[0].has_focus(), "Effects switch preserves focus while paused")
	var saved := ConfigFile.new()
	check(saved.load(game.settings_path) == OK and saved.get_value("flight", "reduce_motion", false),
		"Midflight reduced motion persists to the regular settings file")
	check(game.age == before_age and game.score == before_score, "Comfort settings do not advance or reset the flight")
	game.buttons[1].pressed.emit()
	game.buttons[3].pressed.emit()
	check(game.state == "pause" and game.music, "Back restores Pause with the updated settings")
	game.manifest()
	check_score(game, "manifest")
	game.resume()
	check_score(game, "flight")
	game.finish(false)
	check_curvature(display, samples, "Results")
	check_score(game, "results")
	game.save_result_replay()
	check_curvature(display, samples, "Replay")
	check_score(game, "replay")
	game.archive.toggle_replay()
	check_score(game, "replay")
	game.toggle("music")
	var cursor: int = game.audio.music_cursor
	game.beat_timer = 0.0
	game._process(0.016)
	check(game.audio.music_cursor == cursor and game.audio.music_voices.all(func(voice): return not voice.playing),
		"Muting the score stops current notes and silences the next beat")

	display.free()
	await process_frame
	print("Presentation regression checks: ", "PASS" if failures == 0 else "FAIL")
	quit(failures)
