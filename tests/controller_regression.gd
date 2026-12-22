extends SceneTree

const Deck = preload("res://FlightDeck.tscn")
const PAD := 5
const DIRECTIONS := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]

var display
var game
var failures := 0

func _initialize():
	call_deferred("run_checks")

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func button_event(button: int, device: int, pressed: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	event.device = device
	return event

func press(button: int, device := PAD):
	root.push_input(button_event(button, device, true))
	root.push_input(button_event(button, device, false))

func focus() -> Control:
	return display.game_viewport.gui_get_focus_owner()

func named_button(label: String) -> Button:
	for button in game.buttons:
		if button.text.begins_with(label): return button
	return null

func select_control(target: Control) -> bool:
	var start := focus()
	if target == null or start == null: return false
	var paths := {start: []}
	var pending: Array[Control] = [start]
	while not pending.is_empty() and not paths.has(target):
		var current: Control = pending.pop_front()
		for direction in DIRECTIONS:
			current.grab_focus()
			press(direction)
			var next := focus()
			if next != null and not paths.has(next):
				paths[next] = paths[current] + [direction]
				pending.append(next)
	start.grab_focus()
	if not paths.has(target): return false
	for direction in paths[target]: press(direction)
	return focus() == target

func choose(label: String) -> bool:
	var target := named_button(label)
	if not select_control(target):
		check(false, "Controller can reach " + label)
		return false
	press(JOY_BUTTON_A)
	return true

func send_axis(axis: int, value: float, device := PAD):
	var e := InputEventJoypadMotion.new()
	e.device=device
	e.axis=axis
	e.axis_value=value
	root.push_input(e)

func check_controller_axis_test():
	game.hangar()
	if not choose("Settings") or not choose("Test controller sticks"): return
	var test_panel = game.controller_axis_test
	var back := focus()
	check(game.state == "controller_axis_test" and test_panel != null and back is Button, "Pad opens controller tester")
	if test_panel == null: return
	send_axis(JOY_AXIS_LEFT_X,-0.5)
	send_axis(JOY_AXIS_RIGHT_Y,0.25)
	send_axis(JOY_AXIS_TRIGGER_RIGHT,0.75)
	check(test_panel.device == PAD and is_equal_approx(test_panel.samples[0],-0.5)
		and is_equal_approx(test_panel.samples[3],0.25) and is_equal_approx(test_panel.samples[5],0.75),
		"Tester receives both stick directions and trigger pressure")
	check(test_panel.stick_readout(0) == "Moving 50% / Peak 50%" and test_panel.stick_readout(1) == "Moving 25% / Peak 25%",
		"Peak and current movement are tracked separately for each stick")
	send_axis(JOY_AXIS_LEFT_X,0.07)
	send_axis(JOY_AXIS_RIGHT_Y,0.0)
	check(test_panel.stick_readout(0) == "Neutral 7% / Peak 50%" and test_panel.stick_readout(1) == "Neutral 0% / Peak 25%",
		"Small drift is visible without falsely labeling it as movement, and peaks persist")
	press(JOY_BUTTON_Y)
	check(test_panel.stick_readout(0) == "Neutral 7% / Peak 7%" and test_panel.stick_readout(1) == "Neutral 0% / Peak 0%",
		"Reset peaks keeps live readings and restarts from current position")
	send_axis(JOY_AXIS_LEFT_X,0.02,9)
	press(JOY_BUTTON_DPAD_DOWN)
	press(JOY_BUTTON_A)
	check(test_panel.device == PAD and focus() == back and game.state == "controller_axis_test",
		"Other pad drift and test button presses do not change focus or exit")
	send_axis(JOY_AXIS_TRIGGER_LEFT,0.6,9)
	check(test_panel.device == 9 and is_equal_approx(test_panel.samples[4],0.6) and test_panel.samples[0] == 0.0 and test_panel.peaks == PackedFloat32Array([0,0]),
		"Deliberate input switches pad and clears old readings")
	game.pad_connection_changed(9,false)
	check(test_panel.device == -1 and test_panel.samples == PackedFloat32Array([0,0,0,0,0,0]) and test_panel.stick_readout(0) == "Waiting for input",
		"Removing current pad clears readings")
	press(JOY_BUTTON_B)
	check(game.state == "options" and focus() != null and focus().get_meta("controller_axis_test",false),
		"Pad B returns to the tester entry in Settings")
	send_axis(JOY_AXIS_LEFT_Y,0.8)
	check(game.state == "options" and game.controller_axis_test == null,
		"Regular Settings resumes normal input after closing tester")
	if not choose("Test controller sticks"): return
	game.nes_pads[PAD]=true
	press(JOY_BUTTON_A)
	check(game.state == "options", "Mapped NES Back can exit the tester")
	game.nes_pads.erase(PAD)

func check_settings_controller_status():
	check(game.settings_controller_text([], -1, "") == "No controller detected. Connect or pair one, then try the D-pad.",
		"Settings explain how to test a pad when no hardware is detected")
	check(game.settings_controller_text([3, 11], 8, "Disconnected pad") == "2 controllers detected  /  Try the D-pad",
		"Replaced device ID does not continue as last-used controller")
	check(game.settings_controller_text([8], -1, "") == "1 controller detected  /  Try the D-pad",
		"Newly detected pad gets a D-pad prompt before use")
	check(game.settings_controller_text([3, 11], 11, "Second pad") == "Controller input: Second pad",
		"Mapped input identifies the new active controller")
	check(game.settings_controller_text([3, 11], 11, "") == "Controller input: Controller 2",
		"Missing device name falls back to its controller position")
	game.hangar()
	if not choose("Settings"): return
	var label: Label = game.settings_pad_status
	var old_focus := focus()
	game.pad_connection_changed(17,false)
	check(is_instance_valid(label) and label == game.settings_pad_status and focus() == old_focus,
		"Hotplug refreshes Settings in place without changing focus")
	check(label.focus_mode == Control.FOCUS_NONE and label.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Controller readout never becomes a focus stop or a pointer obstacle")
	press(JOY_BUTTON_B)

func check_controls_guide():
	game.hangar()
	if not choose("Flight controls"): return
	await process_frame
	await process_frame
	var expected := {
		"keyboard": ["Arrows + Enter","Comma, Period, Slash"],
		"standard_pad": ["A / Cross","RB / R1"],
		"nes": ["D-pad","Hold Select"],
		"touch": ["Tap Dash","Tools"],
	}
	var groups := {}
	var rows: VBoxContainer
	for control in game.ui.get_children():
		if control.has_meta("guide_input_rows"): rows=control
	check(rows!=null,"Controls guide has a natural-height column")
	if rows==null: return
	var bottom:=0.0
	for line: Label in rows.get_children():
		check(line.get_line_count()==1 and line.get_minimum_size().x<=392,"Controls guide row fits its column on one line")
		check(line.position.y>=bottom,"Controls guide rows do not overlap")
		bottom=line.position.y+line.size.y
		if line.has_meta("guide_inputs"):
			var id: String=line.get_meta("guide_inputs")
			groups[id]=groups.get(id,"")+" "+line.text
	check(rows.position.y+bottom<=552,"Controls guide rows finish inside the left panel")
	check(groups.size()==expected.size(),"Controls guide includes keyboard, standard pad, NES and touch sections")
	for id in expected:
		check(expected[id].all(func(fragment): return fragment in groups.get(id,"")),"Controls guide section explains its primary and alternate actions")
	press(JOY_BUTTON_B)

func check_hangar_return_focus():
	game.hangar()
	check(focus() != null and not focus().has_meta("hangar_item"), "Cold hangar keeps default Launch or Resume focus")
	for row in [["Settings", "settings"], ["Flight controls", "guide"], ["Flight modes", "modes"], ["Pilot archive", "archive"], ["Ship Workshop", "workshop"], ["Wi-Fi & online co-op", "online"]]:
		if not choose(row[0]): return
		check(game.state != "hangar", "Controller opens " + row[0])
		press(JOY_BUTTON_B)
		check(game.state == "hangar" and focus() != null and focus().get_meta("hangar_item","") == row[1],
			"Controller Back restores focus to " + row[0])
	game.hangar()
	check(focus() != null and not focus().has_meta("hangar_item"), "Submenu return focus is consumed, not sticky")

func check_modes():
	for format in game.FlightModes.FORMATS:
		if format == "Seeded Flight": continue
		game.hangar()
		if not choose("Flight modes") or not choose(format): return
		# Cards have their own picker and skip the ordinary crew screen.
		if format == game.ChallengeCards.MODE:
			check(game.state == "challenge_cards", "Controller opens the Challenge Cards picker")
			if not choose("Graveyard Haul"): return
		elif not choose("Choose difficulty"): return
		if not choose("Launch Danger"): return
		if format == game.ChallengeCards.MODE:
			check(game.run_challenge == "graveyard", "Controller launches the selected Challenge Card")
		check(game.state == "flight" and game.run_mode == format, "Controller launches " + format)
		game.finish(false)
		press(JOY_BUTTON_B)
		check(game.state == "hangar", "Controller returns from results for " + format)

	game.mode_screen(1, false)
	var code: LineEdit = game.spatial_menu.filter(func(control): return control is LineEdit)[0]
	check(select_control(code), "Controller reaches the shared flight field")
	press(JOY_BUTTON_A)
	check(game.controller_keyboard != null, "A opens an on-screen keyboard through the CRT view")
	if game.controller_keyboard == null: return
	press(JOY_BUTTON_X)
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_DPAD_RIGHT)
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_LEFT_SHOULDER)
	press(JOY_BUTTON_Y)
	press(JOY_BUTTON_START)
	check(code.text == "@", "Keyboard shift, caret, erase and Done edit the flight code")
	code.text = game.FlightModes.share_code(42,game.MAPS[0],0,0,[["Scout","Railgunner","Arc coil"]])
	if not choose("Load shared flight") or not choose("Launch Danger"): return
	check(game.state == "flight" and game.run_mode == "Seeded Flight", "Controller launches a shared flight")
	game.finish(false)

