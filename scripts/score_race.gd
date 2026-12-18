extends Node2D

signal return_requested
signal cue_requested(name: String, volume: float, pitch: float)

const TIME_LIMIT := 60.0
const ARENA := Vector2(534.0, 390.0)
const ORIGINS := [Vector2(26,121), Vector2(592,121)]
const TINT := [Color("#6af7e4"), Color("#ffa889")]
const WHITE := Color("#eaf5ff")
const NOTE := Color("#a3b6d1")
const DARK := Color("#080e23")
const PANEL := Color("#111d35")
const DASH_BOX := [Rect2(450,535,110,49), Rect2(1016,535,110,49)]
const PAUSE_BOX := Rect2(1044,21,82,37)
const BACK_BOX := Rect2(361,392,200,48)
const GO_BOX := Rect2(590,392,200,48)
const KEYS := [[KEY_A,KEY_D,KEY_W,KEY_S],[KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]]
const POINTS := [10,15,20,25]
const SHADES := [Color("#ff7579"),Color("#e6a669"),Color("#c395ff"),Color("#ff568b")]
const MOTION_MAX := 230.0
const SHOT_MAX := 22
const ENEMY_SPEED := [52.0,39.0,32.0,83.0]
const RACE_SEED := 871609

var preferred_pad := -1
var pads := PackedInt32Array([-1,-1])
var pilots: Array[Dictionary] = []
var mode: String = "countdown"
var remaining := TIME_LIMIT
var countdown := 3.0
var winner := -1
var elapsed := 0.0
var dash_requested := [false,false]
var touches: Dictionary = {}
var menu_focus := 1
var generations := 0

func _ready() -> void:
	var connected := Input.get_connected_joypads()
	if connected.has(preferred_pad):
		connected.erase(preferred_pad)
		connected.insert(0,preferred_pad)
	for i in mini(2,connected.size()): pads[i]=connected[i]
	Input.joy_connection_changed.connect(_pad_changed)
	reset_match()

func reset_match() -> void:
	pilots.clear()
	generations+=1
	for slot in 2:
		var rng := RandomNumberGenerator.new()
		rng.seed=RACE_SEED
		pilots.append({"p":Vector2(ARENA.x*.5,ARENA.y*.73),"hull":4,"score":0,"tier":0,
			"spawn":.3,"inv":1.0,"respawn":0.0,"cool":0.0,"gun":0.0,"dash":0.0,"tail":Vector2.UP,
			"face":Vector2.UP,"enemies":[],"shots":[],"bursts":[], "rng":rng})
	touches.clear()
	dash_requested=[false,false]
	remaining=TIME_LIMIT
	elapsed=0
	countdown=3
	mode="countdown"
	winner=-1
	menu_focus=1
	queue_redraw()

static func tier_for(deficit: int) -> int:
	if deficit<=0: return 0
	if deficit>=120: return 4
	if deficit>=80: return 3
	if deficit>=40: return 2
	return 1

func _pad_changed(id: int, connected: bool) -> void:
	if connected:
		var empty := pads.find(-1)
		if empty>=0 and not pads.has(id): pads[empty]=id
	else:
		var slot := pads.find(id)
		if slot>=0:
			pads[slot]=-1
			if mode in ["live","countdown"]: toggle_pause()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and mode in ["live","countdown"]:
		toggle_pause()

func toggle_pause() -> void:
	if mode in ["live","countdown"]:
		mode="paused"
		menu_focus=1
		touches.clear()
		dash_requested=[false,false]
	elif mode=="paused":
		mode="countdown" if countdown>0.0 else "live"
	queue_redraw()

func menu_action(selected: int) -> void:
	if selected==0:
		return_requested.emit()
	elif mode=="results":
		reset_match()
	elif mode=="paused":
		toggle_pause()

func direction_for(slot: int) -> Vector2:
	var k: Array = KEYS[slot]
	var move := Vector2(float(Input.is_physical_key_pressed(k[1]))-float(Input.is_physical_key_pressed(k[0])),
		float(Input.is_physical_key_pressed(k[3]))-float(Input.is_physical_key_pressed(k[2])))
	if pads[slot]>=0:
		var pad := pads[slot]
		move+=Vector2(Input.get_joy_axis(pad,JOY_AXIS_LEFT_X),Input.get_joy_axis(pad,JOY_AXIS_LEFT_Y))
		move+=Vector2(float(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_RIGHT))-float(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_LEFT)),
			float(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_DOWN))-float(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_UP)))
	if touches.has(slot):
		var t: Dictionary=touches[slot]
		move+=(t.now-t.origin).limit_length(55.0)/55.0
	return move.limit_length(1.0) if move.length()>.18 else Vector2.ZERO

