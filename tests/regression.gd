extends SceneTree

var failures = 0

func check(ok, message):
	if not ok:
		failures += 1
		push_error(message)

func _initialize():
	call_deferred("run_checks")

# This fixture measures an uninterrupted ordinary campaign; the optional encounter has its own suite.
func ordinary_campaign_seed(game):
	var seed_value := 69420
	while game.ChickenEvent.qualifies(seed_value):
		seed_value+=1
	game.run_seed=seed_value
	game.rng.seed=seed_value

func aim_axis(device, axis, value):
	var event = InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap_pad(device, button_index):
	var event = InputEventJoypadButton.new()
	event.device = device
	event.button_index = button_index
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func click_control(control: Control):
	var click := InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=control.get_global_transform_with_canvas()*(control.size*.5)
	click.global_position=click.position
	click.pressed=true
	root.push_input(click,true)
	click=click.duplicate()
	click.pressed=false
	root.push_input(click,true)

func check_crew_navigation(game):
	game.hangar()
	var solo=game.buttons.find(game.buttons.filter(func(b): return b.text=="Launch solo")[0])
	game.buttons[solo].grab_focus()
	aim_axis(33, JOY_AXIS_LEFT_Y, .55)
	check(root.gui_get_focus_owner() == game.buttons[solo], "Partial stick tilt keeps the shared menu selection")
	aim_axis(33, JOY_AXIS_LEFT_Y, .95)
	check(root.gui_get_focus_owner() == game.buttons[solo+1], "One stick tilt moves exactly one item in the shared menu")
	game._process(.5)
	aim_axis(33, JOY_AXIS_LEFT_Y, .54)
	aim_axis(33, JOY_AXIS_LEFT_Y, .92)
	check(root.gui_get_focus_owner() == game.buttons[solo+1], "Holding or wobbling the stick does not repeat navigation")
	aim_axis(33, JOY_AXIS_LEFT_Y, 0.0)
	game.buttons[solo+2].disabled = true
	tap_pad(33, JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() == game.buttons[solo+3], "One D-pad press skips a disabled menu button")
	tap_pad(33, JOY_BUTTON_DPAD_UP)
	check(root.gui_get_focus_owner() == game.buttons[solo+1], "D-pad navigates from a nonzero controller ID")
	tap_pad(33, JOY_BUTTON_A)
	check(game.state == "crew" and game.pilot_menu_buttons.size()==2 and game.buttons.any(func(b):return b.text=="Choose difficulty  /  Pilot 01") and game.buttons.any(func(b):return b.get_meta("crew_locker",-1)==0) and game.buttons.any(func(b):return b.get_meta("crew_locker",-1)==1), "Cross opens the two-seat outfit selection from a nonzero controller ID")
	if game.pilot_menu_outlines.size() != 2:
		check(false, "Local co-op draws two selectors")
		return
	game.pilot_pads = [33, 22]
	check(game.pilot_menu_outlines[0].position == game.buttons[0].position and game.pilot_menu_outlines[1].position == game.buttons[3].position, "Both selectors start on their own hulls")
	aim_axis(33, JOY_AXIS_LEFT_Y, .9)
	check(game.crew_cursor == [1, 0], "Player 1's stick moves only Player 1's selector")
	aim_axis(22, JOY_AXIS_LEFT_Y, .9)
	check(game.crew_cursor == [1, 1], "Player 2 can move even while Player 1 holds the stick")
	aim_axis(22, JOY_AXIS_LEFT_Y, 0.0)
	aim_axis(22, JOY_AXIS_LEFT_Y, .9)
	check(game.crew_cursor == [1, 2], "Returning to center allows the next step")
	var wing_weapon = game.hardpoints[1]
	var lead_build = game.tracks[0]
	tap_pad(22, JOY_BUTTON_A)
	check(game.crew_cursor == [1, 2] and game.hardpoints[1] != wing_weapon and game.tracks[0] == lead_build, "Player 2's Cross changes only their selected weapon and both selections survive")
	check(game.pilot_menu_outlines[0].position == game.buttons[1].position and game.pilot_menu_outlines[1].position == game.buttons[5].position, "Highlights follow both cursors after rebuilding the screen")
	tap_pad(33, JOY_BUTTON_LEFT_STICK)
	check(game.tracks[0] != lead_build and game.crew_cursor == [1, 2], "Player 1 can confirm their own build with the stick click")
	tap_pad(22, JOY_BUTTON_B)
	check(game.state == "crew", "Pilot 2's Circle leaves both pilots in crew selection")

	var name_fields = game.ui.get_children().filter(func(node): return node is LineEdit)
	check(name_fields.size() == 2, "The local crew screen has a name field for each pilot")
	if name_fields.size() == 2:
		name_fields[0].grab_focus()
		name_fields[0].edit()
		var letter := InputEventKey.new()
		letter.physical_keycode = KEY_W
		letter.keycode = KEY_W
		letter.unicode = "W".unicode_at(0)
		letter.pressed = true
		root.push_input(letter)
		check(name_fields[0].text == "W" and game.crew_cursor == [1, 2], "Typing in a name field leaves both crew selectors in place")
		var submit := InputEventKey.new()
		submit.keycode = KEY_ENTER
		submit.pressed = true
		root.push_input(submit)
		check(root.gui_get_focus_owner() == null and game.crew_cursor == [1, 2], "Submitting a name restores the crew keyboard controls")
		name_fields[1].grab_focus()
		name_fields[1].text = "  Łuna  "
		name_fields[1].release_focus()

	var key = InputEventKey.new()
	key.physical_keycode = KEY_S
	key.pressed = true
	game._input(key)
	key.physical_keycode = 0
	key.keycode = KEY_UP
	game._input(key)
	check(game.crew_cursor == [2, 1], "The two keyboard control sets move their own selectors")
	var wing_build = game.tracks[1]
	key.keycode = KEY_ENTER
	game._input(key)
	check(game.tracks[1] != wing_build and game.crew_cursor == [2, 1], "Player 2 can confirm their selected build from the keyboard")
	tap_pad(33, JOY_BUTTON_DPAD_DOWN)
	tap_pad(33, JOY_BUTTON_A)
	check(game.state == "difficulty", "Player 1 can select the shared difficulty action")
	game.back_from_difficulty()
	check(game.crew_cursor == [3, 1] and game.pilot_pads == [33, 22], "Backing out of difficulty preserves both selectors and pad assignments")
	tap_pad(33, JOY_BUTTON_A)
	game.pad_connection_changed(33, false)
	game.pad_connection_changed(44, true)
	game.launch(2)
	check(game.state == "flight" and game.pilot_pads == [44, 22], "Launch preserves a controller replacement and the other pilot's assignment")
	check(game.pilot_display_name(0) == "W" and game.pilot_display_name(1) == "Łuna", "Local names follow their own ships into flight")
	game.hardpoints[1] = wing_weapon
	game.tracks[0] = lead_build
	game.tracks[1] = wing_build
	aim_axis(33, JOY_AXIS_LEFT_Y, 0.0)
	aim_axis(22, JOY_AXIS_LEFT_Y, 0.0)

func check_flight_setup_navigation(game):
	game.hangar()
	var original_map: String=game.selected_map
	game.selected_map=game.MAPS[0]
	game.difficulty_screen(1)
	var previous: Button=game.buttons.filter(func(b): return b.get_meta("stage_step",0)==-1)[0]
	var following: Button=game.buttons.filter(func(b): return b.get_meta("stage_step",0)==1)[0]
	following.grab_focus()
	tap_pad(33,JOY_BUTTON_DPAD_LEFT)
	check(root.gui_get_focus_owner()==previous,"The D-pad crosses stage controls horizontally")
	tap_pad(33,JOY_BUTTON_A)
	check(game.selected_map==game.MAPS.back() and root.gui_get_focus_owner().get_meta("stage_step",0)==-1,
		"Previous stage wraps and retains focus after changing the preview")
	game.cycle_map(1)
	check(game.selected_map==game.MAPS[0],"Next stage wraps back to the first map")
	game.mode_screen(1,true)
	tap_pad(33,JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner().text=="Quick Flight","The D-pad follows the two-column mode layout")
	var code: LineEdit=game.ui.get_children().filter(func(node): return node is LineEdit)[0]
	code.text="NW1.!!!!"
	code.text_submitted.emit(code.text)
	check(game.state=="modes" and code.text=="NW1.!!!!" and root.gui_get_focus_owner()==code,
		"An invalid code stays available for correction")
	code.text=game.FlightModes.share_code(42,game.MAPS.back(),0,0,[["Scout","Railgunner","Arc coil"]])
	code.text_submitted.emit(code.text)
	check(game.state=="difficulty" and game.selected_mode=="Seeded Flight" and game.selected_map==game.MAPS.back()
		and game.buttons.filter(func(b): return b.has_meta("stage_step")).is_empty(),
		"Submitting a valid code previews its fixed destination")
	game.selected_map=original_map
	game.hangar()

