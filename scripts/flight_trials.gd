extends RefCounted
## Local-only flight school. Results are independent of campaign money, XP and records.
const COURSES := {"sweep":"Target Sweep","slalom":"Gate Slalom","hunt":"Beacon Hunt","dodge":"Pulse Dodge","relay":"Signal Lock","eggs":"Easter Egg Hunt"}
const PULSE_PERIOD := 2.5
const PULSE_COUNT := 12
const LIMIT := 30.0
const LOCK_TIME := 1.8
const LOCK_RADIUS := 54.0
const LOCKS := [Vector2(-155,-110),Vector2(150,-135),Vector2(190,140),Vector2(-170,150),Vector2(0,0)]
const GATES := [Vector2(108,-28),Vector2(216,-138),Vector2(5,-202),Vector2(-206,-94),Vector2(-112,102),Vector2(110,160),Vector2(224,8),Vector2(51,-116),Vector2(-176,26),Vector2(-22,140)]
const BEACONS := [Vector2(-290,-155),Vector2(-165,-210),Vector2(10,-252),Vector2(158,-164),Vector2(290,-84),Vector2(234,110),Vector2(108,235),Vector2(-56,175),Vector2(-250,126),Vector2(-317,-12),Vector2(72,33),Vector2(-91,-42)]
const EGG_SITES := [Vector2(-180,-70),Vector2(130,-130),Vector2(260,100),Vector2(-310,180),Vector2(50,230),Vector2(-105,-220),Vector2(370,-190),Vector2(-410,35),Vector2(410,210),Vector2(160,70),Vector2(-220,-180),Vector2(0,-90),Vector2(-370,-240),Vector2(350,10),Vector2(-80,150),Vector2(220,-240),Vector2(-270,65),Vector2(90,-210),Vector2(295,-80),Vector2(-180,240),Vector2(50,40),Vector2(-430,-130),Vector2(430,20),Vector2(190,220)]
const EGG_ACTIVE := 6
var egg_points:=0
const TARGETS := [Vector2(153,-54),Vector2(48,144),Vector2(-132,-68),Vector2(-20,-154),Vector2(161,61),Vector2(-155,71),Vector2(86,-107),Vector2(-82,128)]
var g
var key := ""
var elapsed := 0.0
var hits := 0
var next_gate := 0
var result: Dictionary = {}
var session_last: Dictionary = {}
var baseline: Array = []
var base_map := ""
var base_danger := 0
var serial := 0
var contacts := 0
var penalties := 0.0
var feedback_left := 0.0
var feedback := ""
var pulse_zones: Array[Vector2] = []
var pulse_clock := 0.0
var pulse_start_time := 0.0
var pulse_count := 0
var pulse_starts: Dictionary = {}
var pulse_reset: Dictionary = {}
var lock_charge: Array[float] = []
var lock_done: Array[bool] = []
var lock_frame := 0.0
var gate_starts: Dictionary = {}
var gate_reset_endpoints: Dictionary = {}

func _init(deck): g=deck

func clear_locks():
	lock_charge.clear();lock_done.clear();lock_frame=0.0

func clear_gate_motion():
	gate_starts.clear()
	gate_reset_endpoints.clear()

func clear_pulses():
	pulse_zones.clear();pulse_starts.clear();pulse_reset.clear()
	pulse_clock=0.0;pulse_start_time=0.0;pulse_count=0

func fresh():
	clear_gate_motion()
	clear_pulses()
	clear_locks()
	key="";result={};baseline=[]
	elapsed=0;next_gate=0;hits=0;contacts=0;penalties=0;feedback="";feedback_left=0;egg_points=0

func remember():
	baseline=g.pilots.duplicate(true)
	base_map=g.run_map
	base_danger=g.run_danger

func allowed() -> bool:
	return g.run_mode=="Test Range" and not g.online.running and g.online.mode==g.online.OFFLINE and not baseline.is_empty()

func course_available(mode:String) -> bool:
	return COURSES.has(mode) and (mode!="eggs" or (not g.polish_nightmare and g.seasonal_event=="easter"))

func center() -> Vector2: return g.ARENA_SIZE*.5