func aim_for(slot: int) -> Vector2:
	if pads[slot]<0: return Vector2.ZERO
	var aim := Vector2(Input.get_joy_axis(pads[slot],JOY_AXIS_RIGHT_X),Input.get_joy_axis(pads[slot],JOY_AXIS_RIGHT_Y))
	return aim.normalized() if aim.length()>.24 else Vector2.ZERO

func _physics_process(dt: float) -> void:
	integrate(dt,[direction_for(0),direction_for(1)],[aim_for(0),aim_for(1)],dash_requested)
	dash_requested=[false,false]
	queue_redraw()

func integrate(dt: float, directions: Array, aims: Array, boosts: Array) -> void:
	if mode=="countdown":
		countdown=maxf(0,countdown-dt)
		if countdown==0:
			mode="live"
			cue_requested.emit("bell",-10.0,1.4)
		return
	if mode!="live": return
	var step:=minf(remaining,dt)
	elapsed+=step
	remaining=maxf(0.0,remaining-step)
	# Snapshot scores before advancing either arena, so simultaneous ticks are fair.
	var left: int = pilots[0].score
	var right: int = pilots[1].score
	surge(0,tier_for(right-left))
	surge(1,tier_for(left-right))
	for i in 2: advance_pilot(i,step,directions[i],aims[i],boosts[i])
	if remaining<=0:
		mode="results"
		winner=-1 if pilots[0].score==pilots[1].score else (0 if pilots[0].score>pilots[1].score else 1)
		touches.clear()
		menu_focus=1
		cue_requested.emit("bell",-10.0,.82)

func surge(slot: int, level: int) -> void:
	var p := pilots[slot]
	if level>p.tier: p.spawn=minf(p.spawn, .94-.14*level)
	p.tier=level

func place_enemy(slot: int) -> void:
	var p := pilots[slot]
	var rng: RandomNumberGenerator=p.rng
	var edge:=rng.randi_range(0,3)
	var q:=Vector2(rng.randf_range(17,ARENA.x-17),rng.randf_range(17,ARENA.y-17))
	match edge:
		0: q.x=13
		1: q.x=ARENA.x-13
		2: q.y=13
		3: q.y=ARENA.y-13
	var kind:=rng.randi_range(0,3)
	p.enemies.append({"p":q,"kind":kind,"hp":[2,3,4,2][kind]})

func automatic_aim(p: Dictionary) -> Vector2:
	var distance:=INF
	var from:Vector2=p.p
	var target:Vector2=p.face
	for enemy in p.enemies:
		var ray: Vector2 = enemy.p-from
		if ray.length_squared()<distance:
			distance=ray.length_squared()
			target=ray.normalized()
	return target

func advance_pilot(slot: int, dt: float, move: Vector2, aim: Vector2, boost: bool) -> void:
	var p := pilots[slot]
	p.cool=maxf(0,p.cool-dt)
	p.inv=maxf(0,p.inv-dt)
	p.gun=maxf(0,p.gun-dt)
	p.dash=maxf(0,p.dash-dt)
	for effect in p.bursts: effect.life-=dt
	p.bursts=p.bursts.filter(func(e):return e.life>0)
	if p.respawn>0:
		p.respawn=maxf(0,p.respawn-dt)
		if p.respawn==0:
			p.hull=4
			p.p=Vector2(ARENA.x*.5,ARENA.y*.73)
			p.cool=0
			p.inv=1.25
			p.spawn=.35
		return
	if boost and p.cool<=0:
		p.cool=1.18
		p.dash=.17
		p.tail=move.normalized() if move!=Vector2.ZERO else p.face
		cue_requested.emit("warning",-22.0,1.6)
	if p.dash>0:
		p.p+=p.tail*(530.0*dt)
	elif move!=Vector2.ZERO:
		p.p+=move*(MOTION_MAX*dt)
	p.p=p.p.clamp(Vector2(12,12),ARENA-Vector2(12,12))
	p.spawn=maxf(0,p.spawn-dt)
	if p.spawn==0 and p.enemies.size()<5+2*p.tier:
		place_enemy(slot)
		p.spawn=.98-.145*p.tier
	if aim==Vector2.ZERO: aim=automatic_aim(p)
	if aim!=Vector2.ZERO: p.face=aim
	if p.gun==0 and p.shots.size()<SHOT_MAX and (aim!=Vector2.ZERO and not p.enemies.is_empty()):
		p.gun=.19
		p.shots.append({"p":p.p+12.0*p.face,"v":p.face*510.0,"life":1.10})
	for enemy in p.enemies:
		var toward: Vector2 = (p.p-enemy.p).normalized()
		enemy.p+=toward*ENEMY_SPEED[enemy.kind]*dt
		if enemy.p.distance_squared_to(p.p)<320:
			if p.dash>0.0:
				enemy.hp=0
				bank(p,enemy)
			elif p.inv==0:
				p.hull-=1
				p.inv=.75
				cue_requested.emit("hurt",-15.0,1.0)
				if p.hull<=0:
					p.respawn=2.0
					p.enemies.clear()
					p.shots.clear()
					return
	for beam in p.shots:
		beam.life-=dt
		beam.p+=beam.v*dt
		if not Rect2(Vector2.ZERO,ARENA).has_point(beam.p): beam.life=0
		if beam.life<=0: continue
		for enemy in p.enemies:
			if enemy.hp>0 and enemy.p.distance_squared_to(beam.p)<160.0:
				beam.life=0
				enemy.hp-=1
				if enemy.hp==0: bank(p,enemy)
				break
	p.shots=p.shots.filter(func(b):return b.life>0)
	p.enemies=p.enemies.filter(func(e):return e.hp>0)