func check_rail_aim(game):
	game.launch(2)
	game.pilot_pads = [0, 1]
	var pilot = game.pilots[0]
	var wing = game.pilots[1]
	var start = pilot.p
	var heading = Vector2(1, -1).normalized()
	aim_axis(0, JOY_AXIS_RIGHT_X, 0.7)
	aim_axis(0, JOY_AXIS_RIGHT_Y, -0.7)
	aim_axis(1, JOY_AXIS_RIGHT_Y, 0.8)
	game.move_pilot(0, .1)
	game.move_pilot(1, .1)
	check(game.rounds.size() == 2, "Both sticks auto-fire with no enemy in range")
	if game.rounds.size() == 2:
		check(game.rounds[0].v.normalized().is_equal_approx(heading), "P1 fires diagonally along the right stick")
		check(game.rounds[1].v.normalized().is_equal_approx(Vector2.DOWN), "P2 fires along its own right stick")
	check(pilot.p == start, "Right stick aiming does not move the ship")
	game.move_pilot(0, .016)
	check(game.rounds.size() == 2, "Aimed shots respect the rail cooldown")
	game.spawn_enemy("sentinel")
	game.swarm.back().p = pilot.p + Vector2.LEFT * 80
	game.move_pilot(0, pilot.fire + .016)
	check(game.rounds.size() == 3, "Holding aim keeps auto-firing")
	if game.rounds.size() == 3:
		check(game.rounds.back().v.normalized().is_equal_approx(heading), "Right stick overrides a nearby enemy in another direction")

	game.rounds.clear()
	aim_axis(0, JOY_AXIS_RIGHT_X, 0.06)
	aim_axis(0, JOY_AXIS_RIGHT_Y, 0.0)
	aim_axis(1, JOY_AXIS_RIGHT_Y, 0.0)
	pilot.fire = 0
	wing.fire = 0
	game.move_pilot(0, .016)
	game.move_pilot(1, .016)
	check(game.rounds.size() == 2, "Centered sticks restore nearest-enemy auto-aim")
	if game.rounds.size() == 2:
		check(game.rounds[0].v.normalized().is_equal_approx(Vector2.LEFT), "Stick drift inside the deadzone keeps auto-aim")
		check(game.rounds[1].v.normalized().is_equal_approx(Vector2.LEFT), "Releasing the right stick restores auto-aim")
	aim_axis(0, JOY_AXIS_RIGHT_X, 0.0)

	game.options()
	check(game.buttons[3].text.ends_with("On"), "Auto Aim defaults to on")
	game.buttons[3].pressed.emit()
	check(game.buttons[3].text.ends_with("Off") and root.gui_get_focus_owner() == game.buttons[3], "The Settings toggle shows Off and keeps focus")
	var reopened = load("res://FlightGame.tscn").instantiate()
	reopened.settings_path = game.settings_path
	root.add_child(reopened)
	check(not reopened.auto_aim, "Auto Aim Off survives restarting the game")
	reopened.free()
	game.rounds.clear()
	pilot.fire = 0
	wing.fire = 0
	game.move_pilot(0, .016)
	game.move_pilot(1, .016)
	check(game.rounds.is_empty(), "Auto Aim Off keeps both centered controllers from firing at nearby enemies")
	aim_axis(0, JOY_AXIS_RIGHT_X, 0.7)
	game.move_pilot(0, .016)
	check(game.rounds.size() == 1 and game.rounds.back().v.normalized().is_equal_approx(Vector2.RIGHT), "Manual stick aim still fires with Auto Aim Off")
	aim_axis(0, JOY_AXIS_RIGHT_X, 0.0)

	game.rounds.clear()
	var key = InputEventKey.new()
	key.keycode = KEY_UP
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	game.move_pilot(1, .016)
	check(game.rounds.size() == 1 and game.rounds.back().v.normalized().is_equal_approx(Vector2.UP), "Keyboard movement aims and fires with Auto Aim Off and a centered controller")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	game.buttons[3].pressed.emit()
	check(game.auto_aim and game.buttons[3].text.ends_with("On"), "The Settings toggle can turn Auto Aim back on")

func check_touch_joystick(game):
	game.options()
	var joystick_button: Button = game.buttons.filter(func(b): return b.text.begins_with("Virtual joystick"))[0]
	var setting_index: int = game.buttons.find(joystick_button)
	check(joystick_button.text.ends_with("On"), "Virtual joystick defaults to on")

	var press := InputEventScreenTouch.new()
	press.index = 3
	press.position = Vector2(270,400)
	press.pressed = true
	var drag := InputEventScreenDrag.new()
	drag.index = press.index
	drag.position = press.position + Vector2(100,0)
	var release := press.duplicate() as InputEventScreenTouch
	release.pressed = false

	root.push_input(press,true)
	check(game.touch_sticks.is_empty(), "Touching Settings does not activate the flight joystick")
	game.launch(2)
	root.push_input(press,true)
	check(game.touch_sticks.has(0) and game.touch_sticks[0].origin == press.position
		and game.direction(0) == Vector2.ZERO, "The joystick starts neutral at the point touched")
	var other_drag := drag.duplicate() as InputEventScreenDrag
	other_drag.index += 1
	root.push_input(other_drag,true)
	check(game.direction(0) == Vector2.ZERO, "A second finger does not steer the active joystick")
	root.push_input(drag,true)
	check(game.direction(0).is_equal_approx(Vector2.RIGHT) and game.direction(1) == Vector2.ZERO,
		"Dragging beyond the joystick radius steers only the first local pilot at full speed")
	game.auto_aim = false
	check(game.local_aim(0).is_equal_approx(Vector2.RIGHT), "Touch steering also provides aim with Auto Aim off")
	game.auto_aim = true
	root.push_input(release,true)
	check(game.touch_sticks.is_empty() and game.direction(0) == Vector2.ZERO, "Lifting the finger hides the joystick and stops steering")

	root.push_input(press,true)
	root.push_input(drag,true)
	game.show_pause()
	game.resume()
	root.push_input(drag,true)
	check(game.touch_sticks.is_empty() and game.direction(0) == Vector2.ZERO, "Resuming flight requires a fresh touch")

	game.options()
	game.buttons[setting_index].pressed.emit()
	check(game.buttons[setting_index].text.ends_with("Off") and root.gui_get_focus_owner() == game.buttons[setting_index],
		"The joystick switch updates and keeps focus")
	var reopened = load("res://FlightGame.tscn").instantiate()
	reopened.settings_path = game.settings_path
	root.add_child(reopened)
	check(not reopened.touch_joystick_enabled, "Virtual joystick Off survives restarting the game")
	reopened.free()
	game.launch(1)
	root.push_input(press,true)
	root.push_input(drag,true)
	check(game.touch_sticks.is_empty() and game.direction(0) == Vector2.ZERO, "Disabling the joystick prevents touch steering")
	game.options()
	game.buttons[setting_index].pressed.emit()

