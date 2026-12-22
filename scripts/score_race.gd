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
const LENGTHS := [30.0,60.0,120.0]
const LENGTH_LABELS := ["Sprint  /  30s","Standard  /  60s","Marathon  /  120s"]
const ARENA_LABELS := ["Open Sky","Crosswind","Relay Ring"]
const ARENA_HINTS := ["Classic intercepts. Both pilots get the same enemy sequence.",
	"A lateral current changes direction every four seconds. Dash to cut through it.",
	"Stay inside the moving relay ring to recharge your rail twice as fast."]
const RULE_ROWS := [Rect2(330,223,492,48),Rect2(330,280,492,48)]
const OPPONENT_BOX := Rect2(330,166,492,48)
const OPPONENTS := ["Second player","Cadet CPU","Ace CPU"]
const RIVAL_HINTS := ["Two pilots, two arenas. Highest score wins.",
	"Cadet: circles its targets and dashes away from close threats.",
	"Ace: hunts valuable targets, intercepts with dashes and uses the relay."]
# Indexes 0/1/2/3 are the original public time/arena/back/start actions.
const SERIES_BOX := Rect2(330,337,240,48)
const PRESSURE_BOX := Rect2(582,337,240,48)
const SETUP_ORDER := [4,0,1,5,6,2,3]
const CHANGE_BOX := Rect2(446,449,260,44)
const SETUP_BACK := Rect2(330,467,220,52)
const SETUP_GO := Rect2(572,467,250,52)
const RING_RADIUS := 66.0

var preferred_pad := -1
var reduced_motion := false
var opponent := 0
var rival_move := Vector2.ZERO
var rival_aim := Vector2.UP
var rival_rethink := 0.0
var rival_boost := false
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
var pause_notice := ""
var generations := 0
var length_index := 1
var arena_index := 0
var setup_focus := 3
var aim_touches: Dictionary = {}
var stick_latches: Dictionary = {}
var wins := [0,0]
var ties := 0
var rounds_played := 0
var first_to_two := false
var catch_up_pressure := true
var series_rules := Vector4i(-1,-1,-1,-1)

func _ready() -> void:
	var connected := Input.get_connected_joypads()
	if connected.has(preferred_pad):
		connected.erase(preferred_pad)
		connected.insert(0,preferred_pad)
	for i in mini(2,connected.size()): pads[i]=connected[i]
	Input.joy_connection_changed.connect(_pad_changed)
	reset_match()
	mode="setup"

func reset_match() -> void:
	pilots.clear()
	var rule_flags := int(first_to_two) | (int(catch_up_pressure) << 1)
	var rules := Vector4i(length_index,arena_index,opponent,rule_flags)
	rival_move=Vector2.ZERO
	rival_aim=Vector2.UP
	rival_rethink=0.0
	rival_boost=false
	if series_rules!=rules or series_champion()>=0:
		wins=[0,0]
		ties=0
		rounds_played=0
		series_rules=rules
	generations+=1
	for slot in 2:
		var rng := RandomNumberGenerator.new()
		rng.seed=RACE_SEED
		pilots.append({"p":Vector2(ARENA.x*.5,ARENA.y*.73),"hull":4,"score":0,"tier":0,
			"spawn":.3,"inv":1.0,"respawn":0.0,"cool":0.0,"gun":0.0,"dash":0.0,"tail":Vector2.UP,
			"face":Vector2.UP,"enemies":[],"shots":[],"bursts":[], "rng":rng,"intercepts":0,"dashes":0})
	clear_fingers()
	dash_requested=[false,false]
	remaining=LENGTHS[length_index]
	elapsed=0
	countdown=3
	mode="countdown"
	winner=-1
	pause_notice=""
	menu_focus=1
	queue_redraw()

func series_champion() -> int:
	if not first_to_two: return -1
	for slot in 2:
		if wins[slot]>=2: return slot
	return -1

static func score_gap_label(own: int, other: int) -> String:
	var gap := own - other
	if gap==0: return "TIED"
	return "LEAD +%d"%gap if gap>0 else "BEHIND %d"%gap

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
			stick_latches.erase(Vector2i(id,JOY_AXIS_LEFT_X))
			stick_latches.erase(Vector2i(id,JOY_AXIS_LEFT_Y))
			if (slot==0 or opponent==0) and mode in ["live","countdown"]:
				toggle_pause("P%d controller disconnected. Reconnect or use other controls."%(slot+1))

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		clear_fingers()
		dash_requested=[false,false]
		rival_boost=false
		if mode in ["live","countdown"]: toggle_pause()

