extends RefCounted
## An opt-in detour. All mutable encounter state lives on the serialized host enemy.
const ROUND := 6
const NAMES := ["First contact","Wind-up Hen","Three Claw Salute","Popcorn Eggs","Greenhouse","Binary Sunrise","Feather Waltz","Crooked Crosswalk","Brood Alarm","Shell Choir","Flock Formation","Double Eclipse","Last Crow","Final Crow"]
const HOLD := ["pilots","ore_deposits","rounds","missiles","rift_mines","return_blades","threats","salvage","dust","pilot_pings","weapon_traces","environment_warnings","active_lamps","contract","stage_sites"]
const AWARD := 12
const MAX_HAZARDS := 48

static func qualifies(seed_value: int) -> bool:
	var dice := RandomNumberGenerator.new()
	dice.seed=seed_value ^ 0x434c5543
	return dice.randi_range(0,99)==0

static func find(g) -> Dictionary:
	for e in g.swarm:
		if e.kind=="chicken": return e
	return {}

static func offer(g, number: int) -> bool:
	if number!=ROUND or g.run_mode!="Standard" or g.online.mode==g.online.GUEST or not qualifies(g.run_seed): return false
	if not g.swarm.is_empty() or "chicken" in g.encountered: return false
	g.encountered.append("chicken")
	var original := {"rng":g.rng.state,"age":g.age}
	for key in HOLD: original[key]=g.get(key).duplicate(true)
	g.FlightSave.capture_held_targets(g,original)
	var e: Dictionary=g.spawn_enemy("chicken")
	g.update_flight_camera()
	var center: Vector2=(g.combat_screen().get_center()-g.world_offset)/g.camera_zoom
	e.p=center
	e.anchor=center
	e.clock=0.0
	e.phase=0
	e.phase_left=0.0
	e.phase_name=NAMES[0]
	e.accepted=false
	e.hazards=[]
	e.cargo_hold=original
	e.maxhp=clampf(g.warden_hull()*.70,300.0,1700.0)*g.DANGERS[g.run_danger][3]
	e.hp=e.maxhp
	g.announce("UNIDENTIFIED CHICKEN   /   Ping to investigate")
	g.radio("Dispatch: Optional signal. Ping or open Pause to investigate; ignore it to keep flying.")
	return true

static func accept(g, e: Dictionary):
	if e.is_empty() or e.phase!=0 or e.accepted or g.online.mode==g.online.GUEST: return
	e.accepted=true
	e.clock=0.0
	e.phase_left=3.0
	var center: Vector2=Vector2(e.anchor).clamp(g.BATTLEFIELD.position+Vector2(390,320),g.BATTLEFIELD.end-Vector2(390,320))
	e.anchor=center
	e.p=center
	for field in HOLD:
		if field not in ["pilots","contract"]: g.get(field).clear()
	g.contract={}
	g.barrier_age=-1.0
	for i in g.pilots.size():
		var q: Dictionary=g.pilots[i]
		q.p=center+Vector2((i-(g.squad-1)*.5)*43,155)
		q.hp=q.maxhp
		q.boost=0.0
		q.shield=3.3
		q.erase("sling")
		q.towing=false
	g.announce("FIRST CONTACT   /   Something is about to hatch")

static func leave(g, e: Dictionary, won: bool):
	if e.is_empty() or not e.has("cargo_hold"): return
	var hold: Dictionary=e.cargo_hold
	e.erase("cargo_hold")
	g.swarm.erase(e)
	for key in HOLD: g.set(key,hold[key])
	g.FlightSave.restore_held_targets(g,hold)
	g.age=hold.age
	g.barrier_age=-1.0
	g.rng.state=hold.rng
	g.shake=0
	if won:
		for q in g.pilots: q.wallet+=AWARD
		g.score+=750
		g.announce("LAST CROW   /   +12 scrap each   +750 score")
		g.radio("Dispatch: Crew recovered. Returning to your original flight.")
	elif e.accepted: g.announce("SIGNAL RELEASED   /   Crew and campaign restored")
	else: g.announce("SIGNAL PASSED   /   Campaign resumed")
	g.update_flight_camera()
	g.save_flight()