func check_local_squad(game):
	game.hangar()
	game.buttons.filter(func(b): return b.text=="Launch local co-op")[0].pressed.emit()
	game.buttons.back().pressed.emit()
	check(game.pilot_menu_buttons.size()==3 and game.buttons.back().text.ends_with("3"), "Crew size selector opens three pilot loadouts")
	game.launch(3)
	var upper_right := InputEventScreenTouch.new()
	upper_right.pressed=true
	upper_right.position=Vector2(850,175)
	root.push_input(upper_right,true)
	check(game.squad==3 and game.touch_sticks.has(2) and not game.touch_sticks.has(3),
		"A three-pilot flight assigns the upper right to P3, matching the full-width top split pane")
	upper_right.pressed=false
	root.push_input(upper_right,true)
	check(game.touch_sticks.is_empty(), "Releasing P3 in the unoccupied fourth corner leaves no ghost stick")

	game.crew_screen(3)
	game.buttons.back().pressed.emit()
	check(game.pilot_menu_buttons.size()==4 and game.buttons.back().text.ends_with("4"), "Crew size selector opens four pilot loadouts")
	for slot in 4:
		var hull_button: Button = game.pilot_menu_buttons[slot][0]
		var selected: Button = game.pilot_menu_buttons[slot][game.crew_cursor[slot]]
		var right := Vector2.RIGHT if slot<2 else Vector2.LEFT
		check(hull_button.get_global_transform().x.is_equal_approx(right)
			and game.pilot_menu_outlines[slot].get_global_transform().is_equal_approx(selected.get_global_transform()),
			"Only the far-side pilots' crew cards and focus outlines rotate")
	game.change_local_pilot_name("Quill",3)
	var original_hull: String = game.local_hull(3)
	click_control(game.pilot_menu_buttons[3][0])
	var fourth_hull: String = game.local_hull(3)
	check(fourth_hull!=original_hull,"A click on the rotated hull button changes Pilot 4's selection")
	game.buttons.filter(func(b): return b.text=="Choose difficulty  /  Pilot 01")[0].pressed.emit()
	check(game.state=="difficulty" and game.difficulty_crew==4, "Flight setup uses the selected crew size")
	game.buttons.filter(func(b): return b.has_meta("launch_flight"))[0].pressed.emit()
	game.buttons.filter(func(b): return b.text=="Start new flight")[0].pressed.emit()
	check(game.pilots.size()==4 and game.pilots[3].rig==fourth_hull and game.pilot_display_name(3)=="Quill",
		"All four selected pilots launch together")
	var original_layout: int = game.hud_layout
	for layout in game.HUD_LAYOUTS.size():
		game.hud_layout=layout
		check(game.pilot_hud_transform(0).x.is_equal_approx(Vector2.RIGHT)
			and game.pilot_hud_transform(2).x.is_equal_approx(Vector2.LEFT)
			and game.pilot_hud_transform(3).origin.x>game.SIZE.x*.5,
			"Far-side stats face the top edge in every HUD layout")
	game.hud_layout=original_layout
	game.active_pilot=3
	game.manifest()
	check(game.buttons[0].get_global_transform().x.is_equal_approx(Vector2.LEFT),"Pilot 4 reads their cargo manifest from the top edge")
	click_control(game.buttons[0])
	check(game.active_pilot==0 and game.buttons[0].get_global_transform().x.is_equal_approx(Vector2.RIGHT),
		"Switching from the flipped manifest to Pilot 1 restores the upright view")
	game.resume()

	var corners := [Vector2(200,450),Vector2(850,450),Vector2(200,175),upper_right.position]
	var headings := [Vector2.RIGHT,Vector2.UP,Vector2.DOWN,Vector2.LEFT]
	for slot in 4:
		var press := InputEventScreenTouch.new()
		press.index=30+slot
		press.position=corners[slot]
		press.pressed=true
		root.push_input(press,true)
		var drag := InputEventScreenDrag.new()
		drag.index=press.index
		drag.position=press.position+headings[slot]*500
		root.push_input(drag,true)
	check(game.touch_sticks.size()==4,"Each corner can hold a joystick at the same time")
	for slot in 4:
		check(game.direction(slot).is_equal_approx(headings[slot]),"Each finger steers its original pilot even after crossing into another corner")
		var start: Vector2 = game.pilots[slot].p
		game.move_pilot(slot,.05)
		check((Vector2(game.pilots[slot].p)-start).dot(headings[slot])>0,"Each joystick moves its ship")
	var release := InputEventScreenTouch.new()
	release.index=32
	root.push_input(release,true)
	check(game.touch_sticks.size()==3 and game.direction(2)==Vector2.ZERO
		and game.direction(3).is_equal_approx(Vector2.LEFT),"Lifting one finger stops only its own pilot")

	game.start_exchange()
	check(game.touch_sticks.is_empty() and game.dock.size()==4,"Docking clears every joystick and gives each pilot a shop")
	game.pilot_pads=[33,22,44,55]
	tap_pad(44,JOY_BUTTON_A)
	check(game.dock_view==2 and game.dock.all(func(entry): return not entry.ready),
		"A hidden pilot can reveal their dock with a controller before taking an action")
	click_control(game.buttons.filter(func(b): return b.text=="P4")[0])
	check(game.dock_view==3 and not game.pilot_menu_buttons[3].is_empty(),"The fourth pilot can open their shop from the tabs")
	var services: Button = game.pilot_menu_buttons[3].filter(func(b): return b.text=="Services")[0]
	click_control(services)
	var loan: Button = game.pilot_menu_buttons[3].filter(func(b): return b.text.begins_with("Borrow"))[0]
	check(loan.get_global_transform().x.is_equal_approx(Vector2.LEFT),"Exchange services face the pilot using the shop")
	click_control(game.pilot_menu_buttons[3].filter(func(b): return b.text=="Stock")[0])
	check(game.save_flight(),"A four-pilot local flight can be saved at the Exchange")
	var checkpoint: Dictionary = game.FlightSave.read(game.settings_path,false)
	check(checkpoint.get("squad")==4,"The local save accepts a four-pilot crew")
	if checkpoint.is_empty(): return
	game.hangar()
	game.buttons.filter(func(b): return b.text=="Resume flight")[0].pressed.emit()
	check(game.state=="shop" and game.squad==4 and game.pilot_display_name(3)=="Quill","Continuing a local save restores the full crew and dock")
	for slot in 4:
		if slot>0: game.view_dock_pilot(slot)
		var ready: Button = game.buttons.filter(func(b): return b.get_meta("dock_action",[])==[slot,"leave",""])[0]
		click_control(ready)
	check(game.state=="flight" and game.touch_sticks.is_empty(),"All four pilots can ready up and resume with fresh controls")
	game.change_local_pilot_name("",3)

func check_ore_deposits(game):
	game.launch(1)
	check(game.ore_deposits.size()==1, "The first wave opens with an ore deposit")
	if game.ore_deposits.is_empty(): return
	var ore=game.ore_deposits[0]
	var pilot=game.pilots[0]
	ore.p=pilot.p+Vector2(120,0)
	pilot.power=1
	pilot.spread=1
	for hit in 3:
		pilot.fire=0
		game.move_pilot(0,.016)
		game.move_ammo(.20)
		game.resolve_hits()
		check(game.salvage.size()==(2 if hit==2 else 0), "Rail hits drop scrap only when the deposit breaks")
	check(game.ore_deposits.is_empty(), "Broken ore leaves the arena")
	game.begin_round()
	check(game.ore_deposits.is_empty(), "Ore spawns once per wave")
	game.resolve_hits()
	check(game.salvage.size()==2 and game.salvage.all(func(g): return g.get("scrap",false)), "A deposit drops two scrap pickups once")
	pilot.p=ore.p
	game.collect(.10)
	game.collect(.10)
	check(pilot.wallet==5 and game.salvage.is_empty(), "Flying close collects two scrap")
	check(game.xp==0 and game.kills==0 and game.score==0, "Ore gives wallet income without combat rewards")

	game.launch(2)
	ore=game.ore_deposits[0]
	game.radial_hit(ore.p,1,3,game.GOLD)
	game.resolve_hits()
	game.pilots[1].p=ore.p
	game.collect(.10)
	game.collect(.10)
	check(game.pilots[0].wallet==4 and game.pilots[1].wallet==4, "Either pilot can collect the crew's shared scrap")
	game.age=game.next_dock-.01
	game.advance(.016)
	game.leave_exchange()
	game.leave_exchange(1)
	game.advance(.016)
	check(game.ore_deposits.size()==1, "A fresh deposit appears after the dock")

func check_warden(game):
	game.launch(1)
	game.sound=false
	game.age=240
	game.swarm.clear()
	game.spawn_enemy("warden")
	var boss=game.swarm.back()
	var pilot=game.pilots[0]
	boss.p=Vector2(480,300)
	pilot.p=Vector2(700,300)
	pilot.power=0
	pilot.blade=0
	check(game.warden_hull()==465, "Warden hull has a floor of 465 on solo Danger 0")
	pilot.power=10000
	check(game.warden_hull()==1800, "Warden hull caps at 1800 on solo Danger 0")
	pilot.power=20
	check(game.warden_hull()>boss.maxhp, "Warden hull scales with upgraded firepower")
	boss.reinforce=0
	game.move_swarm(.016)
	check(game.swarm.size()==1, "The Warden opens without reinforcements")
	game.enemy_volley(boss)
	check(game.threats.size()==10, "Phase one opens with two waves of aimed rails")
	var shot=game.threats[0]
	game.threats=[shot]
	shot.p=pilot.p
	pilot.shield=0
	game.move_ammo(0)
	check(is_equal_approx(pilot.hp,pilot.maxhp-1.5), "A Warden bolt deals more damage than a normal bolt")
	game.enemy_volley(boss)
	check(game.threats.size()==20, "Phase one alternates with a ring of fire")
	for next_phase in [1,2]:
		game.radial_hit(boss.p,1,boss.maxhp*2,game.GOLD)
		var threshold=boss.maxhp*game.WARDEN_THRESHOLDS[next_phase-1]
		check(boss.hp==threshold and not game.resolve_hits(), "Burst damage stops at the next hull threshold")
		game.move_swarm(.016)
		check(boss.phase==next_phase and boss.shift>0 and boss.warn==0, "Crossing a threshold enters the next phase and cancels the last attack")
		game.radial_hit(boss.p,1,boss.maxhp*2,game.GOLD)
		check(boss.hp==threshold, "The phase shift briefly protects the hull")
		game.move_swarm(game.WARDEN_PHASE_SHIFT)
		game.move_swarm(.016)
		check(boss.warn>0 and game.warden_attack(boss)==game.WardenAttack.CHARGE, "The new phase opens with a telegraphed charge")
		var warned_end=game.warden_charge_end(boss.p,boss.aim)
		pilot.p.y+=100
		game.move_swarm(boss.warn+.001)
		check(boss.get("charge_to")==warned_end, "Moving during the warning does not redirect the charge lane")
		var charge_start: Vector2=boss.p
		pilot.p=charge_start.move_toward(warned_end,45)
		pilot.shield=0
		pilot.hp=pilot.maxhp
		game.move_swarm(.05)
		check(boss.p.distance_to(charge_start)>20 and is_equal_approx(pilot.hp,pilot.maxhp-2), "The charge rushes down the lane and deals heavy contact damage")
		game.move_swarm(1.2)
		check(not boss.has("charge_to") and boss.p==warned_end, "The charge ends at the marked endpoint")
		pilot.p=Vector2(700,300)
		boss.p=Vector2(480,300)
		game.threats.clear()
		game.enemy_volley(boss)
		check(game.threats.size()==(16 if next_phase==1 else 44), "The charge is followed by a split volley or an overload double ring")
		game.swarm=[boss]
		boss.reinforce=0
		game.move_swarm(.016)
		var support=game.swarm.slice(1).map(func(enemy): return enemy.kind)
		check(support==(["raider"] if next_phase==1 else ["spitter","lancer"]), "Later Warden phases call smaller reinforcement waves")
	game.hit_target(boss,boss.maxhp,0)
	check(game.resolve_hits(), "Warden can be defeated after reaching Overload")