func bank(p: Dictionary, e: Dictionary) -> void:
	p.score+=POINTS[e.kind]
	p.bursts.append({"p":e.p,"life":.28,"kind":e.kind})
	cue_requested.emit("coin",-19.0,1.28)

func click_at(at: Vector2) -> bool:
	if mode in ["paused","results"]:
		if BACK_BOX.has_point(at): menu_action(0);return true
		if GO_BOX.has_point(at): menu_action(1);return true
	elif PAUSE_BOX.has_point(at):
		toggle_pause()
		return true
	if mode=="live":
		for i in 2:
			if DASH_BOX[i].has_point(at):
				dash_requested[i]=true
				return true
	return false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if mode in ["paused","results"]:
			if key in [KEY_LEFT,KEY_RIGHT,KEY_TAB]: menu_focus^=1;queue_redraw()
			elif key in [KEY_ENTER,KEY_SPACE]: menu_action(menu_focus)
			elif key==KEY_ESCAPE: menu_action(1 if mode=="paused" else 0)
			else: return
		elif key in [KEY_ESCAPE,KEY_P]: toggle_pause()
		elif key in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]: dash_requested[int(key!=KEY_SPACE)]=true
		else: return
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		var slot:=pads.find(event.device)
		if slot<0: return
		if mode in ["paused","results"]:
			match event.button_index:
				JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT: menu_focus^=1;queue_redraw()
				JOY_BUTTON_A,JOY_BUTTON_START: menu_action(menu_focus)
				JOY_BUTTON_B: menu_action(1 if mode=="paused" else 0)
				_: return
		elif event.button_index==JOY_BUTTON_START: toggle_pause()
		elif event.button_index in [JOY_BUTTON_A,JOY_BUTTON_RIGHT_SHOULDER]:dash_requested[slot]=true
		else: return
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if event.pressed:
			if not click_at(event.position) and mode=="live":
				for i in 2:
					if not touches.has(i) and Rect2(ORIGINS[i],ARENA).has_point(event.position):
						touches[i]={"index":event.index,"origin":event.position,"now":event.position}
		else:
			for i in touches.keys():
				if touches[i].index==event.index: touches.erase(i)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		for i in touches:
			if touches[i].index==event.index: touches[i].now=event.position
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and event.device!=InputEvent.DEVICE_ID_EMULATION:
		if click_at(event.position):get_viewport().set_input_as_handled()