func reset_lab():
	clear_gate_motion()
	clear_pulses()
	clear_locks()
	g.swarm.clear();g.rounds.clear();g.threats.clear();g.ore_deposits.clear()
	g.missiles.clear();g.rift_mines.clear();g.return_blades.clear();g.weapon_traces.clear()
	g.salvage.clear();g.dust.clear();g.pilot_pings.clear();g.environment_warnings.clear();g.active_lamps.clear()
	g.contract={};g.age=0.0;g.clock=0.0;g.spawn_timer=2.5;g.hazard_clock=4.0;g.repair_clock=0.0
	g.score=0;g.xp=0;g.chain=0;g.best_chain=0;g.chain_left=0.0;g.shake=0.0;g.kills=0
	g.clear_touch_sticks()
	# Restore all timers and mutable matching gear state from launch, not just hull.
	g.pilots=baseline.duplicate(true)
	for pilot in g.pilots: pilot.wallet=99
	g.run_map="Heliopause" if key!="" else base_map
	g.run_danger=0 if key!="" else base_danger
	g.stage_sites=g.StageLayout.layout(g.run_map,g.ARENA_SIZE,1) if key=="" else []
	g.barrier_age=-1.0;g.barrier_map="";g.barrier_cells.clear()
	g.rng.seed=591730
	elapsed=0.0;hits=0;next_gate=0;serial=0;contacts=0;penalties=0.0;egg_points=0
	result={};feedback="";feedback_left=0.0

func leave(resume_now: bool=true):
	if not allowed(): return
	key=""
	reset_lab()
	for i in 3:
		var t: Dictionary=g.spawn_enemy("training_dummy")
		t.p=center()+Vector2(147+i*53,51*(i-1));t.restore_p=t.p
	if resume_now:
		g.resume()
		g.announce("FREE PRACTICE   /   Pause for Flight Trials")

func request_start(mode:String,return_to:Callable):
	if not allowed() or not course_available(mode):return
	if key.is_empty() or not result.is_empty():
		start(mode)
		return
	var verb:="Restart" if mode==key else "Switch to"
	g.panel("%s %s?"%[verb,COURSES[mode]],"Your current attempt will be discarded. Saved bests will stay.")
	g.cancel_confirmation=return_to
	g.action("Keep current attempt",return_to)
	g.action("%s %s"%[verb,COURSES[mode]],start.bind(mode))

func start(mode: String):
	if not allowed() or not course_available(mode): return
	key=mode;reset_lab()
	if key=="sweep":
		for i in 3: target()
	elif key=="slalom":
		var objects: Array=[]
		for i in GATES.size():
			objects.append({"objective":"slipgate","p":center()+GATES[i],"r":33.0,"used":false,"order":i+1})
		g.contract={"kind":"trial_slalom","progress":0,"goal":GATES.size(),"objects":objects}
	elif key=="hunt":
		var objects: Array=[]
		for point in BEACONS:
			objects.append({"objective":"pod","p":center()+point,"r":26.0,"used":false})
		g.contract={"kind":"trial_hunt","progress":0,"goal":BEACONS.size(),"objects":objects}
	elif key=="eggs":
		g.contract={"kind":"trial_eggs","progress":0,"goal":EGG_SITES.size(),"objects":[]}
		for i in EGG_ACTIVE: spawn_egg()
	elif key=="relay":
		for point in LOCKS:
			lock_charge.append(0.0);lock_done.append(false)
	elif key=="dodge":
		for pilot in g.pilots: pulse_zones.append(pilot.p)
	g.resume()
	match key:
		"sweep": g.announce("TARGET SWEEP   /   Break as many targets as you can")
		"slalom": g.announce("GATE SLALOM   /   Fly through numbered gates in order")
		"hunt": g.announce("BEACON HUNT   /   Collect every beacon in any order")
		"eggs": g.announce("EASTER EGG HUNT   /   Green 10, Pink 25, Gold 50 points")
		"relay": g.announce("SIGNAL LOCK   /   Stay inside each ring to lock its signal")
		"dodge": g.announce("PULSE DODGE   /   Leave every warning ring before it fires")

func spawn_egg():
	if serial>=EGG_SITES.size(): return
	var kind:int=g.SeasonalEvents.egg_kind(serial)
	g.contract.objects.append({"objective":"egg","p":center()+EGG_SITES[serial],"r":27.0,"used":false,"egg_kind":kind,"points":g.SeasonalEvents.EGG_VALUES[kind]})
	serial+=1