static func phase(g,e:Dictionary,n:int):
	e.phase=n
	e.phase_name=NAMES[n]
	e.phase_left=.70 if n<13 else 1.65
	e.phase_age=0.0
	e.attack=.38
	e.pattern=0
	e.hazards.clear()
	if n==13:
		g.cue("chicken_finale",-13)
		g.announce("THE LAST CHICKEN   /   FINAL CROW")
	else:
		g.announce("%02d / 12   %s"%[n,NAMES[n].to_upper()])
		if n==1:
			var q: Dictionary=g.pilots[0]
			g.weapon_traces.append({"path":PackedVector2Array([q.p,e.p]),"life":.38,"color":g.ICE,"width":5.0})
			e.hp-=minf(1.0,e.maxhp/36.0)
			g.cue("chicken_scream",-16)

static func hit(g,e: Dictionary,power:float,flash:float):
	if e.phase<1 or e.phase>12 or e.phase_left>0 or power<=0: return
	var floor_hp: float=e.maxhp*(12-e.phase)/12.0
	e.hp=maxf(.001,maxf(floor_hp,e.hp-power))
	e.flash=flash
	if e.hp<=maxf(.001,floor_hp)+.00001 and e.phase_age>=1.65:
		# Keep the actor alive through its final cry; this is not a Warden kill.
		e.hp=maxf(.001,e.hp)
		phase(g,e,e.phase+1)

static func add(e:Dictionary, kind:String, p:Vector2, angle:float, radius:float, life:float, warn:=0.0, speed:=0.0, length:=0.0, width:=0.0) -> Dictionary:
	var h := {"kind":kind,"p":p,"dir":angle,"r":radius,"t":0.0,"warn":warn,"life":life,"length":length,"width":width,"v":Vector2.from_angle(angle)*speed}
	if e.hazards.size()<MAX_HAZARDS: e.hazards.append(h)
	return h

static func egg(e:Dictionary,a:float,speed:float):
	add(e,"egg",e.p+Vector2.from_angle(a)*(e.r+6),a,8.0,4.2,0,speed)

static func fuse(g,e:Dictionary,a:float):
	var h:=add(e,"fuse",e.p+Vector2.from_angle(a)*(e.r+6),a,11,5,0,g.rng.randf_range(80,140))
	h.clock=g.rng.randf_range(.65,1.65)
	h.blast=58.0
	h.armed=false

static func mine(g,e:Dictionary,center:Vector2):
	var a:float=g.rng.randf_range(0,TAU)
	var p:Vector2=center+Vector2.from_angle(a)*g.rng.randf_range(46,130)
	var h:=add(e,"mine",p,0,12.0,7.0,.65)
	h.blast=68.0
	h.armed=false

static func scratch(e:Dictionary,spot:Vector2,a:float):
	var ray:=Vector2.from_angle(a)
	add(e,"scratch",spot-ray*145.0,a,0,1.23,1.0,0,290.0,10.0)

static func pattern(g,e:Dictionary):
	var player=g.nearest(e.p,g.pilots)
	if player==null: return
	var aim:float=e.p.angle_to_point(player.p)
	var n:int=e.phase
	var step:int=e.pattern
	e.pattern+=1
	# Paired rotating beams persist throughout combat from phase five onward.
	if n>=5 and not e.hazards.any(func(h):return h.kind=="beam"):
		var angle:float=aim+PI*.5
		for i in (4 if n==11 else 2):
			var h:=add(e,"beam",e.p,angle+TAU*i/(4 if n==11 else 2),0,9999,.95,0,520.0,5.5)
			h.turn=.21+.021*(n-5)
	match n:
		1: egg(e,aim,115)
		2: scratch(e,player.p,PI*.25*(step%4))
		3:
			fuse(g,e,aim-.27)
			fuse(g,e,aim+.27)
		4: mine(g,e,player.p)
		5: pass
		6:
			for i in 7: egg(e,step*.37+i*TAU/7,130)
		7:
			scratch(e,player.p,step*.51)
			scratch(e,player.p,step*.51+PI*.5)
		8:
			mine(g,e,player.p)
			fuse(g,e,aim)
		9:
			var h:=add(e,"ring",e.p,0,25,3.0,.72,0,0,6.5)
			h.growth=122.0
			h.dir=aim+.55
			h.gap=.52
		10:
			for i in 5: egg(e,aim+(i-2)*.235,160+16*absi(i-2))
			if step%2==0: scratch(e,player.p,aim+PI*.5)
		11:
			if step%2==0: fuse(g,e,aim)
			else: mine(g,e,player.p)
		12:
			match step%3:
				0:
					for i in 9: egg(e,step*.4+i*TAU/9,155)
				1:
					scratch(e,player.p,aim+PI*.25)
					fuse(g,e,aim)
				2:
					mine(g,e,player.p)
					var h:=add(e,"ring",e.p,0,30,3.0,.65,0,0,6.0)
					h.growth=124.0
					h.dir=aim
					h.gap=.59
	e.attack=[0.0,1.55,1.6,.91,1.42,1.3,1.32,1.48,1.33,2.25,1.35,1.35,1.08][n]