func check_split_rail(game):
	var equipped=game.hardpoints[0]
	for stacks in [1,3]:
		var copies=1+stacks
		var scale=pow(.85,stacks)
		for weapon in ["Arc coil","Seeker rack","Pulse emitter","Lance beam","Shard fan","Rift mine"]:
			game.hardpoints[0]=weapon
			game.launch(1)
			var pilot=game.pilots[0]
			for i in stacks: game.fit_module(pilot,"Split rail")
			game.ore_deposits.clear()
			game.spawn_enemy("sentinel")
			var target=game.swarm.back()
			target.p=pilot.p+Vector2(35,0)
			target.hp=100
			var distant_target=null
			if weapon=="Lance beam":
				game.spawn_enemy("raider")
				distant_target=game.swarm.back()
				distant_target.p=pilot.p+Vector2(290,0)
				distant_target.hp=100
			pilot.secondary_clock=0
			game.fire_secondary(pilot,.016)
			var base_damage: float
			match weapon:
				"Arc coil":
					check(game.weapon_traces.size()==copies,"Split Rail adds lightning arcs")
					base_damage=1.4
				"Seeker rack":
					check(game.missiles.size()==copies,"Split Rail adds homing missiles")
					if stacks==3:
						game.save_flight()
						game.FlightSave.restore(game,game.FlightSave.read(game.settings_path,false))
						target=game.swarm.back()
						check(game.split_rail_rank(game.pilots[0])==stacks and game.missiles.size()==copies,"Split Rail and its missiles survive resuming")
					for frame in 30: game.move_missiles(.016)
					base_damage=2.6
				"Pulse emitter":
					check(game.weapon_traces.size()==copies,"Split Rail adds separate pulses")
					base_damage=2.0
				"Lance beam":
					check(game.weapon_traces.size()==copies,"Split Rail adds lance beams")
					base_damage=2.0
					check(is_equal_approx(100-distant_target.hp,base_damage*scale),"The center lance still hits a narrow target at long range")
				"Shard fan":
					check(game.rounds.size()==5*copies,"Split Rail adds a full fan of shards")
					for frame in 24: game.move_ammo(.016)
					base_damage=5*.65
				"Rift mine":
					check(game.rift_mines.size()==copies,"Split Rail adds rift mines")
					game.move_rift_mines(.3)
					check(target.hp==100,"Split mines still have to arm")
					game.move_rift_mines(.2)
					base_damage=3.0
			check(is_equal_approx(100-target.hp,base_damage*copies*scale),"Split Rail scales the damage of "+weapon)
	game.hardpoints[0]=equipped
	game.launch(2)
	var pilot=game.pilots[0]
	var rail_power=pilot.power
	game.fit_module(pilot,"Split rail")
	game.fit_module(pilot,"Orbit blades")
	game.spawn_enemy("sentinel")
	var target=game.swarm.back()
	target.p=pilot.p+Vector2(35,0)
	pilot.fire=0
	game.move_pilot(0,.016)
	check(game.rounds.size()==2 and game.rounds.all(func(shot): return is_equal_approx(shot.power,rail_power*.85)),"Split Rail retains the extra rail and its damage modifier")
	var hull=target.hp
	game.orbit_blade_hit(pilot,target,0,35)
	game.orbit_blade_hit(pilot,target,0,35)
	check(is_equal_approx(hull-target.hp,pilot.blade*2*.85),"Orbit Blades split while retaining their hit cooldown")
	check(game.split_rail_rank(game.pilots[1])==0,"Split Rail applies only to the pilot who installs it")

func check_prototype_equipment(game):
	game.launch(2)
	for pilot in game.pilots: pilot.wallet=150
	game.start_exchange()
	for entry in game.dock:
		check(entry.stock.any(func(key): return key in game.Catalog.FEATURED_ITEMS), "Fresh stock offers a signature piece to each pilot")
	for family in game.Catalog.PROTOTYPE_SETS:
		var names=family[2].split("|")
		var pilot=1 if family[0]=="Star eater" else 0
		var pieces=names if family[0]=="Thunder express" else names.slice(0,1)
		for piece in pieces:
			game.dock[pilot].stock=[piece]
			game.buy(piece,pilot)
	game.leave_exchange(0)
	game.leave_exchange(1)
	var lead=game.pilots[0]
	var wing=game.pilots[1]
	game.stage_sites.clear()
	lead.p=Vector2(330,310)
	wing.p=Vector2(790,310)
	lead.a=0.0
	game.spawn_enemy("drone")
	var target=game.swarm.back()
	target.p=lead.p+Vector2(140,0)
	target.hp=12
	game.spawn_enemy("drone")
	var off_lane=game.swarm.back()
	off_lane.p=lead.p+Vector2(140,60)
	off_lane.hp=12
	game.dash(0)
	check(target.hp==6 and off_lane.hp==12, "Thunder express Evolution hits for six damage along the dash lane")
	game.dash(1)
	check(target.hp==6, "The other pilot does not inherit the dash beam")

	for i in 3:
		game.salvage.append({"p":wing.p,"used":false})
	game.salvage.append({"p":lead.p,"used":false})
	game.salvage.append({"p":wing.p,"used":false,"scrap":true})
	check(not game.collect(0) and wing.crystal_charge==3, "Hunger core charges from its owner's XP crystals")
	game.suspend_flight()
	game.buttons[0].pressed.emit()
	game.stage_sites.clear()
	lead=game.pilots[0]
	wing=game.pilots[1]
	check(wing.crystal_charge==3 and lead.cargo.has("Railway spike"), "Prototype gear and partial crystal charge survive a checkpoint")
	target=game.swarm[0]
	target.p=wing.p+Vector2(90,0)
	game.salvage.append({"p":wing.p,"used":false})
	check(game.collect(0) and wing.crystal_charge==0 and target.hp==4, "The fourth crystal discharges Hunger core against nearby targets")

	lead.shield=0
	game.damage(lead)
	game.damage(lead)
	check(game.rounds.size()==10, "Reprisal drum launches one ring of shards per damaging hit")
	target.p=lead.p+Vector2(60,0)
	game.move_ammo(.12)
	check(target.hp==2, "Reprisal shards deal damage through normal projectile collision")

func check_projectiles_and_run_controls(game):
	game.launch(1)
	var lead=game.pilots[0]
	var enter=InputEventKey.new()
	enter.keycode=KEY_ENTER
	enter.pressed=true
	game._input(enter)
	check(lead.boost>0, "The solo arrow-key layout can dash with Enter")

	game.spawn_enemy("drone")
	var far=game.swarm.back()
	far.p=Vector2(190,190)
	game.spawn_enemy("drone")
	var near=game.swarm.back()
	near.p=Vector2(130,190)
	game.rounds=[{"p":Vector2(100,190),"v":Vector2(600,0),"power":1,"left":1.0,"pierce":0,"hit":[]}]
	game.move_ammo(.2)
	check(near.hp==0 and far.hp==1, "A rail crossing both targets hits the nearer drone first")

	near.hp=1
	game.rounds=[{"p":Vector2(100,190),"v":Vector2(600,0),"power":1,"left":1.0,"pierce":1,"hit":[]}]
	game.move_ammo(.2)
	check(near.hp==0 and far.hp==0, "A piercing rail can contact both targets during one update")

	lead.p=Vector2(140,280)
	lead.shield=0.0
	var hull_before=lead.hp
	game.threats=[{"p":Vector2(100,280),"v":Vector2(400,0),"left":1.0,"gold":false}]
	game.move_ammo(.2)
	check(lead.hp==hull_before-1, "A hostile bolt still hits when it crosses a pilot between frames")
	game.pause_run()
	game.buttons.back().pressed.emit()
	check(game.state=="pause" and game.buttons[0].text=="Cancel", "Ending a run opens a confirmation with a safe default")
	game.buttons[0].pressed.emit()
	check(game.state=="pause" and not game.FlightSave.read(game.settings_path,false).is_empty(), "Canceling keeps the flight and returns to pause")
	game.buttons.back().pressed.emit()
	game.buttons.back().pressed.emit()
	check(game.state=="results" and game.FlightSave.read(game.settings_path,false).is_empty(), "Confirming the action ends the flight and clears its checkpoint")

	var previous_map=game.run_map
	game.selected_map="Ember Reach" if previous_map=="Heliopause" else "Heliopause"
	game.buttons[0].pressed.emit()
	check(game.state=="flight" and game.run_map==previous_map, "Launch again uses the map from the run that just ended")
	game.difficulty_screen(2)
	game.buttons.filter(func(b): return b.has_meta("launch_flight"))[0].pressed.emit()
	check(game.buttons[0].text=="Back to difficulty" and game.squad==1, "Launching over a saved flight asks before replacing it")
	game.buttons[0].pressed.emit()
	var saved=game.FlightSave.read(game.settings_path,false)
	check(game.state=="difficulty" and saved.squad==1, "Backing out keeps the original checkpoint")