func target():
	var t: Dictionary=g.spawn_enemy("training_dummy")
	var index:int=serial%TARGETS.size()
	t.trial_number=serial;t.trial_home=center()+TARGETS[index];t.p=t.trial_home
	t.maxhp=3.0;t.hp=3.0;t.r=17.0
	serial+=1

func before(dt: float):
	if key=="" or not result.is_empty(): return
	lock_frame=minf(dt,maxf(0,LIMIT-elapsed))
	elapsed=minf(LIMIT,elapsed+dt)
	feedback_left=maxf(0,feedback_left-dt)
	if key in ["slalom","hunt","relay","eggs"]:
		clear_gate_motion()
		for i in g.pilots.size():
			if g.pilots[i].hp>0: gate_starts[i]=g.pilots[i].p
	if key=="dodge":
		pulse_start_time=pulse_clock
		pulse_clock=minf(LIMIT,pulse_clock+dt)
		pulse_starts.clear()
		for i in g.pilots.size(): pulse_starts[i]=g.pilots[i].p
	if key=="sweep":
		for t in g.swarm:
			if not t.has("trial_number"): continue
			var i: int=t.trial_number
			t.p=Vector2(t.trial_home)+Vector2(24*sin(elapsed*1.65+i*1.47),24*cos(elapsed*1.15+i*.91))

func hit(t: Dictionary,power: float):
	if key!="sweep" or not t.has("trial_number") or t.hp<=0 or power<=0: return
	contacts+=1

func resolve():
	if key!="sweep": return
	var count:=0
	for i in range(g.swarm.size()-1,-1,-1):
		var t: Dictionary=g.swarm[i]
		if t.get("hp",1)>0 or not t.has("trial_number"): continue
		g.swarm.remove_at(i)
		g.burst(t.p,g.ICE,8);hits+=1;count+=1
	if count:
		for i in count: target()
		g.cue("gem",-18,1.08)
		feedback="+%d   /   TARGET CLEARED"%(100*count);feedback_left=.8

func fog(pilot: Dictionary):
	# The reset to the beacon is a teleport, not part of the pilot's flight path.
	if key in ["slalom","hunt","relay","eggs"]:
		for i in g.pilots.size():
			if is_same(g.pilots[i],pilot):
				gate_reset_endpoints[i]=pilot.p
				break
	if key=="dodge":
		for i in g.pilots.size():
			if is_same(g.pilots[i],pilot): pulse_reset[i]=true
	pilot.p=center();pilot.fog_left=0.0;pilot.boost=0.0;pilot.erase("sling")
	if key!="":
		penalties+=2.0;elapsed=minf(LIMIT,elapsed+2.0)
		feedback="BOUNDARY RESET   /   +2 s";feedback_left=1.8
	else: g.announce("RANGE BOUNDARY   /   Back at the practice beacon")

func after():
	if key=="" or not result.is_empty(): return
	if key=="slalom":
		# Scan forward in frame time even when multiple pilots cross gates.
		# A later gate passed before its predecessor never counts retroactively.
		var cursor := 0.0
		while next_gate<GATES.size():
			var marker: Dictionary=g.contract.objects[next_gate]
			var first := INF
			for i in g.pilots.size():
				var pilot: Dictionary=g.pilots[i]
				if pilot.hp<=0: continue
				var end: Vector2=gate_reset_endpoints.get(i,pilot.p)
				var start: Vector2=gate_starts.get(i,end)
				var tail := start.lerp(end,cursor)
				var at := 0.0 if tail.distance_squared_to(marker.p)<=marker.r*marker.r else Geometry2D.segment_intersects_circle(tail,end,marker.p,marker.r)
				if at>=0.0: first=minf(first,lerpf(cursor,1.0,at))
			if is_inf(first): break
			cursor=first
			marker.used=true;next_gate+=1;g.contract.progress=next_gate
			feedback="GATE %02d CLEAR"%next_gate;feedback_left=.7
			g.cue("gem",-17,.85+.05*next_gate)
		clear_gate_motion()
	if key=="hunt":
		# Every beacon is independent, so squads can split routes. Each marker can be
		# claimed just once, even by simultaneous pilots or a boost through it.
		for marker in g.contract.objects:
			if marker.used: continue
			for i in g.pilots.size():
				var pilot: Dictionary=g.pilots[i]
				if pilot.hp<=0: continue
				var end: Vector2=gate_reset_endpoints.get(i,pilot.p)
				var start: Vector2=gate_starts.get(i,end)
				if start.distance_squared_to(marker.p)<=marker.r*marker.r or end.distance_squared_to(marker.p)<=marker.r*marker.r or (start!=end and Geometry2D.segment_intersects_circle(start,end,marker.p,marker.r)>=0.0):
					marker.used=true;next_gate+=1;g.contract.progress=next_gate
					feedback="BEACON %02d OF %02d"%[next_gate,BEACONS.size()];feedback_left=.7
					g.cue("gem",-17,.85+.04*next_gate)
					break
		clear_gate_motion()
	if key=="eggs": resolve_eggs()
	if key=="dodge": resolve_pulses()
	if key=="relay": resolve_locks()
	if elapsed>=LIMIT-.00001 or (key in ["slalom","hunt","relay","eggs"] and next_gate==course_goal()): finish()

