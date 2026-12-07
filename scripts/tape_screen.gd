extends TextureRect

const EDGE_CURVE := Vector2(0.032, 0.044)
const CENTER_BULGE := 0.07

@onready var game = $GameViewport/FlightGame
@onready var game_viewport: SubViewport = $GameViewport
@onready var crt: ShaderMaterial = material
var pointer_inside := false

func _ready() -> void:
	crt.set_shader_parameter("edge_curve", EDGE_CURVE)
	crt.set_shader_parameter("center_bulge", CENTER_BULGE)
	texture = game_viewport.get_texture()
	game.tape_display_changed.connect(set_tape_display)
	set_tape_display(game.tape_display_enabled, not game.reduced_motion)
	get_viewport().size_changed.connect(resize_output)
	get_window().mouse_exited.connect(set_pointer_inside.bind(false))
	resize_output()

func resize_output() -> void:
	var logical_size := Vector2(game_viewport.size_2d_override)
	# Large windows upscale the game texture instead of supersampling the entire scene.
	var render_scale := get_viewport().get_final_transform().get_scale().min(Vector2.ONE)
	var output_size := (logical_size * render_scale).round().max(Vector2(2, 2))
	game_viewport.size = Vector2i(output_size)

func set_tape_display(enabled: bool, animate_tracking: bool) -> void:
	crt.set_shader_parameter("animate_tracking", animate_tracking)
	material = crt if enabled else null

func _input(event: InputEvent) -> void:
	var mapped_event := make_input_local(event)
	if mapped_event is InputEventMouse or mapped_event is InputEventScreenTouch or mapped_event is InputEventScreenDrag or mapped_event is InputEventGesture:
		if size.x <= 0.0 or size.y <= 0.0:
			return
		var original: Vector2 = mapped_event.position
		var logical_scale := Vector2(game_viewport.size_2d_override) / size
		var mapped := source_position(original)
		if mapped_event is InputEventMouse:
			set_pointer_inside(Rect2(Vector2.ZERO, size).has_point(original))
			mapped_event.global_position = mapped * logical_scale
		if mapped_event is InputEventMouseMotion or mapped_event is InputEventScreenDrag:
			var previous := source_position(original - mapped_event.relative)
			mapped_event.relative = (mapped - previous) * logical_scale
		mapped_event.position = mapped * logical_scale
	game_viewport.push_input(mapped_event, true)
	if game_viewport.is_input_handled():
		get_viewport().set_input_as_handled()

func set_pointer_inside(inside: bool) -> void:
	if pointer_inside == inside:
		return
	pointer_inside = inside
	if inside:
		game_viewport.notify_mouse_entered()
	else:
		game_viewport.notify_mouse_exited()

func source_position(position_on_glass: Vector2) -> Vector2:
	if material == null:
		return position_on_glass
	# Match the shader's static warp before the viewport handles hover, clicks or touch.
	var centered := position_on_glass / size * 2.0 - Vector2.ONE
	var cross_axis := Vector2(centered.y, centered.x)
	var glass := centered * (Vector2.ONE + EDGE_CURVE * cross_axis * cross_axis)
	var interior := (Vector2.ONE - glass * glass).max(Vector2.ZERO)
	var image_scale := 1.0 - CENTER_BULGE * interior.x * interior.y
	return (glass * image_scale * 0.5 + Vector2(0.5, 0.5)) * size