func toggle_pause(reason := "") -> void:
	if mode in ["live","countdown"]:
		mode="paused"
		pause_notice=reason
		menu_focus=1
		clear_fingers()
		dash_requested=[false,false]
	elif mode=="paused":
		mode="countdown" if countdown>0.0 else "live"
		pause_notice=""
	queue_redraw()

func clear_fingers() -> void:
	touches.clear()
	aim_touches.clear()
	stick_latches.clear()

func open_setup() -> void:
	setup_focus=3
	mode="setup"
	clear_fingers()
	dash_requested=[false,false]
	queue_redraw()

func adjust_rule(row: int, direction: int) -> void:
	if row==0: length_index=posmod(length_index+direction,LENGTHS.size())
	elif row==1: arena_index=posmod(arena_index+direction,ARENA_LABELS.size())
	elif row==4: opponent=posmod(opponent+direction,OPPONENTS.size())
	elif row==5 and direction!=0: first_to_two=not first_to_two
	elif row==6 and direction!=0: catch_up_pressure=not catch_up_pressure
	queue_redraw()

func setup_action(which: int) -> void:
	match which:
		0,1,4,5,6: adjust_rule(which,1)
		2: return_requested.emit()
		3: reset_match()

func navigate(x: int,y: int) -> void:
	if mode=="setup":
		if y!=0: setup_focus=SETUP_ORDER[posmod(SETUP_ORDER.find(setup_focus)+y,SETUP_ORDER.size())]
		elif setup_focus in [0,1,4,5,6]: adjust_rule(setup_focus,x)
		else: setup_focus=5-setup_focus
	elif mode in ["paused","results"]:
		menu_focus=posmod(menu_focus+(x if x!=0 else y),3 if mode=="results" else 2)
	queue_redraw()

func menu_action(selected: int) -> void:
	if selected==0:
		return_requested.emit()
	elif mode=="results":
		if selected==2: open_setup()
		else: reset_match()
	elif mode=="paused":
		toggle_pause()

func direction_for(slot: int) -> Vector2:
	var k: Array = KEYS[slot]
	var move := Vector2(float(Input.is_physical_key_pressed(k[1]))-float(Input.is_physical_key_pressed(k[0])),
		float(Input.is_physical_key_pressed(k[3]))-float(Input.is_physical_key_pressed(k[2])))
	if pads[slot]>=0 and Input.get_connected_joypads().has(pads[slot]):
		var pad := pads[slot]
		move+=Vector2(Input.get_joy_axis(pad,JOY_AXIS_LEFT_X),Input.get_joy_axis(pad,JOY_AXIS_LEFT_Y))
		move+=Vector2(float(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_RIGHT))-float(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_LEFT)),
			float(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_DOWN))-float(Input.is_joy_button_pressed(pad,JOY_BUTTON_DPAD_UP)))
	if touches.has(slot):
		var t: Dictionary=touches[slot]
		move+=(t.now-t.origin).limit_length(55.0)/55.0
	return move.limit_length(1.0) if move.length()>.18 else Vector2.ZERO

func aim_for(slot: int) -> Vector2:
	if aim_touches.has(slot):
		var point: Vector2 = aim_touches[slot].now-ORIGINS[slot]-pilots[slot].p
		if point.length_squared()>64: return point.normalized()
	if pads[slot]<0 or not Input.get_connected_joypads().has(pads[slot]): return Vector2.ZERO
	var aim := Vector2(Input.get_joy_axis(pads[slot],JOY_AXIS_RIGHT_X),Input.get_joy_axis(pads[slot],JOY_AXIS_RIGHT_Y))
	return aim.normalized() if aim.length()>.24 else Vector2.ZERO