func check_gear_tradeoffs(game):
	game.launch(1)
	game.auto_aim=true
	game.pilots[0].wallet=100
	game.start_exchange()
	game.dock[0].stock=["Crimson cell","Salvage claw","Recycler drum","Wake battery"]
	game.buy("Crimson cell")
	game.dock[0].stock.append("Crimson cell")
	game.buy("Crimson cell")
	game.buy("Salvage claw")
	game.buy("Recycler drum")
	game.buy("Wake battery")
	game.dock[0].stock=["Ghost exhaust"]
	game.buy("Ghost exhaust")
	var pilot=game.pilots[0]
	check(is_equal_approx(game.repair_strength(pilot,2),2.0*.95*.95), "Only the two Crimson cells reduce repair strength")
	game.trade_in("Crimson cell",0)
	check(is_equal_approx(game.repair_strength(pilot,2),2.0*.95), "Trading one copy reverses its penalty exactly")
	var output_before_lens = pilot.power/game.rail_interval(pilot)
	game.dock[0].stock=["Ballast plate","Glass lens","Slip fins"]
	for key in game.dock[0].stock.duplicate():
		game.buy(key)
	game.save_flight()
	var checkpoint=game.FlightSave.read(game.settings_path,false)
	checkpoint.pilots[0].gear_modifiers={"rail_interval":1.05,"repairs":.88*.90,"move_speed":.95*.97}
	game.restore_flight(checkpoint)
	pilot=game.pilots[0]
	check(is_equal_approx(game.repair_strength(pilot,2),2.0*.95), "Restoring an older save derives the current tradeoffs from the existing cargo")
	check(not pilot.gear_modifiers.has("move_speed"), "Restoring clears the obsolete movement penalty")
	check(is_equal_approx(game.rail_interval(pilot),pilot.rate*1.03) and pilot.power/game.rail_interval(pilot)>output_before_lens,
		"Glass lens improves sustained rail damage despite its small cooldown penalty")
	game.leave_exchange()
	game.ore_deposits.clear()
	game.spawn_enemy("sentinel").p=pilot.p+Vector2(80,0)
	pilot.hp=pilot.maxhp
	pilot.fire=0.0
	game.move_pilot(0,.01)
	check(is_equal_approx(game.rounds.back().power,pilot.power), "Crimson cell leaves rail damage unchanged at full hull")
	pilot.hp=pilot.maxhp*.5
	pilot.fire=0.0
	game.move_pilot(0,.01)
	check(is_equal_approx(game.rounds.back().power,pilot.power*1.4), "Crimson cell boosts actual rail damage at half hull")
	pilot.fire=.25
	pilot.boost=.25
	game.move_pilot(0,.065)
	check(is_equal_approx(pilot.fire,.15) and is_equal_approx(game.secondary_interval(pilot,3.0),3.0), "Ghost exhaust accelerates rail fire during dash without slowing secondaries")
	pilot.cool=.25
	game.salvage=[{"p":pilot.p,"used":false,"scrap":true},{"p":pilot.p,"used":false}]
	game.collect(0.0)
	check(is_equal_approx(pilot.cool,.07), "Salvage claw cuts cooldown for crystals only")
	pilot.cool=0.0
	pilot.shield=0.0
	game.dash(0)
	check(is_equal_approx(pilot.shield,.38) and is_equal_approx(pilot.cool,pilot.recovery*.82), "Wake battery shortens dash recharge and preserves protection")
	var wallet: int = pilot.wallet
	game.swarm.clear()
	game.spawn_timer=3
	game.age=game.next_dock-.01
	game.advance(.02)
	check(pilot.wallet==wallet+5, "Recycler drum adds one scrap to the normal four-scrap payout")