func resolve_eggs():
	# All crews share markers; only one award per egg, including dash crossings.
	var collected:=0
	for marker in g.contract.objects:
		if marker.used: continue
		for i in g.pilots.size():
			var pilot:Dictionary=g.pilots[i]
			if pilot.hp<=0: continue
			var end:Vector2=gate_reset_endpoints.get(i,pilot.p)
			var start:Vector2=gate_starts.get(i,end)
			if start.distance_squared_to(marker.p)<=marker.r*marker.r or end.distance_squared_to(marker.p)<=marker.r*marker.r or (start!=end and Geometry2D.segment_intersects_circle(start,end,marker.p,marker.r)>=0.0):
				marker.used=true;next_gate+=1;collected+=1;egg_points+=int(marker.points)
				g.contract.progress=next_gate
				feedback="%s EGG   +%d"%[g.SeasonalEvents.EGG_NAMES[marker.egg_kind].to_upper(),marker.points];feedback_left=.9
				g.cue("gem",-17,.92+marker.egg_kind*.1)
				break
	g.contract.objects=g.contract.objects.filter(func(marker): return not marker.used)
	for i in collected: spawn_egg()
	clear_gate_motion()

func resolve_locks():
	# A complete tick must remain inside the convex ring. Crossing it at boost
	# speed or being teleported into it cannot bank dwell time.
	for j in LOCKS.size():
		if lock_done[j]: continue
		var location: Vector2=center()+LOCKS[j]
		var occupied:=false
		for i in g.pilots.size():
			var pilot: Dictionary=g.pilots[i]
			if pilot.hp<=0 or gate_reset_endpoints.has(i) or not gate_starts.has(i): continue
			if Vector2(gate_starts[i]).distance_squared_to(location)<=LOCK_RADIUS*LOCK_RADIUS and Vector2(pilot.p).distance_squared_to(location)<=LOCK_RADIUS*LOCK_RADIUS:
				occupied=true
				break
		lock_charge[j]=minf(LOCK_TIME,lock_charge[j]+lock_frame) if occupied else 0.0
		if lock_charge[j]>=LOCK_TIME-.00001:
			lock_done[j]=true;next_gate+=1
			feedback="SIGNAL %02d OF %02d LOCKED"%[next_gate,LOCKS.size()];feedback_left=.9
			g.cue("gem",-17,1.05)
	clear_gate_motion()
	lock_frame=0.0

func draw_locks(offset: Vector2):
	for j in LOCKS.size():
		var p: Vector2=center()+LOCKS[j]+offset
		var color: Color=g.ICE if lock_done[j] else g.GOLD
		g.draw_circle(p,LOCK_RADIUS,Color(color,.12))
		g.ring(p,LOCK_RADIUS,color,2.0)
		if lock_charge[j]>0:
			g.draw_arc(p,LOCK_RADIUS-5,-PI*.5,-PI*.5+TAU*lock_charge[j]/LOCK_TIME,48,color,4.0,true)
		g.label_at(p+Vector2(-24,5),"LOCKED" if lock_done[j] else "%.1f s"%maxf(0,LOCK_TIME-lock_charge[j]),14,g.WHITE)

func pulse_radius() -> float:
	return 90.0+float(pulse_count%4)*20.0