# CPU pilots only produce the same three inputs available to a human. No direct
# scoring, hit effects, health changes, extra spawns or simulation RNG are used.
func rival_input(step: float) -> void:
	var p: Dictionary=pilots[1]
	rival_boost=false
	if p.respawn>0:
		rival_move=Vector2.ZERO
		rival_rethink=0.0
		return
	rival_rethink-=step
	if rival_rethink>0: return
	var ace:=opponent==2
	rival_rethink=.125 if ace else .37
	var pos: Vector2=p.p
	var home:=ring_center() if ace and arena_index==2 else ARENA*.5
	var target: Dictionary={}
	var best:=INF
	for enemy in p.enemies:
		if enemy.hp<=0: continue
		var distance: float=pos.distance_to(enemy.p)
		var cost:=distance
		if ace: cost+=float(enemy.hp)*5.0-float(POINTS[enemy.kind])*.60
		if cost<best:
			best=cost
			target=enemy
	var home_delta:=home-pos
	rival_move=home_delta.limit_length(75.0)/75.0
	if target.is_empty():
		rival_aim=p.face
		return
	var bearing:=pos.direction_to(target.p)
	var gap:=pos.distance_to(target.p)
	rival_aim=bearing if bearing!=Vector2.ZERO else p.face
	var side:=bearing.orthogonal()*(1.0 if sin(elapsed*.68)>=0 else -1.0)
	var leash: Vector2=home_delta/145.0
	if ace:
		if gap>=20.0 and gap<97.0 and p.cool<=0.0:
			rival_move=bearing
			rival_boost=true
			return
		if gap>=97.0 and gap<198.0 and p.cool<=.22 and (arena_index!=2 or home_delta.length()<RING_RADIUS):
			# Close the final approach with ordinary steering, not an extended dash.
			rival_move=bearing
		elif arena_index==2 and home_delta.length()>RING_RADIUS*.7 and gap>71.0:
			rival_move=home_delta.normalized()
		else:
			rival_move=(side*.52+bearing*clampf((gap-87.0)/64.0,-1.0,1.0)+leash*.51).limit_length(1.0)
	else:
		rival_move=(side*.55+leash*.50-bearing*(.85 if gap<100.0 else 0.0)).limit_length(.8)
		if gap<35.0 and p.cool<=0:
			var away:=(-bearing+leash*.6).normalized()
			rival_move=away if away!=Vector2.ZERO else Vector2.UP
			rival_boost=true

func _physics_process(dt: float) -> void:
	integrate(dt,[direction_for(0),direction_for(1) if opponent==0 else Vector2.ZERO],[aim_for(0),aim_for(1) if opponent==0 else Vector2.ZERO],dash_requested)
	dash_requested=[false,false]
	queue_redraw()

func integrate(dt: float, directions: Array, aims: Array, boosts: Array) -> void:
	if mode=="countdown":
		countdown=maxf(0,countdown-dt)
		if countdown==0:
			mode="live"
			cue_requested.emit("bell",-10.0,1.4)
		return
	if mode!="live" or dt<=0.0: return
	var step:=minf(remaining,dt)
	elapsed+=step
	remaining=maxf(0.0,remaining-step)
	# Snapshot scores before advancing either arena, so simultaneous ticks are fair.
	var left: int = pilots[0].score
	var right: int = pilots[1].score
	surge(0,tier_for(right-left) if catch_up_pressure else 0)
	surge(1,tier_for(left-right) if catch_up_pressure else 0)
	advance_pilot(0,step,directions[0],aims[0],boosts[0])
	if opponent>0:
		rival_input(step)
		advance_pilot(1,step,rival_move,rival_aim,rival_boost)
	else:
		advance_pilot(1,step,directions[1],aims[1],boosts[1])
	if remaining<=0:
		mode="results"
		winner=-1 if pilots[0].score==pilots[1].score else (0 if pilots[0].score>pilots[1].score else 1)
		clear_fingers()
		rounds_played+=1
		if winner>=0: wins[winner]+=1
		else: ties+=1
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

func ring_center() -> Vector2:
	return ARENA*.5+Vector2(cos(elapsed*.73)*118,sin(elapsed*.95)*66)

func wind_velocity() -> float:
	# Smooth reversal, identical on both fields and independent of frame rate.
	return sin(elapsed*PI/4.0)*52.0

func advance_pilot(slot: int, dt: float, move: Vector2, aim: Vector2, boost: bool) -> void:
	var p := pilots[slot]
	p.cool=maxf(0,p.cool-dt)
	p.inv=maxf(0,p.inv-dt)
	var in_ring := arena_index==2 and ring_center().distance_squared_to(p.p)<=RING_RADIUS*RING_RADIUS
	p.gun=maxf(0,p.gun-dt*(2.0 if in_ring else 1.0))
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
		p.dashes+=1
		p.cool=1.18
		p.dash=.17
		p.tail=move.normalized() if move!=Vector2.ZERO else p.face
		cue_requested.emit("warning",-22.0,1.6)
	if p.dash>0:
		p.p+=p.tail*(530.0*dt)
	else:
		p.p+=move*(MOTION_MAX*dt)
		if arena_index==1: p.p.x+=wind_velocity()*dt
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
	p.intercepts+=1
	p.bursts.append({"p":e.p,"life":.28,"kind":e.kind})
	cue_requested.emit("coin",-19.0,1.28)