func run_checks():
	var game = load("res://FlightGame.tscn").instantiate()
	game.polish_nightmare = false
	game.settings_path="user://regression-%d.cfg"%OS.get_process_id()
	root.add_child(game)
	# Prevent simulated results from writing over the player's saved best.
	game.best = 2147483647
	game.unlocked_danger=0
	game.danger5_clears.clear()
	game.set_physics_process(false)
	game.selected_danger=0
	check_projectiles_and_run_controls(game)
	check_touch_joystick(game)
	check_local_squad(game)
	game.launch(2)
	check(game.GOODS.size()==game.Catalog.SETS.size()*5+14+game.Collection.GOODS.size(), "Each equipment set has five pieces alongside fourteen standalone items")
	var equipment_with_drawbacks := []
	for key in game.GOODS:
		var extras: Array = game.Catalog.extras(key)
		if not extras.is_empty() and not extras[1].is_empty(): equipment_with_drawbacks.append(key)
	check(equipment_with_drawbacks==["Glass lens","Crimson cell"], "Only the two specialized rail items have downsides")
	var new_names={}
	for family in game.Catalog.SETS:
		game.launch(2)
		# This is the positive all-equipment fixture. Mastery stock requires its actual blueprint.
		game.pilots[0].blueprints=game.Catalog.MASTERY_HULLS.values()
		game.pilots[0].wallet=100000
		game.start_exchange()
		var names=family[2].split("|")
		for i in names.size():
			var key=names[i]
			check(not new_names.has(key), "New item names are unique")
			new_names[key]=true
			game.dock[0].stock=[key]
			game.show_shop()
			var price=game.price_for(key)
			var before=game.pilots[0].wallet
			game.buy(key)
			check(game.pilots[0].cargo.get(key,0)==1 and game.pilots[0].wallet==before-price, "Every new item can be purchased")
			check(game.set_count(family[0])==i+1, "Distinct pieces advance set")
			check(game.pilots[0].links.size()==[0,1,2,2,3][i], "Set bonuses unlock at 2, 3 and 5 pieces")
			check(game.pilots[1].cargo.is_empty() and game.pilots[1].power==1, "Purchases remain personal")
		var power=game.pilots[0].power
		var income=game.pilots[0].income
		game.resolve_evolutions()
		check(game.pilots[0].power==power and game.pilots[0].income==income, "Evolution resolution is idempotent")
		var effect=game.GOODS[names[0]][2]
		var pilot_before=game.pilots[0].duplicate(true)
		var income_before=game.pilots[0].income
		game.dock[0].stock=[names[0]]
		game.show_shop()
		game.buy(names[0])
		for stat in effect:
			var expected=effect[stat]
			match stat:
				"income": check(game.pilots[0].income==income_before+expected, "Income item has a real effect")
				"hull": check(game.pilots[0].maxhp==pilot_before.maxhp+expected, "Hull item has a real effect")
				"shield": check(is_equal_approx(game.pilots[0].get("dash_shield",0.0),pilot_before.get("dash_shield",0.0)+expected), "Shield item has a real effect")
				"rate": check(is_equal_approx(game.pilots[0].rate,maxf(.1,pilot_before.rate*expected)), "Fire rate item has a real effect")
				"speed", "recovery": check(is_equal_approx(game.pilots[0][stat],pilot_before[stat]*expected), "Multiplier item has a real effect")
				_: check(is_equal_approx(game.pilots[0][stat],pilot_before.get(stat,0)+expected), "Additive item has a real effect")
		check(game.set_count(family[0])==5 and game.pilots[0].links.size()==3, "Duplicate copies do not advance evolution")
		game.manifest(999)
		check(game.state=="manifest", "Large manifest clamps page safely")
	check_prototype_equipment(game)
	check_gear_tradeoffs(game)
	game.launch(2)
	check(game.pilots[0].cargo.is_empty() and game.pilots[0].links.is_empty() and game.pilots[0].income==0, "New run resets set progression")
	game.pilots[0].wallet = 100
	game.start_exchange()
	game.dock[0].stock = ["Scrap prism"]
	game.show_shop()
	game.buy("Scrap prism")
	check(game.pilots[0].wallet == 92 and game.price_for("Scrap prism") == 12, "First purchase and escalating price")
	game.buy("Scrap prism")
	check(game.pilots[0].wallet == 92, "Sold stock cannot be bought twice")
	game.pilots[0].cargo["Scrap prism"] = 4
	for i in 20:
		game.restock()
		check(not game.dock[0].stock.has("Scrap prism"), "Capped prism excluded from stock")
	game.pilots[0].wallet = 0
	game.pilots[0].cargo["Scrap prism"] = 1
	for i in 4:
		game.salvage.append({"p":game.pilots[0].p,"used":false})
		game.collect(0.016)
	check(game.pilots[0].wallet == 1 and game.pilots[0].fraction == 4 and game.xp == 4, "Fractional prism income accumulates without rounding loss")
	game.launch(2)
	game.music=false
	game.sound=false
	game.xp=game.xp_cost()+10+2
	game.advance(.016)
	check(game.state=="flight" and game.level==1, "Bank XP without interrupting a wave")
	game.age=29.99
	game.advance(.016)
	check(game.state=="upgrade" and game.level==2 and game.pilot_menu_buttons.size()==2, "Both reward columns are visible from the start of the draft")
	for entry in game.dock:
		check(entry.choices.size()==4 and entry.choices.all(func(key): return entry.choices.count(key)==1), "Each pilot gets four distinct level-up choices")
	for draft in 4:
		var index=1-draft%2
		var pilot=game.pilots[index]
		var key=game.dock[index].choices[0]
		var before=pilot.modules.get(key,0)
		var event=InputEventKey.new()
		event.keycode=KEY_SPACE if index==0 else KEY_ENTER
		event.pressed=true
		game._input(event)
		check(pilot.modules[key]==before+1, "Only the selected pilot receives a module")
	check(game.state=="shop" and game.xp==2 and game.level==3, "All earned levels resolve before shopping")
	check(game.pilot_menu_buttons.size()==2, "Both pilots have a visible exchange column")
	var wallet=game.pilots[0].wallet
	game.pilots[1].wallet=100
	game.dock[1].stock = ["Scrap prism"]
	game.show_shop()
	game.pilot_menu_buttons[1][0].pressed.emit()
	check(game.pilots[0].wallet==wallet and game.pilots[0].cargo.is_empty() and game.pilots[1].cargo.size()==1, "P2 can buy first using their own wallet")
	game.leave_exchange()
	check(game.state=="shop" and game.dock[0].ready and not game.dock[1].ready, "The first pilot waits for the second pilot to ready up")
	game.leave_exchange(1)
	check(game.state=="flight" and game.icons.size()==game.GOODS.size()+game.MODULES.size(), "Return to flight with icons for every offer")
	for key in game.GOODS.keys()+game.MODULES.keys():
		check(game.icons.has(key) and game.icons[key].get_width()==32, "Sprite for "+key)
	game.pilot_pads = [11, 22]
	game.state = "flight"
	game.pad_connection_changed(11, false)
	check(game.state == "pause" and game.pilot_pads == [-1, 22], "Disconnect pauses and preserves second pilot assignment")
	game.pad_connection_changed(33, true)
	check(game.pilot_pads == [33, 22], "Replacement pad fills vacant slot")
	game.resume()
	var event = InputEventJoypadButton.new()
	event.device = 22
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	game._input(event)
	check(game.pilots[1].cool > 0 and game.pilots[0].cool == 0, "Pad dash targets assigned pilot")
	game.state = "pause_help"
	event.button_index = JOY_BUTTON_START
	game._input(event)
	check(game.state == "pause", "Start returns from pause help")
	check_crew_navigation(game)
	check_flight_setup_navigation(game)
	check_rail_aim(game)
	check_ore_deposits(game)
	check_split_rail(game)
	check_warden(game)
	for kind in ["bomber","sentinel"]:
		game.spawn_enemy(kind)
		game.threats.clear()
		game.enemy_volley(game.swarm.back())
		check(game.threats.size()>=5, "New enemy has a distinct volley")
	var reach=game.pilots[0].reach
	game.fit_module(game.pilots[0],"Long lens")
	check(game.pilots[0].reach==reach+65, "Range module extends rail reach")
	var recovery=game.pilots[0].recovery
	game.fit_module(game.pilots[0],"Afterburner")
	check(game.pilots[0].recovery<recovery, "Afterburner improves dash recovery")
	game.fit_module(game.pilots[0],"Piercing rail")
	check(game.pilots[0].pierce==1, "Piercing module installs")
	game.swarm.clear()
	game.rounds.clear()
	for i in 2:
		game.spawn_enemy("sentinel")
		game.swarm.back().p=Vector2(200+i*50,200)
	var first=game.swarm[0]
	var second=game.swarm[1]
	var initial_hp=first.hp
	game.rounds.append({"p":Vector2(200,200),"v":Vector2.ZERO,"left":1.0,"power":1,"pierce":1,"hit":[],"color":Color.WHITE})
	game.move_ammo(.016)
	game.move_ammo(.016)
	check(first.hp==initial_hp-1 and game.rounds.size()==1, "Piercing rail cannot repeatedly hit the same enemy")
	game.rounds[0].p=second.p
	game.move_ammo(.016)
	check(second.hp==initial_hp-1 and game.rounds.is_empty(), "Piercing rail hits a second enemy then expires")

	var equipped=game.hardpoints[0]
	for weapon in ["Arc coil","Seeker rack","Pulse emitter","Lance beam","Shard fan","Rift mine"]:
		game.hardpoints[0]=weapon
		game.launch(1)
		var q=game.pilots[0]
		game.fit_module(q,weapon)
		for distance in [30,55,80,420]:
			game.spawn_enemy("sentinel")
			game.swarm.back().p=q.p+Vector2(distance,0)
		q.secondary_clock=0
		game.fire_secondary(q,.016)
		match weapon:
			"Seeker rack":
				check(game.missiles.size()==1,"Seeker launches a projectile")
				for frame in 40: game.move_missiles(.016)
				check(game.missiles.is_empty(),"Seeker detonates")
			"Lance beam":
				check(game.swarm[2].hp==game.swarm[2].maxhp-3 and game.weapon_traces[0].width>2.5,"Rank-two lance pierces the full line")
			"Shard fan":
				check(game.rounds.size()==7,"Rank-two shard fan fires seven projectiles")
				# Move the first target off center so the spread can reach the next target.
				game.swarm[0].p.y+=32
				for frame in 22: game.move_ammo(.016)
				check(game.rounds.is_empty(),"Shards expire at their range limit")
			"Rift mine":
				game.move_rift_mines(.3)
				check(game.rift_mines.size()==1 and game.swarm[0].hp==game.swarm[0].maxhp,"Mine is safe while arming")
				game.move_rift_mines(.2)
				check(game.rift_mines.is_empty() and game.swarm[0].hp==game.swarm[0].maxhp-4,"Armed rank-two mine detonates once")
		check(game.swarm[0].hp<game.swarm[0].maxhp and game.swarm[1].hp<game.swarm[1].maxhp,"Secondary damages a formation: "+weapon)
		check(game.swarm[3].hp==game.swarm[3].maxhp,"Secondary has bounded reach: "+weapon)
		check(q.modules[weapon]==2 and q.secondary_clock>0,"Personal weapon rank and cooldown")
	game.hardpoints[0]=equipped
	game.launch(1)
	for i in 5:
		game.spawn_enemy("drone")
		game.swarm.back().hp=0
	game.resolve_hits()
	check(game.best_chain==5 and game.score==175 and game.pilots[0].wallet==3,"Five-kill chain awards score with no scrap injection")

	game.launch(1)
	ordinary_campaign_seed(game)
	game.music = false
	game.sound = false
	for i in (0 if "--controls-only" in OS.get_cmdline_user_args() else 35000):
		while game.state == "upgrade":
			if game.dock[0].choices.is_empty(): game.next_reward()
			else: game.install_module(game.dock[0].choices[0])
		if game.state == "shop": game.leave_exchange()
		if game.state == "results": break
		game.pilots[0].shield = 10
		game.advance(1.0/60.0)
	check("--controls-only" in OS.get_cmdline_user_args() or game.boss_arrived or game.state == "results", "Full run reaches boss or victory")
	# Exactly nineteen docks precede the twentieth and final round.
	game.selected_danger=0
	game.launch(1)
	ordinary_campaign_seed(game)
	for number in range(1,20):
		game.age=game.next_dock-.001
		game.pilots[0].shield=100
		game.advance(.002)
		check(game.state=="shop" and not game.boss_arrived, "Survival round ends at a dock before round 20")
		game.leave_exchange()
	game.spawn_timer=0
	game.advance(.016)
	check(game.active_round==20 and game.boss_arrived and game.next_dock==600, "Nineteen docks lead directly to round 20")
	check(game.swarm.size()==1 and game.swarm[0].kind=="warden", "The final round skips regular enemy spawns")
	game.age=600
	game.pilots[0].shield=100
	game.advance(.016)
	check(game.state=="flight", "Round 20 continues until bosses are defeated, without a twentieth dock")
	# Fresh profiles and locked launch paths.
	game.unlocked_danger=0
	game.danger5_clears.clear()
	game.hangar()
	game.selected_danger=1
	game.launch(1)
	check(game.state=="hangar", "Locked difficulty cannot launch")
	game.selected_danger=0
	game.difficulty_screen(1)
	check(not game.buttons[0].disabled and game.buttons[1].disabled and game.buttons[6].disabled, "Fresh profile only unlocks Danger 0")
	game.launch(1)
	game.finish(false)
	check(game.unlocked_danger==0, "Loss does not unlock a difficulty")
	for tier in 6:
		game.selected_danger=tier
		game.launch(1)
		game.boss_arrived=true
		game.spawn_enemy("warden")
		game.swarm.back().hp=0
		game.finish(game.resolve_hits())
		check(game.unlocked_danger==mini(5,tier+1), "Victories unlock the next danger")
	check(game.nightmare_progress()==1, "First Danger 5 win records one hull/map pair")
	game.finish(true)
	check(game.nightmare_progress()==1, "Finishing twice cannot duplicate a clear")
	for character in game.CREW:
		for map_name in game.MAPS:
			game.rig=character
			game.selected_map=map_name
			game.selected_danger=5
			game.launch(1)
			game.boss_arrived=true
			game.finish(true)
			if game.nightmare_progress()==10:
				check(game.danger_unlocked(6), "Ten distinct hull/map clears unlock Nightmare")
	var all_clears: int = game.CREW.size()*game.MAPS.size()
	check(game.nightmare_progress()==all_clears and game.danger_unlocked(6), "Every new map contributes a distinct Danger 5 clear")
	game.launch(1)
	game.boss_arrived=true
	game.finish(true)
	check(game.nightmare_progress()==all_clears, "Repeat hull/map victories do not advance Nightmare")
	game.save_settings()
	game.settings.clear()
	check(game.settings.load(game.settings_path)==OK, "Progress can be loaded from disk")
	game.unlocked_danger=0
	game.danger5_clears.clear()
	game.load_progress()
	check(game.unlocked_danger==5 and game.nightmare_progress()==all_clears, "Unlocks and unique victories persist")
	for tier in 7:
		game.selected_danger=tier
		game.launch(2)
		check(game.event_rounds.size()==(3 if tier>=4 else 1 if tier>=2 else 0), "Correct elite/horde round count")
		for number in game.event_rounds:
			check(number>=11 and number<=(12 if tier<4 else 18), "Events fall in the required round range")
		game.spawn_enemy("sentinel")
		var enemy=game.swarm.back()
		var modifier=[1.0,1.0,1.0,1.12,1.26,1.40,1.60][tier]
		check(is_equal_approx(enemy.hp,10.0*modifier), "Exact danger hull percentage")
		check(is_equal_approx(enemy.speed,42.0*(1.10 if tier==6 else 1.0)), "Only Nightmare increases speed")
		var pilot=game.pilots[0]
		pilot.shield=0
		pilot.hp=5.0
		game.damage(pilot)
		check(is_equal_approx(pilot.hp,5.0-modifier), "Exact fractional incoming damage")
		pilot.shield=0
		pilot.hp=.1
		game.damage(pilot)
		check(pilot.hp==0, "Lethal damage clamps hull to zero")
		pilot.hp=5
		pilot.shield=100
		game.spawn_timer=0
		game.advance(.016)
		check(is_equal_approx(game.spawn_timer,1.89/sqrt(2.0)*1.25), "The calmer opening spawn cadence applies across dangers")
		game.age=150
		check((game.regular_enemy(.10)=="stalker")== (tier>=1), "Danger 1 introduces stalkers")
		check((game.regular_enemy(.04)=="disruptor")== (tier>=2), "Danger 2 introduces disruptors")
		game.age=game.BOSS_TIME
		game.next_dock=game.BOSS_TIME+30
		game.advance(.016)
		check(game.active_round==20, "Boss fight is round 20")
		var bosses=game.swarm.filter(func(e): return e.kind=="warden")
		check(bosses.size()==(2 if tier>=5 else 1), "Correct round-20 boss count")
		check(is_equal_approx(bosses[0].maxhp,game.warden_hull()*modifier*(.75 if tier>=5 else 1.0)), "Twin bosses have 25 percent less hull after danger scaling")
		if tier==5:
			game.swarm=bosses.duplicate()
			for boss in bosses:
				boss.hp=boss.maxhp*.25
				boss.phase=2
				boss.reinforce=0
			game.move_swarm(.016)
			check(game.swarm.size()==5, "Twin Wardens share a cap of three reinforcements even when both call at once")
			for boss in bosses: boss.reinforce=0
			game.move_swarm(.016)
			check(game.swarm.size()==5, "Living reinforcements fill the cap on subsequent calls")
		bosses[0].hp=0
		check(game.resolve_hits()==(tier<5), "First boss only wins single-boss runs")
		if tier>=5:
			bosses[1].hp=0
			check(game.resolve_hits(), "Defeating both bosses wins")
	game.launch(1)
	game.event_rounds={11:"elite",12:"horde"}
	game.next_dock=330
	game.age=300
	game.begin_round()
	check(game.swarm.filter(func(e): return e.kind=="elite").size()==1, "Elite event spawns one elite")
	game.begin_round()
	check(game.swarm.size()==1, "Elite cannot spawn twice in one round")
	game.enemy_volley(game.swarm[0])
	check(game.threats.size()==16, "Elite has a real radial attack")
	game.swarm.clear()
	game.threats.clear()
	game.next_dock=360
	game.age=330
	game.spawn_timer=0
	game.advance(.016)
	check(game.round_event=="horde" and is_equal_approx(game.spawn_timer,1.22*1.25*.57), "Horde rounds raise spawn frequency above the calmer baseline")
	game.environment_warnings.clear()
	game.threats.clear()
	game.hazard_clock=0
	game.advance_environment(.01)
	check(game.environment_warnings.size()==1 and game.threats.is_empty(), "Nightmare projectiles are telegraphed")
	game.advance_environment(1.5)
	check(game.environment_warnings.is_empty() and game.threats.size()==5, "Environmental warning fires projectiles")
	game.run_danger=5
	game.threats.clear()
	game.hazard_clock=0
	game.advance_environment(2)
	check(game.threats.is_empty(), "Environmental projectiles only occur in Nightmare")
	game.difficulty_screen(2)
	check(game.buttons.filter(func(b): return b.has_meta("launch_flight")).size()==1
		and game.buttons.filter(func(b): return b.has_meta("stage_step")).size()==2,
		"Flight setup offers one launch action and two stage directions")
	for i in 6:
		check(game.buttons[i].position.y+game.buttons[i].size.y<=game.buttons[i+1].position.y, "Difficulty buttons do not overlap")
	game.buttons.filter(func(b): return b.has_meta("launch_flight"))[0].pressed.emit()
	if game.state=="difficulty" and game.buttons.back().text=="Start new flight":
		game.buttons.back().pressed.emit()
	check(game.state=="flight" and game.squad==2 and game.run_danger==6, "Launch preserves co-op and Nightmare")
	game.selected_danger=0
	check(game.run_danger==6, "Active run difficulty is fixed at launch")
	check_flight_resume(game)
	check_dock_offers(game)
	check_dock_repairs(game)
	DirAccess.remove_absolute(game.settings_path)
	print("Regression checks: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	game.queue_free()
	quit(1 if failures else 0)

func check_dock_offers(game):
	game.launch(2)
	var lead=game.pilots[0]
	var wing=game.pilots[1]
	var modules=lead.modules.duplicate()
	lead.modules["Orbit blades"]=3
	lead.modules["Repair bay"]=3
	game.offer_upgrade()
	check(game.dock[0].choices.size()==4 and game.dock[0].choices.all(func(key): return lead.modules.get(key,0)<3), "Level-up offers fill available slots when a module group is capped")
	for key in game.MODULES:
		lead.modules[key]=3
	lead.modules["Orbit blades"]=2
	game.offer_upgrade()
	check(game.dock[0].choices==["Orbit blades"], "Level-up offers only eligible modules when fewer than four remain")
	lead.modules=modules
	game.start_exchange()
	for offers in game.pilot_menu_buttons:
		var fourth_offer=offers[6]
		var reroll_button=offers[8]
		var patch_button=offers[9]
		var ready_button=offers[10]
		check(fourth_offer.position.y+fourth_offer.size.y<reroll_button.position.y and reroll_button.position.x+reroll_button.size.x<patch_button.position.x and patch_button.position.x+patch_button.size.x<ready_button.position.x, "All three footer buttons fit beneath the final offer")
	# This fixture covers a locked cargo purchase. Pets are also legitimate
	# first offers, but equip into pet_owned instead of cargo.
	var item="Ballast plate"
	var stock: Array=game.dock[0].stock
	stock.erase(item)
	if stock.size()>=game.DOCK_OFFER_LIMIT: stock.pop_back()
	stock.push_front(item)
	game.show_shop()
	var wallet=lead.wallet
	check(game.pilot_menu_buttons[0][0].disabled and not game.pilot_menu_buttons[0][1].disabled, "An unaffordable offer still has an active Lock button")
	game.confirm_pilot_row(0)
	check(lead.locked_items==[item] and wing.locked_items.is_empty() and lead.wallet==wallet, "Locking is free and belongs to the selecting pilot")
	check(game.pilot_menu_buttons[0][1].text=="Release", "A reserved offer displays Release")
	game.confirm_pilot_row(0)
	check(lead.locked_items.is_empty(), "Unlock releases the offer")
	game.confirm_pilot_row(0)
	lead.wallet=5
	game.flight_network.dock_action("reroll","",0)
	check(game.dock[0].stock.count(item)==1 and game.dock[0].stock.size()==4 and lead.wallet==1, "Reroll tops up to four offers and preserves each locked item once")
	for offer in game.dock[0].stock:
		if offer!=item: game.flight_network.dock_action("lock",offer,0)
	lead.wallet=10
	game.flight_network.dock_action("reroll","",0)
	check(lead.wallet==10 and game.dock[0].cost==6, "A fully locked shop keeps its scrap and reroll price")
	for offer in lead.locked_items.duplicate():
		if offer!=item: game.flight_network.dock_action("lock",offer,0)
	lead.wallet=game.price_for(item)-4
	game.flight_network.dock_action("leave","",0)
	game.flight_network.dock_action("leave","",1)
	game.suspend_flight()
	game.buttons[0].pressed.emit()
	# Isolate base wave income from any independent contract bonuses.
	game.contract={}
	game.age=game.next_dock-.01
	game.advance(.016)
	check(game.state=="shop" and game.dock[0].stock.count(item)==1, "The next dock restocks a reserved item after resuming a saved flight")
	lead=game.pilots[0]
	check(lead.locked_items==[item], "Resuming retains the item lock")
	game.flight_network.dock_action("buy",item,0)
	check(lead.cargo.get(item,0)==1 and lead.wallet==0 and lead.locked_items.is_empty(), "The next wave's scrap buys the reserved item and releases its lock")
	game.flight_network.dock_action("lock",game.dock[0].stock[0],0)
	game.launch(1)
	check(game.pilots[0].locked_items.is_empty(), "A new run starts without reserved items")
	game.pilots[0].wallet=100
	game.start_exchange()
	var down=InputEventKey.new()
	down.keycode=KEY_DOWN
	down.pressed=true
	root.push_input(down)
	check(root.gui_get_focus_owner()==game.buttons[2], "Down moves from an offer to the next offer")
	tap_pad(33,JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner()==game.buttons[3], "Right reaches Lock on the same row")
	tap_pad(33,JOY_BUTTON_X)
	check(game.pilots[0].locked_items==[game.dock[0].stock[1]], "The controller shortcut locks the focused offer")
	tap_pad(33,JOY_BUTTON_X)
	check(game.pilots[0].locked_items.is_empty(), "The controller shortcut also unlocks")
	var solo_item=game.dock[0].stock[0]
	var lock_button=game.buttons[1]
	lock_button.grab_focus()
	lock_button.pressed.emit()
	check(game.pilots[0].locked_items==[solo_item] and root.gui_get_focus_owner()==game.buttons[1], "Solo Lock keeps keyboard and controller focus on the same offer")
	check(not game.buttons.any(func(b): return b.text.begins_with("Save and return")), "The Exchange has no Save and Quit action")
	game.show_pause()
	check(not game.buttons.any(func(b): return b.text.begins_with("Save and return")), "The pause menu has no Save and Quit action")
	game.finish(false)

func check_dock_repairs(game):
	game.launch(2)
	game.pilots[1].hp=1
	game.age=14.99
	game.advance(.02)
	var cache=game.salvage.filter(func(g): return g.get("repair",false))
	check(cache.size()==1, "One repair cache spawns halfway through the wave")
	if cache.size()==1:
		for pilot in game.pilots: pilot.p=cache[0].p
		game.pilots[0].hp=game.pilots[0].maxhp
		var xp_before=game.xp
		game.collect(0)
		check(game.pilots[1].hp==2 and not cache[0] in game.salvage and game.xp==xp_before, "A cache repairs an injured wingmate beside a full-health pilot")
	game.pilots[1].hp=1
	game.pilots[1].wallet=6
	game.start_exchange()
	var patch=game.buttons.filter(func(b): return b.get_meta("dock_action",[])==[1,"repair",""])[0]
	patch.pressed.emit()
	check(game.pilots[1].hp==3 and game.pilots[1].wallet==3, "Patching buys two hull for three scrap")
	game.pilots[1].hp=game.pilots[1].maxhp-.5
	game.flight_network.dock_action("repair","",1)
	check(game.pilots[1].hp==game.pilots[1].maxhp and game.pilots[1].wallet==0, "Patching caps hull at the maximum")
	game.pilots[1].hp=0
	game.pilots[1].wallet=3
	game.flight_network.dock_action("repair","",1)
	check(game.pilots[1].hp==0 and game.pilots[1].wallet==3, "Patching leaves downed pilots and their scrap intact")
	game.offer_upgrade()
	var old_choices=game.dock[1].choices.duplicate()
	var lead_choices=game.dock[0].choices.duplicate()
	var key=InputEventKey.new()
	key.keycode=KEY_PERIOD
	key.pressed=true
	root.push_input(key)
	var choices=game.dock[1].choices.duplicate()
	check(game.dock[1].get("module_rerolled",false) and choices.any(func(module): return module not in old_choices), "Pilot 2's shortcut rerolls at least one module")
	check(game.dock[0].choices==lead_choices and game.pilots[1].wallet==3, "The module reroll is free and only affects the selected pilot")
	game.restore_flight(game.FlightSave.read(game.settings_path,false))
	game.flight_network.dock_action("reroll","",1)
	check(game.dock[1].choices==choices and game.dock[1].get("module_rerolled",false), "Resuming preserves the offers and spent reroll")
	game.finish(false)

func check_flight_resume(game):
	game.age=211.75
	game.next_dock=240
	game.score=1234
	game.pilots[1].wallet=79
	game.spawn_enemy("warden")
	var enemy=game.swarm.back()
	var ore=game.ore_deposits[0]
	ore.hp=2
	enemy.hp=42
	enemy.phase=2
	enemy.charge_to=enemy.p+Vector2(100,0)
	game.rounds.append({"p":enemy.p,"v":Vector2.ZERO,"left":1.0,"pierce":1,"hit":[enemy,ore],"power":2,"color":Color.WHITE})
	game.missiles.append({"p":Vector2(30,150),"dir":Vector2.RIGHT,"target":enemy,"life":1.0,"rank":1,"color":game.GOLD})
	game.missiles.append({"p":Vector2(30,150),"dir":Vector2.RIGHT,"target":ore,"life":1.0,"rank":1,"color":game.GOLD})
	game.salvage.append({"p":Vector2(75,150),"used":false,"scrap":true})
	game.rift_mines.append({"p":enemy.p,"life":4.5,"arm":.25,"radius":66,"power":3})
	var random_state=game.rng.state
	game.pause_run()
	game.suspend_flight()
	check(game.state=="hangar" and game.buttons[0].text=="Resume flight", "Saving from pause exposes Resume flight in the hangar")
	var reopened=load("res://FlightGame.tscn").instantiate()
	reopened.polish_nightmare = false
	reopened.settings_path=game.settings_path
	root.add_child(reopened)
	reopened.set_physics_process(false)
	reopened.buttons[0].pressed.emit()
	check(reopened.state=="flight" and reopened.age==211.75 and reopened.next_dock==240 and reopened.score==1234, "A fresh scene resumes the saved round, time and score")
	check(reopened.run_danger==6 and reopened.squad==2 and reopened.pilots[1].wallet==79 and reopened.rng.state==random_state, "The checkpoint preserves difficulty, both pilots and the random stream")
	check(reopened.local_pilot_names.slice(0,2) == ["W", "Łuna"] and reopened.pilot_display_name(1) == "Łuna", "Pilot names survive reopening the game and resuming a flight")
	if reopened.state=="flight" and not reopened.swarm.is_empty():
		check(is_same(reopened.rounds[0].hit[0],reopened.swarm.back()) and is_same(reopened.missiles[0].target,reopened.swarm.back()), "Restored projectiles reference the live enemy")
		check(reopened.swarm.back().phase==2 and reopened.swarm.back().get("charge_to")==enemy.charge_to, "Resuming preserves an Overload charge in progress")
		var restored_ore=reopened.ore_deposits[0]
		check(restored_ore.hp==2 and is_same(reopened.rounds[0].hit[1],restored_ore) and is_same(reopened.missiles[1].target,restored_ore), "Resuming preserves ore damage and projectile targets")
		check(reopened.salvage.size()==1 and reopened.salvage[0].get("scrap",false), "Uncollected scrap survives resuming")
		reopened.move_ammo(.016)
		check(reopened.swarm.back().hp==42, "Resumed piercing shots do not hit the same enemy again")
		check(reopened.rift_mines==game.rift_mines, "The checkpoint preserves the mine and its arming timer")
		reopened.move_rift_mines(.3)
		check(reopened.rift_mines.is_empty() and reopened.swarm.back().hp==39, "A restored mine arms and detonates")
		var old_checkpoint=game.FlightSave.read(game.settings_path,false)
		var old_warden=old_checkpoint.swarm.back()
		old_warden.maxhp/=.75
		old_warden.hp=enemy.hp/.75
		reopened.restore_flight(old_checkpoint)
		var rebalanced_warden=reopened.swarm.back()
		check(rebalanced_warden.maxhp==enemy.maxhp and is_equal_approx(rebalanced_warden.hp,42), "Resuming applies the lower hull at the same health percentage")
		check(rebalanced_warden.phase==2 and rebalanced_warden.charge_to==enemy.charge_to, "Rescaling hull preserves the active phase and charge")
		old_warden.erase("shift")
		old_warden.erase("charge_to")
		old_warden.maxhp=200
		old_warden.hp=80
		old_warden.warn=.5
		old_warden.pattern=3
		reopened.restore_flight(old_checkpoint)
		var upgraded_warden=reopened.swarm.back()
		check(upgraded_warden.maxhp>200 and is_equal_approx(upgraded_warden.hp/upgraded_warden.maxhp,.4), "Old Warden checkpoints upgrade the hull while retaining damage progress")
		check(upgraded_warden.phase==1 and upgraded_warden.warn==0 and upgraded_warden.pattern==0, "Old Warden checkpoints resume in the corresponding new phase")
		old_checkpoint.erase("rift_mines")
		old_checkpoint.erase("ore_deposits")
		old_checkpoint.version=1
		old_checkpoint.rounds[0].hit.pop_back()
		old_checkpoint.missiles.pop_back()
		game.FlightSave.restore(reopened,old_checkpoint)
		check(reopened.rift_mines.is_empty() and reopened.ore_deposits.is_empty(), "Checkpoints from before mines and ore deposits still load")
	reopened.xp=reopened.xp_cost()
	reopened.settle_rewards()
	reopened.install_module(reopened.dock[1].choices[0],1)
	reopened.suspend_flight()
	reopened.buttons[0].pressed.emit()
	check(reopened.state=="upgrade" and not reopened.dock[0].ready and reopened.dock[1].ready, "Resuming mid-upgrade preserves each pilot's claim")
	reopened.install_module(reopened.dock[0].choices[0],0)
	reopened.pilots[0].wallet=100
	reopened.reroll(0)
	reopened.leave_exchange(1)
	var stock=reopened.dock[0].stock.duplicate()
	reopened.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	reopened.hangar()
	reopened.buttons[0].pressed.emit()
	check(reopened.state=="shop" and reopened.dock[0].stock==stock and reopened.dock[0].cost==6 and reopened.dock[1].ready, "Window close saves shop stock, reroll price and readiness")
	reopened.finish(false)
	reopened.hangar()
	check(reopened.buttons[0].text=="Launch solo", "Ending a run removes its resume entry")
	reopened.queue_free()