func resolve_pulses():
	while pulse_count<PULSE_COUNT and pulse_clock+0.00001>=(pulse_count+1)*PULSE_PERIOD:
		var at: float=clampf(((pulse_count+1)*PULSE_PERIOD-pulse_start_time)/maxf(.000001,pulse_clock-pulse_start_time),0.0,1.0)
		var radius:=pulse_radius()
		var safe:=0
		var new_zones: Array[Vector2]=[]
		for i in g.pilots.size():
			var pilot: Dictionary=g.pilots[i]
			var point: Vector2=Vector2(pulse_starts.get(i,pilot.p)).lerp(pilot.p,at)
			if pulse_reset.has(i): point=pilot.p
			new_zones.append(point)
			if pilot.hp>0 and not pulse_reset.has(i) and not pulse_zones.any(func(zone): return point.distance_squared_to(zone)<=radius*radius): safe+=1
			else: contacts+=1
		hits+=safe; pulse_count+=1
		pulse_zones=new_zones
		# A reset cannot grant a dodge even if a large frame crosses more than one pulse.
		if pulse_clock<(pulse_count+1)*PULSE_PERIOD: pulse_reset.clear()
		feedback="%d SAFE / %d CAUGHT"%[safe,g.pilots.size()-safe];feedback_left=1.2
		g.cue("gem" if safe==g.pilots.size() else "alarm",-18)

func draw_pulses(offset: Vector2):
	if key=="relay" and result.is_empty():
		draw_locks(offset);return
	if key!="dodge" or pulse_count>=PULSE_COUNT or not result.is_empty(): return
	var radius:=pulse_radius()
	var charge:=clampf((pulse_clock-pulse_count*PULSE_PERIOD)/PULSE_PERIOD,0.0,1.0)
	for zone in pulse_zones:
		var p:=zone+offset
		g.draw_circle(p,radius,Color(g.ROSE,.14))
		g.ring(p,radius,g.ROSE,2.0)
		g.draw_arc(p,radius-5,-PI*.5,-PI*.5+TAU*maxf(.01,charge),48,g.GOLD,4.0,true)
		g.label_at(p+Vector2(-16,5),"EXIT",14,g.WHITE)

func course_goal() -> int:
	if key=="eggs": return EGG_SITES.size()
	return LOCKS.size() if key=="relay" else (BEACONS.size() if key=="hunt" else GATES.size())

func score_value() -> int:
	if key=="eggs": return egg_points
	if key in ["sweep","dodge"]: return hits*100
	return next_gate*100+(maxi(0,int(round((LIMIT-elapsed)*10))) if next_gate==course_goal() else 0)

func record_key(mode: String) -> String: return "%s_%dp"%[mode,g.squad]

func best(mode: String) -> int:
	if not COURSES.has(mode): return 0
	var raw=g.settings.get_value("flight_trials",record_key(mode),0)
	return maxi(0,raw) if raw is int else 0

func save_record(points: int) -> bool:
	var name := record_key(key)
	var cfg: ConfigFile=g.settings
	var existed:=cfg.has_section_key("flight_trials",name)
	var previous=cfg.get_value("flight_trials",name,0)
	cfg.set_value("flight_trials",name,points)
	var tmp: String=g.settings_path+".trial-pending"
	var err:=cfg.save(tmp)
	var check:=ConfigFile.new()
	if err==OK:
		err=check.load(tmp)
		if err==OK and check.get_value("flight_trials",name,-1)!=points: err=ERR_FILE_CORRUPT
	if err==OK: err=DirAccess.rename_absolute(tmp,g.settings_path)
	if err==OK: return true
	if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
	if existed: cfg.set_value("flight_trials",name,previous)
	else: cfg.erase_section_key("flight_trials",name)
	return false

func finish():
	if not allowed() or key=="" or not result.is_empty(): return
	var points:=score_value()
	var old:=best(key)
	result={"completed":key=="sweep" or (pulse_count==PULSE_COUNT if key=="dodge" else next_gate==course_goal()),"count":hits if key in ["sweep","dodge"] else next_gate,
		"time":elapsed,"points":points,"previous":old,"record":false,"save_failed":false,"contacts":contacts,"penalties":penalties}
	session_last[record_key(key)]=points
	if points>old:
		result.record=save_record(points)
		result.save_failed=not result.record
	show_result()