func click_at(at: Vector2) -> bool:
	if mode=="setup":
		if OPPONENT_BOX.has_point(at):
			setup_focus=4
			adjust_rule(4,-1 if at.x<OPPONENT_BOX.get_center().x else 1)
			return true
		if PRESSURE_BOX.has_point(at):
			setup_focus=6
			adjust_rule(6,1)
			return true
		if SERIES_BOX.has_point(at):
			setup_focus=5
			adjust_rule(5,1)
			return true
		for i in 2:
			if RULE_ROWS[i].has_point(at):
				setup_focus=i
				adjust_rule(i,-1 if at.x<RULE_ROWS[i].get_center().x else 1)
				return true
		if SETUP_GO.has_point(at): setup_action(3);return true
		if SETUP_BACK.has_point(at): setup_action(2);return true
	elif mode in ["paused","results"]:
		if mode=="results" and CHANGE_BOX.has_point(at): menu_action(2);return true
		if BACK_BOX.has_point(at): menu_action(0);return true
		if GO_BOX.has_point(at): menu_action(1);return true
	elif PAUSE_BOX.has_point(at):
		toggle_pause()
		return true
	if mode=="live":
		for i in 2:
			if (i==0 or opponent==0) and DASH_BOX[i].has_point(at):
				dash_requested[i]=true
				return true
	return false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if mode=="setup":
			match key:
				KEY_UP,KEY_W: navigate(0,-1)
				KEY_DOWN,KEY_S,KEY_TAB: navigate(0,-1 if event.shift_pressed else 1)
				KEY_LEFT,KEY_A: navigate(-1,0)
				KEY_RIGHT,KEY_D: navigate(1,0)
				KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: setup_action(setup_focus)
				KEY_ESCAPE: return_requested.emit()
				_: return
		elif mode in ["paused","results"]:
			if key in [KEY_RIGHT,KEY_DOWN,KEY_TAB]: navigate(1,0)
			elif key in [KEY_LEFT,KEY_UP]: navigate(-1,0)
			elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: menu_action(menu_focus)
			elif key==KEY_ESCAPE: menu_action(1 if mode=="paused" else 0)
			else: return
		elif key in [KEY_ESCAPE,KEY_P]: toggle_pause()
		elif key in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
			if key==KEY_SPACE or opponent==0: dash_requested[int(key!=KEY_SPACE)]=true
		else: return
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		var slot:=pads.find(event.device)
		if slot<0 or (opponent!=0 and slot==1 and mode!="setup"): return
		if mode=="setup":
			match event.button_index:
				JOY_BUTTON_DPAD_UP: navigate(0,-1)
				JOY_BUTTON_DPAD_DOWN: navigate(0,1)
				JOY_BUTTON_DPAD_LEFT: navigate(-1,0)
				JOY_BUTTON_DPAD_RIGHT: navigate(1,0)
				JOY_BUTTON_A: setup_action(setup_focus)
				JOY_BUTTON_START: setup_action(3)
				JOY_BUTTON_B: return_requested.emit()
				_: return
		elif mode in ["paused","results"]:
			match event.button_index:
				JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP: navigate(-1,0)
				JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN: navigate(1,0)
				JOY_BUTTON_A,JOY_BUTTON_START: menu_action(menu_focus)
				JOY_BUTTON_B: menu_action(1 if mode=="paused" else 0)
				_: return
		elif event.button_index==JOY_BUTTON_START: toggle_pause()
		elif event.button_index in [JOY_BUTTON_A,JOY_BUTTON_RIGHT_SHOULDER]:dash_requested[slot]=true
		else: return
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion and mode in ["setup","paused","results"]:
		if not pads.has(event.device) or (opponent!=0 and pads.find(event.device)==1 and mode!="setup") or event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]: return
		var key := Vector2i(event.device,event.axis)
		if absf(event.axis_value)<.35:
			stick_latches.erase(key)
		elif absf(event.axis_value)>.65 and not stick_latches.has(key):
			stick_latches[key]=true
			var way := 1 if event.axis_value>0 else -1
			if event.axis==JOY_AXIS_LEFT_X: navigate(way,0)
			else: navigate(0,way)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			if not click_at(event.position) and mode=="live":
				for i in 2:
					if (i==0 or opponent==0) and Rect2(ORIGINS[i],ARENA).has_point(event.position):
						var finger := {"index":event.index,"origin":event.position,"now":event.position}
						if not touches.has(i): touches[i]=finger
						elif not aim_touches.has(i) and touches[i].index!=event.index: aim_touches[i]=finger
						break
		else:
			for bindings in [touches,aim_touches]:
				for i in bindings.keys():
					if bindings[i].index==event.index: bindings.erase(i)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		for bindings in [touches,aim_touches]:
			for i in bindings:
				if bindings[i].index==event.index: bindings[i].now=event.position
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