static func hazard_tick(g,e:Dictionary,dt:float):
	for h in e.hazards:
		var prior:Vector2=h.p
		h.t+=dt
		if h.t>=h.life: continue
		if h.kind in ["egg","fuse"]: h.p+=h.v*dt
		if h.kind=="beam" and h.t>=h.warn: h.dir+=h.turn*dt
		if h.kind=="ring" and h.t>=h.warn: h.r+=h.growth*dt
		if h.kind in ["fuse","mine"]:
			if not h.armed:
				if h.kind=="fuse":
					h.clock-=dt
					if h.clock>0: continue
				else:
					if h.t<h.warn or not g.pilots.any(func(q): return q.hp>0 and q.p.distance_to(h.p)<h.blast): continue
				h.armed=true
				h.v=Vector2.ZERO
				h.t=0.0
				h.warn=.6
				h.life=.82
				continue
		if h.t<h.warn: continue
		for q in g.pilots:
			if q.hp<=0: continue
			var contact:=false
			var pos:Vector2=q.p
			match h.kind:
				"beam","scratch":
					var end:Vector2=h.p+Vector2.from_angle(h.dir)*h.length
					contact=Geometry2D.get_closest_point_to_segment(pos,h.p,end).distance_to(pos)<=h.width+8.0
				"ring":
					contact=absf(pos.distance_to(h.p)-h.r)<h.width+8.0 and absf(angle_difference(h.dir,Vector2(h.p).angle_to_point(pos)))>h.gap
				"fuse","mine": contact=pos.distance_to(h.p)<=h.blast+7.0
				"egg":
					contact=g.projectile_contact(prior,h.p,pos,h.r+8)>=0
					if contact: h.t=h.life
			if contact: g.damage(q,1.0,"The Last Chicken","!")
			if h.kind=="egg" and contact: break
	e.hazards=e.hazards.filter(func(h):return h.t<h.life)

static func tick(g,e:Dictionary,dt:float):
	e.clock+=dt
	e.flash=maxf(0,e.flash-dt)
	for i in g.squad: e.cut[i]-=dt
	g.announcement_left=maxf(0,g.announcement_left-dt)
	g.radio_left=maxf(0,g.radio_left-dt)
	if not e.accepted:
		e.face=sin(e.clock*2.1)*.09
		e.p=e.anchor+Vector2(0,4*sin(e.clock*2))
		if e.clock>=7.0: leave(g,e,false)
		return
	g.age=e.cargo_hold.age+e.clock
	e.face+=dt*(1.5+e.phase*.17)
	if e.phase==0:
		e.phase_left-=dt
		if e.phase_left<=0: phase(g,e,1)
		return
	e.phase_left=maxf(0,e.phase_left-dt)
	if e.phase==13:
		if e.phase_left<=.42 and not e.get("burst_done",false):
			e.burst_done=true
			g.burst(e.p,g.GOLD,55)
			g.burst(e.p,g.ICE,24)
			g.cue("break",-13,.68)
		for f in g.dust:
			f.p+=f.v*dt
			f.life-=dt
		g.dust=g.dust.filter(func(f):return f.life>0)
		if e.phase_left<=0: leave(g,e,true)
		return
	e.phase_age+=dt
	e.attack-=dt
	if e.attack<=0: pattern(g,e)
	hazard_tick(g,e,dt)
	for i in g.squad:
		g.move_pilot(i,dt)
		g.update_companions(i)
		var q: Dictionary=g.pilots[i]
		q.p=e.p+Vector2(q.p-e.p).limit_length(380.0)
		if q.hp>0: g.orbit_blade_hit(q,e,i,q.p.distance_to(e.p))
	g.move_ammo(dt)
	g.move_missiles(dt)
	g.move_rift_mines(dt)
	g.move_return_blades(dt)
	for mark in g.weapon_traces: mark.life-=dt
	g.weapon_traces=g.weapon_traces.filter(func(m):return m.life>0)
	for f in g.dust:
		f.p+=f.v*dt
		f.life-=dt
	g.dust=g.dust.filter(func(f):return f.life>0)
	if e.phase<13 and not g.pilots.any(func(q):return q.hp>0): leave(g,e,false)
