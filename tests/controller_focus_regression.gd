extends SceneTree

const Deck = preload("res://FlightDeck.tscn")
var failures := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func run():
	var display := Deck.instantiate()
	var game = display.get_node("GameViewport/FlightGame")
	game.settings_path = "user://controller-focus-test.cfg"
	game.online.profile_path = "user://controller-focus-online-test.cfg"
	root.add_child(display)
	game.set_physics_process(false)
	game.set_process(false)
	game.sound = false
	game.music = false
	await process_frame
	var target := LineEdit.new()
	target.text = "seed"
	game.ui.add_child(target)
	target.grab_focus()
	game.open_controller_keyboard(target, 5)
	var keyboard = game.controller_keyboard
	var viewport := target.get_viewport()
	check(viewport.gui_get_focus_owner() == keyboard.keys[0], "Initial pad focus lands on first key.")
	keyboard.keys[20].grab_focus()
	keyboard.field.grab_focus()
	keyboard.move(Vector2.RIGHT)
	check(viewport.gui_get_focus_owner() == keyboard.keys[21], "Pad movement resumes from the last key after line edit focus.")
	keyboard.actions.back().grab_focus()
	check(keyboard.actions.back().find_next_valid_focus() == keyboard.field, "Forward Tab wraps from Cancel to text field.")
	check(keyboard.field.find_prev_valid_focus() == keyboard.actions.back(), "Reverse Tab wraps inside overlay.")
	keyboard.field.grab_focus()
	keyboard.press(JOY_BUTTON_A)
	check(viewport.gui_get_focus_owner() == keyboard.actions.back(), "Confirm reacquires the previous control without activating it.")
	check(keyboard.field.text == "seed", "Confirm from text field never inserts a stray character.")
	keyboard.keys[12].grab_focus()
	keyboard.press(JOY_BUTTON_A)
	check(keyboard.field.text == "seedq", "Normal pad typing still works.")
	keyboard.press(JOY_BUTTON_B)
	check(target.text == "seed" and viewport.gui_get_focus_owner() == target, "Cancel preserves text and restores prior focus.")
	display.free()
	await process_frame
	print("Controller focus regression: ", "8/8" if failures == 0 else "%d failed" % failures)
	quit(failures)