func check_online_menus():
	game.hangar()
	if not choose("Wi-Fi & online co-op"): return
	var name_field: LineEdit = game.spatial_menu.filter(func(control): return control is LineEdit)[0]
	check(select_control(name_field), "Controller reaches online text fields")
	press(JOY_BUTTON_A)
	if game.controller_keyboard == null:
		check(false, "A opens the editor for the online pilot name")
		return
	game.controller_keyboard.field.clear()
	press(JOY_BUTTON_DPAD_DOWN)
	press(JOY_BUTTON_A)
	game.online_menu.refresh()
	check(game.controller_keyboard != null, "An online refresh preserves the open editor")
	press(JOY_BUTTON_START)
	check(game.online_menu.display_name == "q" and focus() is LineEdit, "Online editor saves the value and retains focus across refresh")

	if not choose("Wi-Fi"): return
	# Entering this tab launches a real asynchronous scan. Search locks activation;
	# inject deterministic fixture rows only after normal navigation is re-enabled.
	var timeout := Time.get_ticks_msec()+4000
	while game.online.is_searching() and Time.get_ticks_msec()<timeout: await process_frame
	check(not game.online.is_searching(), "The controller's Wi-Fi scan completes")
	game.online.wifi_rooms.clear()
	for i in 3:
		game.online.wifi_rooms.append({"name": "Pilot %d" % (i+1), "address": "127.0.0.1", "port": 30000+i, "pilots": 1})
	game.online_menu.refresh()
	var list: ItemList = game.spatial_menu.filter(func(control): return control is ItemList)[0]
	check(select_control(list), "Controller can focus discovered lobbies")
	list.select(0)
	var activations := []
	list.item_activated.connect(func(index): activations.append(index))
	# Exercise the real selection callback and an activation without starting a connection.
	list.item_activated.disconnect(list.item_activated.get_connections()[0].callable)
	press(JOY_BUTTON_DPAD_DOWN)
	press(JOY_BUTTON_A)
	check(game.online_menu.selected_server == 1 and activations == [1], "Controller selects and activates a discovered lobby")
	press(JOY_BUTTON_DPAD_DOWN)
	press(JOY_BUTTON_DPAD_DOWN)
	check(focus() != list and game.online_menu.selected_server == 2, "Down leaves the lobby list after its last row")
	check(choose("By address") and focus().get_meta("online_tab", "") == "address", "Controller switches online tabs and keeps its focus")
	check(game.spatial_menu.any(func(control): return control.get_meta("field_label", "") == "Server IP or hostname"),
		"The direct address field is in the controller focus order")
	press(JOY_BUTTON_B)
	check(game.state == "hangar", "Circle returns from online setup")

