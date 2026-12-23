extends Control
## A large scrub surface: drag by touch or mouse. Keyboard/gamepad users have
## dedicated frame-step and jump controls independent of pointer emulation.
signal scrubbed(fraction:float)
signal transport(command:String)
var pad_allowed:Callable
var fraction:=0.0
var tint:=Color("#81e6f4")
var finger:=-1
var mouse_down:=false
var hull_markers:Array=[]
func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	focus_mode=Control.FOCUS_NONE
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
func set_fraction(v:float):
	var n:=clampf(v,0.0,1.0)
	if not is_equal_approx(fraction,n):fraction=n;queue_redraw()
func set_hull_markers(markers:Array):
	hull_markers=markers.duplicate(true)
	queue_redraw()
func scrub(point:Vector2):
	scrubbed.emit(clampf((point.x-12.0)/maxf(1.0,size.x-24.0),0.0,1.0))
func _input(e):
	var cmd: String=""
	if e is InputEventKey and e.pressed and not e.echo and not (e.ctrl_pressed or e.alt_pressed or e.meta_pressed):
		cmd={KEY_COMMA:"prev_frame",KEY_PERIOD:"next_frame",KEY_J:"back_second",KEY_K:"play",KEY_L:"next_second",KEY_HOME:"restart",KEY_END:"end",KEY_S:"speed"}.get(e.keycode,"")
	elif e is InputEventJoypadButton and e.pressed:
		if pad_allowed.is_valid() and not pad_allowed.call(e.device): return
		cmd={JOY_BUTTON_LEFT_SHOULDER:"prev_frame",JOY_BUTTON_RIGHT_SHOULDER:"next_frame",JOY_BUTTON_LEFT_STICK:"restart",JOY_BUTTON_RIGHT_STICK:"end"}.get(e.button_index,"")
	if not cmd.is_empty():
		if cmd=="end":
			scrubbed.emit(1.0)
		else:
			transport.emit(cmd)
		get_viewport().set_input_as_handled()

func _gui_input(e):
	if e is InputEventScreenTouch:
		if e.pressed and not e.canceled and finger<0:
			finger=e.index;scrub(e.position)
		elif e.index==finger:
			if not e.canceled:scrub(e.position)
			finger=-1
		accept_event()
	elif e is InputEventScreenDrag and e.index==finger:
		scrub(e.position);accept_event()
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		mouse_down=e.pressed
		if not e.canceled:scrub(e.position)
		accept_event()
	elif e is InputEventMouseMotion and mouse_down:
		scrub(e.position);accept_event()
func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#121e2e"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("#546679"),false,1.5)
	var y:=size.y*.5
	var start:=Vector2(12,y);var end:=Vector2(size.x-12,y)
	draw_line(start,end,Color("#617286"),3)
	var elapsed:=start.lerp(end,fraction)
	draw_line(start,elapsed,tint,3)
	for i in range(9):
		var x:=lerpf(start.x,end.x,i/8.0)
		draw_line(Vector2(x,y+5),Vector2(x,y+10),Color("#94a5b1"),1)
	# Distinct locations and triangle directions keep changes readable without color.
	for marker in hull_markers:
		var x:=lerpf(start.x,end.x,float(marker.fraction))
		if marker.lost:
			draw_colored_polygon(PackedVector2Array([Vector2(x-4,y-17),Vector2(x+4,y-17),Vector2(x,y-8)]),Color("#ffad88"))
		if marker.gained:
			draw_colored_polygon(PackedVector2Array([Vector2(x-4,y+19),Vector2(x+4,y+19),Vector2(x,y+11)]),Color("#8ef3cf"))
	draw_circle(elapsed,7,tint)
	draw_circle(elapsed,3,Color("#101923"))