func ship_visible(inv: float) -> bool:
	return reduced_motion or inv<=0 or int(inv*20)%2==1

func pilot_label(slot: int) -> String:
	return OPPONENTS[opponent].to_upper() if slot==1 and opponent!=0 else "PILOT %d"%[slot+1]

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
	if arena_index==1:
		var drift := wind_velocity()
		var direction := 1.0 if drift>=0 else -1.0
		for j in 4:
			for i in 6:
				var pos := q+Vector2(43+i*86,48+j*96)
				var nose := pos+Vector2(direction*(5+absf(drift)*.18),0)
				draw_line(pos,nose,Color(tint,.36),1.5)
				draw_line(nose,nose+Vector2(-direction*4,-3),Color(tint,.36),1.5)
	elif arena_index==2:
		var ring := q+ring_center()
		draw_circle(ring,RING_RADIUS,Color(tint,.09))
		draw_arc(ring,RING_RADIUS,0,TAU,48,Color(tint,.58),2,true)
		center_text("2x RAIL",ring+Vector2(0,5),Color(tint,.77),13)
	for k in 39:
		var at:=q+Vector2(4+posmod(137*k+41,526),4+posmod(67*k+127,382))
		draw_circle(at,0.8+k%2*.4,Color(tint,.18+k%3*.11))
	draw_rect(Rect2(q,ARENA),Color(tint,.56),false,2)
	text(pilot_label(slot),q-Vector2(0,17),tint,20)
	text("%04d"%p.score,q+Vector2(124,-14),WHITE,31)
	for h in 4:
		draw_circle(q+Vector2(304+20*h,-23),5.0,tint if h<p.hull else Color("#384560"))
	text("ENEMY SURGE %d/4"%p.tier if catch_up_pressure else "EQUAL PRESSURE",q+Vector2(387,-17),tint if p.tier else NOTE,14)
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
	elif ship_visible(p.inv):
		draw_ship(slot,q+p.p,p.face,p.dash>0)
		if reduced_motion and p.inv>0: draw_arc(q+p.p,18,0,TAU,24,Color(tint,.82),1.5,true)
	if touches.has(slot):
		var t: Dictionary=touches[slot]
		draw_circle(t.origin,25,Color(tint,.2),false,2,true)
		draw_circle(t.origin+(t.now-t.origin).limit_length(30),7,Color(tint,.64))
	if aim_touches.has(slot):
		var target: Vector2=aim_touches[slot].now
		target=target.clamp(q+Vector2.ONE*10,q+ARENA-Vector2.ONE*10)
		draw_arc(target,8,0,TAU,16,tint,2,true)
		draw_line(target-Vector2(12,0),target+Vector2(12,0),tint,1.0)
	text(score_gap_label(p.score,pilots[1-slot].score),q+Vector2(245,452),WHITE,16)
	var ai_seat:=slot==1 and opponent>0
	text("CPU CONTROLS SHIP" if ai_seat else "WASD + SPACE" if slot==0 else "ARROWS + ENTER",q+Vector2(0,431),NOTE,15)
	text("%d intercepts   /   %d dashes"%[p.intercepts,p.dashes],q+Vector2(0,452),NOTE,14)
	if ai_seat: center_text("CPU DASH: "+"READY" if p.cool<=0 else "CPU DASH: %.1f"%p.cool,DASH_BOX[slot].get_center()+Vector2(0,5),NOTE,14)
	else: framed_box(DASH_BOX[slot],"DASH" if p.cool==0 else "%.1f"%p.cool)