func check_local_crew():
	game.crew_screen(4)
	game.pilot_pads = [2, 4, PAD, 9]
	press(JOY_BUTTON_X)
	check(game.controller_keyboard != null, "A far-side pilot opens their name editor")
	if game.controller_keyboard == null: return
	press(JOY_BUTTON_X, 4)
	press(JOY_BUTTON_A, 4)
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_START)
	check(game.local_pilot_names[2] == "1" and game.local_pilot_names[1].is_empty(),
		"Only the assigned controller edits its pilot name")
	press(JOY_BUTTON_X)
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_B)
	check(game.local_pilot_names[2] == "1", "Circle discards name edits")

	game.difficulty_screen(4)
	game.launch(4)
	Input.parse_input_event(button_event(JOY_BUTTON_DPAD_RIGHT, PAD, true))
	Input.flush_buffered_events()
	check(game.local_direction(2) == Vector2.RIGHT and game.local_direction(1) == Vector2.ZERO,
		"D-pad steering belongs to the assigned pilot")
	Input.parse_input_event(button_event(JOY_BUTTON_DPAD_RIGHT, PAD, false))
	Input.flush_buffered_events()
	press(JOY_BUTTON_A)
	check(game.pilots[2].cool > 0 and game.pilots[0].cool == 0, "Only the assigned pilot dashes")
	press(JOY_BUTTON_START)
	check(game.state == "pause", "Any assigned pilot can pause")
	press(JOY_BUTTON_START)

	game.start_exchange()
	press(JOY_BUTTON_RIGHT_SHOULDER, 2)
	check(game.dock_view == 2, "Bumpers cycle visible wingmate panels")
	game.flight_network.dock_action("service", "wish", 2)
	press(JOY_BUTTON_B)
	check(game.dock[2].service == "menu", "Circle backs out of a service for the assigned pilot")
	press(JOY_BUTTON_B)
	check(game.dock[2].get("service", "").is_empty() and game.dock[0].get("service", "").is_empty(),
		"Circle returns to that pilot's stock")