func menu():
	if not allowed(): return
	g.state="trial_menu"
	g.panel("Flight Trials","30 seconds with your current loadout. Solo and crew records stay separate.")
	if course_available("eggs"): g.panel_y=257
	for mode in COURSES:
		if not course_available(mode): continue
		var saved:=best(mode)
		var last:Variant=session_last.get(record_key(mode))
		var best_label:=str(saved) if saved>0 else "-"
		var last_label:=str(last) if last!=null else "-"
		g.action("%s   /   Best: %s   /   Last: %s"%[COURSES[mode],best_label,last_label],request_start.bind(mode,menu))
		if course_available("eggs"): g.panel_y-=6
	g.action("Free practice",leave)
	if course_available("eggs"): g.panel_y-=6
	g.action("Back to pause",g.show_pause)
	g.caption("Last = most recent result this session. Best = saved record.",Vector2(250,630),14,g.MUTED)
	g.cancel_confirmation=g.show_pause

func show_result():
	g.state="trial_result"
	var detail: String
	if key=="eggs": detail="%d of %d eggs   /   %.1f s   /   Green 10, Pink 25, Gold 50"%[next_gate,course_goal(),elapsed]
	elif key=="sweep": detail="%d targets cleared   /   %d damaging hits in %.1f s"%[hits,contacts,elapsed]
	elif key=="dodge": detail="%d safe / %d caught   /   %d of %d pulses   /   %.1f s"%[hits,contacts,pulse_count,PULSE_COUNT,elapsed]
	else: detail="%d of %d %s   /   %.1f s including %.0f s in boundary penalties"%[next_gate,course_goal(),"signals" if key=="relay" else ("beacons" if key=="hunt" else "gates"),elapsed,penalties]
	g.panel(COURSES[key],detail)
	var saved:=best(key)
	var summary:="This run: %d points   /   Saved best: %s"%[result.points,str(saved) if saved>0 else "-"]
	g.caption(summary,Vector2(250,244),19,g.GOLD)
	var comparison:=""
	if result.record: comparison="NEW PERSONAL BEST"
	elif result.save_failed: comparison="New high score, but the record was not saved."
	elif saved>0:
		comparison="Matched your personal best." if result.points==saved else "%d points short of your best."%(saved-result.points)
	if not comparison.is_empty():g.caption(comparison,Vector2(250,271),14,g.MUTED)
	g.panel_y=300
	g.action("Retry "+COURSES[key],start.bind(key))
	g.action("Choose a trial",menu)
	g.action("Free practice",leave)
	g.action("Return to hangar",g.hangar)
	g.cancel_confirmation=menu
	g.cue("clear",-15)

func draw_hud(view):
	if key=="" or g.state!="flight" or not result.is_empty(): return
	var pos:=Vector2(18,86 if g.hud_layout!=2 else 16)
	if key=="eggs": pos=Vector2(158,86 if g.hud_layout!=2 else 16)
	var rect:=Rect2(pos,Vector2(278,92 if key=="eggs" else (72 if feedback_left>0 else 54)))
	view.draw_rect(rect,Color(g.HUD_PANEL,.95));view.draw_rect(rect,Color(g.ICE,.7),false)
	var text:String=("TARGET SWEEP   /   %d targets"%hits) if key=="sweep" else ("GATE SLALOM   /   Gate %d of %d"%[mini(next_gate+1,GATES.size()),GATES.size()])
	if key=="eggs": text="EGG HUNT   /   %d of %d eggs"%[next_gate,EGG_SITES.size()]
	if key=="hunt": text="BEACON HUNT   /   %d of %d"%[next_gate,BEACONS.size()]
	if key=="relay": text="SIGNAL LOCK   /   %d of %d"%[next_gate,LOCKS.size()]
	if key=="dodge": text="PULSE DODGE   /   %d of %d"%[pulse_count,PULSE_COUNT]
	view.label_at(pos+Vector2(11,18),text,14,g.WHITE)
	view.label_at(pos+Vector2(11,38),"%04d pts    /    %.1f s left"%[score_value(),maxf(0,LIMIT-elapsed)],14,g.ICE)
	if key=="eggs":
		view.label_at(pos+Vector2(11,54),"Green 10  /  Pink 25  /  Gold 50",12,g.WHITE)
	if feedback_left>0: view.label_at(pos+Vector2(11,76 if key=="eggs" else 59),feedback,12,g.GOLD)