func draw_setup() -> void:
	draw_rect(Rect2(0,0,1152,648),DARK)
	draw_rect(Rect2(260,65,632,532),PANEL)
	draw_rect(Rect2(260,65,632,532),Color("#54738f"),false,2.0)
	center_text("LOCAL VERSUS",Vector2(576,112),TINT[0],35)
	center_text("Two separate arenas. Highest score wins.",Vector2(576,143),WHITE,17)
	framed_box(OPPONENT_BOX,"<     RIVAL    /    %s     >"%OPPONENTS[opponent],setup_focus==4)
	framed_box(RULE_ROWS[0],"<     TIME    /    %s     >"%LENGTH_LABELS[length_index],setup_focus==0)
	framed_box(RULE_ROWS[1],"<     ARENA    /    %s     >"%ARENA_LABELS[arena_index],setup_focus==1)
	framed_box(SERIES_BOX,"< SERIES / %s >"%("First to 2" if first_to_two else "Open rematch"),setup_focus==5)
	framed_box(PRESSURE_BOX,"< PRESSURE / %s >"%("Catch-up" if catch_up_pressure else "Equal"),setup_focus==6)
	center_text(RIVAL_HINTS[opponent],Vector2(576,408),TINT[1] if opponent>0 else NOTE,14)
	center_text(ARENA_HINTS[arena_index],Vector2(576,433),NOTE,14)
	framed_box(SETUP_BACK,"HANGAR",setup_focus==2)
	framed_box(SETUP_GO,"START RACE",setup_focus==3)
	center_text("Arrows / D-pad: choose     A / Enter: confirm     Start: race",Vector2(576,560),NOTE,15)

func _draw() -> void:
	if pilots.size()!=2:return
	if mode=="setup": draw_setup(); return
	draw_rect(Rect2(0,0,1152,648),DARK)
	text("NIGHTWAKE   /   LOCAL VERSUS",Vector2(27,46),WHITE,23)
	center_text("%02d"%ceili(remaining),Vector2(576,65),WHITE,43)
	framed_box(PAUSE_BOX,"PAUSE")
	text("%s  /  HIGHEST SCORE WINS"%str(ARENA_LABELS[arena_index]).to_upper(),Vector2(29,70),NOTE,12)
	draw_arena(0);draw_arena(1)
	center_text("Fly in the left arena. Drag to move; hold a second finger to aim. The rival controls the right ship." if opponent>0 else "Drag to fly. Hold a second finger to aim. Tap DASH. Controllers: left stick moves, right aims, A dashes.",Vector2(576,618),NOTE,16)
	if mode=="countdown":
		draw_rect(Rect2(506,247,140,113),Color("#080e23ee"))
		draw_rect(Rect2(506,247,140,113),Color("#49627d"),false,2)
		center_text("READY",Vector2(576,280),NOTE,17)
		center_text(str(ceili(countdown)),Vector2(576,333),WHITE,45)
	elif mode in ["paused","results"]:
		draw_rect(Rect2(0,0,1152,648),Color(0,0,0,.64))
		draw_rect(Rect2(305,185,542,325),PANEL)
		draw_rect(Rect2(305,185,542,325),Color("#637da0"),false,2)
		var champion := series_champion() if mode=="results" else -1
		var msg: String = "RACE PAUSED" if mode=="paused" else ("DRAW" if winner<0 else pilot_label(winner)+" WINS")
		if champion>=0: msg=pilot_label(champion)+" WINS THE SERIES"
		center_text(msg,Vector2(576,258),WHITE if winner<0 else TINT[winner],34)
		center_text("%s  /  %ds  /  %s"%[ARENA_LABELS[arena_index],int(LENGTHS[length_index]),OPPONENTS[opponent]],Vector2(576,287),NOTE,15)
		center_text("%04d  /  %04d"%[pilots[0].score,pilots[1].score],Vector2(576,325),NOTE,26)
		if mode=="results":
			center_text("SERIES   P1 %d  /  %s %d  /  %d draws"%[wins[0],pilot_label(1),wins[1],ties],Vector2(576,359),NOTE,17)
			framed_box(CHANGE_BOX,"CHANGE RULES",menu_focus==2)
		if mode=="paused" and not pause_notice.is_empty():
			center_text(pause_notice,Vector2(576,359),WHITE,15)
		framed_box(BACK_BOX,"RETURN TO HANGAR",menu_focus==0)
		framed_box(GO_BOX,"RESUME" if mode=="paused" else ("NEW SERIES" if champion>=0 else "REMATCH"),menu_focus==1)