func check_replays():
	game.hangar()
	game.launch(1)
	game.pilot_pads = [PAD]
	game.archive.capture()
	game.age += 1.0
	game.archive.capture()
	press(JOY_BUTTON_BACK)
	check(not game.archive.clips.is_empty(), "Back saves a replay during flight")
	game.finish(false)
	if not choose("Save and watch replay"): return
	press(JOY_BUTTON_START)
	check(game.state == "replay" and game.archive.replay_paused, "Start pauses replay playback")
	press(JOY_BUTTON_B)
	check(game.state == "results", "Circle returns from a replay to results")

func check_switch_nes():
	check(game.is_switch_nes_pad("NES Controller (L)") and game.is_switch_nes_pad("Nintendo NES Controller (R)"),
		"Both official NES controller names are recognized")
	check(not game.is_switch_nes_pad("Nintendo SNES Controller") and not game.is_switch_nes_pad("Nintendo Switch Joy-Con (R)"),
		"SNES and Joy-Con devices keep their standard controls")
	game.nes_pads[PAD] = true
	game.crew_screen(2)
	game.pilot_pads = [2, PAD]
	press(JOY_BUTTON_BACK)
	check(game.controller_keyboard != null and game.controller_keyboard.owner_device == PAD, "NES Select edits its pilot name")
	if game.controller_keyboard == null: return
	game.controller_keyboard.field.clear()
	root.push_input(button_event(JOY_BUTTON_BACK, PAD, true))
	press(JOY_BUTTON_B)
	root.push_input(button_event(JOY_BUTTON_BACK, PAD, false))
	press(JOY_BUTTON_B)
	press(JOY_BUTTON_START)
	check(game.local_pilot_names[1] == "!", "NES Select+A shifts case and physical A enters the key with SDL's positional mapping")

	game.launch(2)
	game.pilot_pads = [2, PAD]
	game.nes_pads[PAD] = false
	game.auto_aim = false
	Input.parse_input_event(button_event(JOY_BUTTON_DPAD_LEFT, PAD, true))
	Input.flush_buffered_events()
	check(game.local_direction(1) == Vector2.LEFT and game.local_aim(1) == Vector2.LEFT and game.local_aim(0) == Vector2.ZERO,
		"The NES D-pad steers and aims only for the assigned pilot")
	Input.parse_input_event(button_event(JOY_BUTTON_DPAD_LEFT, PAD, false))
	Input.flush_buffered_events()
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_B)
	check(game.pilots[1].cool > 0 and game.pilots[1].brake > 0 and game.pilots[0].cool == 0,
		"NES A dashes and B brakes for its pilot with SDL's labeled mapping")

	game.archive.capture()
	game.age += 1.0
	game.archive.capture()
	var clips: int = game.archive.clips.size()
	root.push_input(button_event(JOY_BUTTON_BACK, PAD, true))
	press(JOY_BUTTON_B, 2)
	press(JOY_BUTTON_B)
	root.push_input(button_event(JOY_BUTTON_BACK, PAD, false))
	check(game.pilots[1].beacon_left > 0 and game.pilots[0].get("beacon_left", 0) == 0 and game.archive.clips.size() == clips,
		"Select+B places only the NES pilot's beacon and skips the replay shortcut")
	press(JOY_BUTTON_BACK)
	check(game.archive.clips.size() == clips + 1, "Tapping NES Select saves a replay")
	press(JOY_BUTTON_START)
	check(game.state == "pause", "NES Start pauses flight")
	press(JOY_BUTTON_START)
	check(game.state == "flight", "NES Start resumes flight")
	root.push_input(button_event(JOY_BUTTON_BACK, PAD, true))
	game.pad_connection_changed(PAD, false)
	check(not game.nes_pads.has(PAD) and not game.nes_select_held.has(PAD) and game.state == "pause",
		"Disconnecting the NES controller clears its modifier and pauses local flight")

func run_checks():
	display = Deck.instantiate()
	game = display.get_node("GameViewport/FlightGame")
	game.settings_path = "user://controller-test-%d.cfg" % OS.get_process_id()
	game.online.profile_path = "user://controller-test-online-%d.cfg" % OS.get_process_id()
	root.add_child(display)
	game.set_physics_process(false)
	game.set_process(false)
	game.sound = false
	game.music = false
	game.polish_nightmare = false
	await process_frame

	check_controller_axis_test()
	check_settings_controller_status()
	await check_controls_guide()
	check_hangar_return_focus()
	check_modes()
	await check_online_menus()
	check_local_crew()
	check_replays()
	check_switch_nes()
	# Let the deferred lobby listeners finish while the flight still exists.
	game.online.close()
	await process_frame
	await process_frame
	display.free()
	await process_frame
	print("Controller regression checks: ", "PASS" if failures == 0 else "FAIL")
	quit(failures)
