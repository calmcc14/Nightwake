extends Control
## Raw mapped axis viewer. Never writes preferences or changes controller mappings.

const AXES := [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y,
	JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
const DISPLAY_THRESHOLD := .18
const ICE := Color("#89e9ff")
const MUTED := Color("#496678")
const INK := Color("#081824")
const GOLD := Color("#ffd27d")

var device := -1
var samples := PackedFloat32Array([0,0,0,0,0,0])
var peaks := PackedFloat32Array([0,0])

func sample(event: InputEventJoypadMotion):
	var axis := AXES.find(event.axis)
	if axis < 0 or not is_finite(event.axis_value): return
	if event.device != device:
		if absf(event.axis_value) < DISPLAY_THRESHOLD: return
		select_pad(event.device)
	samples[axis]=clampf(event.axis_value,-1.0 if axis<4 else 0.0,1.0)
	record_peaks()
	queue_redraw()

func select_pad(id: int, initial := PackedFloat32Array()):
	device=id
	samples.fill(0)
	if initial.size()==AXES.size():
		for axis in AXES.size():
			var value := initial[axis]
			samples[axis]=clampf(value,-1.0 if axis<4 else 0.0,1.0) if is_finite(value) else 0.0
	reset_peaks()

func stick_magnitude(stick: int) -> float:
	return minf(1.0,Vector2(samples[2*stick],samples[2*stick+1]).length())

func record_peaks():
	for stick in 2: peaks[stick]=maxf(peaks[stick],stick_magnitude(stick))

func reset_peaks():
	peaks.fill(0)
	record_peaks()
	queue_redraw()

func stick_readout(stick: int) -> String:
	if device < 0: return tr("Waiting for input")
	var distance:=stick_magnitude(stick)
	var activity:=tr("Neutral") if distance<DISPLAY_THRESHOLD else tr("Moving")
	return tr("%s %d%% / Peak %d%%")%[activity,roundi(distance*100),roundi(peaks[stick]*100)]

func disconnect_pad(id: int):
	if device != id: return
	select_pad(-1)

func _draw():
	draw_stick(Vector2(195,113),Vector2(samples[0],samples[1]))
	draw_stick(Vector2(535,113),Vector2(samples[2],samples[3]))
	for stick in 2:
		draw_string(ThemeDB.fallback_font,Vector2(43+340*stick,240),stick_readout(stick),HORIZONTAL_ALIGNMENT_CENTER,304,16,ICE)
	for i in 2:
		var base := Vector2(743,65+101*i)
		draw_rect(Rect2(base,Vector2(184,20)),INK)
		draw_rect(Rect2(base,Vector2(184*samples[4+i],20)),ICE)
		draw_rect(Rect2(base,Vector2(184,20)),MUTED,false,2)

func draw_stick(center: Vector2, axes: Vector2):
	const RADIUS := 106.0
	draw_circle(center,RADIUS,INK)
	draw_arc(center,RADIUS,0,TAU,64,MUTED,2,true)
	draw_arc(center,RADIUS*DISPLAY_THRESHOLD,0,TAU,32,MUTED,1,true)
	draw_line(center-Vector2(RADIUS,0),center+Vector2(RADIUS,0),MUTED,1,true)
	draw_line(center-Vector2(0,RADIUS),center+Vector2(0,RADIUS),MUTED,1,true)
	draw_circle(center+axes.limit_length(1.0)*RADIUS,8,GOLD)
