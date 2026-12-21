extends Panel

const COLUMNS := 12
const ROWS := [
	["1234567890-=", "!@#$%^&*()_+"],
	["qwertyuiop[]", "QWERTYUIOP{}"],
	["asdfghjkl;'\\", "ASDFGHJKL:\"|"],
	["zxcvbnm,./` ", "ZXCVBNM<>?~ "],
]

var game
var target: LineEdit
var owner_device: int
var field: LineEdit
var keys: Array[Button] = []
var actions: Array[Button] = []
var shifted := false
var previous_focus: Control
var last_key_focus: Button

func _init(flight, input: LineEdit, device: int):
	game = flight
	target = input
	owner_device = device
	previous_focus = game.get_viewport().gui_get_focus_owner()

func _ready():
	size = game.SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", game.box(Color("#0b111bee"), game.MUTED))

	var heading := Label.new()
	heading.text = target.get_meta("field_label", target.placeholder_text)
	heading.position = Vector2(156, 86)
	heading.add_theme_font_size_override("font_size", 30)
	add_child(heading)

	field = LineEdit.new()
	field.text = target.text
	field.max_length = target.max_length
	field.position = Vector2(156, 141)
	field.size = Vector2(840, 45)
	field.add_theme_font_size_override("font_size", 20)
	field.add_theme_stylebox_override("normal", game.box(game.INK, game.ICE))
	field.text_submitted.connect(func(_value): finish(true))
	add_child(field)
	field.caret_column = field.text.length()

	for row in ROWS.size():
		for column in COLUMNS:
			var key := Vector2i(column, row)
			keys.append(add_key("", Vector2(156 + 70 * column, 207 + 54 * row), 64, type_key.bind(key)))
	for action in [
		["Shift", toggle_shift], ["Space", write.bind(" ")], ["Backspace", backspace],
		["Paste", paste], ["Done", finish.bind(true)], ["Cancel", finish.bind(false)]
	]:
		var key := add_key(action[0], Vector2(156 + 140 * actions.size(), 433), 134, action[1])
		key.add_theme_font_size_override("font_size", 15)
		actions.append(key)
	update_keys()

	var hint := Label.new()
	if game.nes_pads.has(owner_device):
		hint.text = game.localized("A Enter key  ·  Select + A Shift  ·  Select + B Backspace  ·  Start Done  ·  B Cancel")
	else:
		hint.text = game.localized("A Select  ·  X Shift  ·  Y Backspace  ·  LB / RB Move caret  ·  Start Done  ·  B Cancel")
	hint.position = Vector2(156, 494)
	hint.add_theme_font_size_override("font_size", 16)
	add_child(hint)
	# Keep normal keyboard Tab navigation inside the editor.
	var focus_ring: Array[Control] = [field]
	focus_ring.append_array(keys)
	focus_ring.append_array(actions)
	for i in focus_ring.size():
		focus_ring[i].focus_next = focus_ring[(i + 1) % focus_ring.size()].get_path()
		focus_ring[i].focus_previous = focus_ring[posmod(i - 1, focus_ring.size())].get_path()
	keys[0].grab_focus()

func add_key(label: String, point: Vector2, width: float, callback: Callable) -> Button:
	var key: Button = game.make_menu_button(label, point, width, false)
	key.alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.pressed.connect(callback)
	key.focus_entered.connect(func(): last_key_focus = key)
	add_child(key)
	return key

func update_keys():
	for i in keys.size():
		var character: String = ROWS[int(i / COLUMNS)][int(shifted)][i % COLUMNS]
		keys[i].text = "␣" if character == " " else character
	actions[0].text = game.localized("Shift") + (" ✓" if shifted else "")

func type_key(key: Vector2i):
	write(ROWS[key.y][int(shifted)][key.x])

func toggle_shift():
	shifted = not shifted
	update_keys()

func write(value: String):
	field.insert_text_at_caret(value)

func paste():
	write(DisplayServer.clipboard_get().replace("\r", "").replace("\n", ""))

func backspace():
	if field.has_selection():
		field.delete_text(field.get_selection_from_column(), field.get_selection_to_column())
	elif field.caret_column > 0:
		field.delete_text(field.caret_column - 1, field.caret_column)

func move_caret(step: int):
	field.deselect()
	field.caret_column = clampi(field.caret_column + step, 0, field.text.length())

func finish(accepted: bool):
	game.close_controller_keyboard(accepted)

func move(direction: Vector2):
	var focus := get_viewport().gui_get_focus_owner() as Button
	if focus not in keys and focus not in actions:
		restore_key_focus()
		focus = get_viewport().gui_get_focus_owner() as Button
	var index := keys.find(focus)
	var action := actions.find(focus)
	if index >= 0:
		var row := int(index / COLUMNS) + int(direction.y)
		var column := index % COLUMNS
		if row < 0 or row == ROWS.size():
			actions[int(column / 2)].grab_focus()
		else:
			keys[row * COLUMNS + posmod(column + int(direction.x), COLUMNS)].grab_focus()
	elif action >= 0:
		if direction.y != 0:
			var row := ROWS.size() - 1 if direction.y < 0 else 0
			keys[row * COLUMNS + 2 * action].grab_focus()
		else:
			actions[posmod(action + int(direction.x), actions.size())].grab_focus()

func restore_key_focus():
	if is_instance_valid(last_key_focus): last_key_focus.grab_focus()
	else: keys[0].grab_focus()

func press(control: int):
	match control:
		JOY_BUTTON_A, JOY_BUTTON_LEFT_STICK:
			var focus := get_viewport().gui_get_focus_owner() as Button
			if focus in keys or focus in actions: focus.pressed.emit()
			else: restore_key_focus()
		JOY_BUTTON_B: finish(false)
		JOY_BUTTON_START: finish(true)
		JOY_BUTTON_X: toggle_shift()
		JOY_BUTTON_Y: backspace()
		JOY_BUTTON_LEFT_SHOULDER: move_caret(-1)
		JOY_BUTTON_RIGHT_SHOULDER: move_caret(1)