func text(msg: String, at: Vector2, color: Color=WHITE, size: int=18) -> void:
	draw_string(ThemeDB.fallback_font,at,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func center_text(msg: String, at: Vector2, color: Color=WHITE, size: int=18) -> void:
	var w:=ThemeDB.fallback_font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	text(msg,at-Vector2(w*.5,0),color,size)

func framed_box(rect: Rect2, label_text: String, chosen: bool=false) -> void:
	draw_rect(rect, Color("#273b51") if chosen else PANEL)
	draw_rect(rect,TINT[0] if chosen else Color("#405771"),false,2.0)
	center_text(label_text,rect.get_center()+Vector2(0,6),WHITE,17)

func draw_ship(slot: int, q: Vector2, face: Vector2, boost: bool) -> void:
	var side := face.orthogonal()
	var pts:=PackedVector2Array([q+face*16,q-face*8+side*11,q-face*5,q-face*8-side*11])
	draw_colored_polygon(pts,TINT[slot])
	draw_polyline(PackedVector2Array([pts[0],pts[1],pts[2],pts[3],pts[0]]),WHITE,1.1,true)
	draw_circle(q,3.2,DARK)
	if boost: draw_line(q-face*9,q-face*30,TINT[slot],3.0,true)

func draw_arena(slot: int) -> void:
	var q: Vector2=ORIGINS[slot]
	var p := pilots[slot]
	var tint: Color=TINT[slot]
	draw_rect(Rect2(q,ARENA),PANEL)
	for i in 11:
		var x:=q.x+i*ARENA.x/10.0
		draw_line(Vector2(x,q.y),Vector2(x,q.y+ARENA.y),Color(tint,.09),1)
	for j in 8:
		var y:=q.y+j*ARENA.y/7.0
		draw_line(Vector2(q.x,y),Vector2(q.x+ARENA.x,y),Color(tint,.09),1)
	for k in 39:
		var at:=q+Vector2(4+posmod(137*k+41,526),4+posmod(67*k+127,382))
		draw_circle(at,0.8+k%2*.4,Color(tint,.18+k%3*.11))
	draw_rect(Rect2(q,ARENA),Color(tint,.56),false,2)
	text("PILOT %d"%[slot+1],q-Vector2(0,17),tint,20)
	text("%04d"%p.score,q+Vector2(124,-14),WHITE,31)
	for h in 4:
		draw_circle(q+Vector2(304+20*h,-23),5.0,tint if h<p.hull else Color("#384560"))
	text("SURGE  %d"%p.tier,q+Vector2(407,-17),tint if p.tier else NOTE,17)
	for beam in p.shots:
		draw_line(q+beam.p-beam.v.normalized()*10,q+beam.p,tint,2.8,true)
	for enemy in p.enemies:
		var et := q+Vector2(enemy.p)
		var col: Color=SHADES[enemy.kind]
		draw_colored_polygon(PackedVector2Array([et+Vector2(0,-11),et+Vector2(10,-3),et+Vector2(7,8),et+Vector2(-7,8),et+Vector2(-10,-3)]),col)
		draw_circle(et,3,DARK)
	for burst in p.bursts:
		draw_arc(q+burst.p,8.0+(1.0-burst.life/.28)*21,0,TAU,20,Color(SHADES[burst.kind],burst.life/.28),2,true)
	if p.respawn>0:
		center_text("RESPAWNING",q+ARENA*.5,tint,26)
	elif p.inv==0 or int(p.inv*20)%2==1:
		draw_ship(slot,q+p.p,p.face,p.dash>0)
	if touches.has(slot):
		var t: Dictionary=touches[slot]
		draw_circle(t.origin,25,Color(tint,.2),false,2,true)
		draw_circle(t.origin+(t.now-t.origin).limit_length(30),7,Color(tint,.64))
	text("WASD + SPACE" if slot==0 else "ARROWS + ENTER",q+Vector2(0,48),NOTE,15)
	text("Pad: sticks + Cross / A",q+Vector2(0,69),NOTE,15)
	framed_box(DASH_BOX[slot],"DASH" if p.cool==0 else "%.1f"%p.cool)

func _draw() -> void:
	if pilots.size()!=2:return
	draw_rect(Rect2(0,0,1152,648),DARK)
	text("NIGHTWAKE   /   LOCAL VERSUS",Vector2(27,46),WHITE,23)
	center_text("%02d"%ceili(remaining),Vector2(576,65),WHITE,43)
	framed_box(PAUSE_BOX,"PAUSE")
	text("TWO PILOTS  •  HIGHEST SCORE WINS",Vector2(29,70),NOTE,12)
	draw_arena(0);draw_arena(1)
	center_text("Touch: drag inside your arena to move. Auto-aim fires at the nearest target.",Vector2(576,618),NOTE,16)
	if mode=="countdown":
		draw_rect(Rect2(506,247,140,113),Color("#080e23ee"))
		draw_rect(Rect2(506,247,140,113),Color("#49627d"),false,2)
		center_text("READY",Vector2(576,280),NOTE,17)
		center_text(str(ceili(countdown)),Vector2(576,333),WHITE,45)
	elif mode in ["paused","results"]:
		draw_rect(Rect2(0,0,1152,648),Color(0,0,0,.64))
		draw_rect(Rect2(305,201,542,275),PANEL)
		draw_rect(Rect2(305,201,542,275),Color("#637da0"),false,2)
		var msg: String = "RACE PAUSED" if mode=="paused" else ("DRAW" if winner<0 else "PILOT %d WINS"%[winner+1])
		center_text(msg,Vector2(576,268),WHITE if winner<0 else TINT[winner],34)
		center_text("%04d  /  %04d"%[pilots[0].score,pilots[1].score],Vector2(576,325),NOTE,26)
		framed_box(BACK_BOX,"RETURN TO HANGAR",menu_focus==0)
		framed_box(GO_BOX,"RESUME" if mode=="paused" else "REMATCH",menu_focus==1)
