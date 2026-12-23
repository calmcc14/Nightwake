extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
const FS=preload("res://scripts/flight_save.gd")
var g
var checks:=0
var failed:=0
func ck(ok:bool,msg:String):
	checks+=1
	if not ok:
		failed+=1
		push_error(msg)
func _initialize(): call_deferred("run")

func press_button(label:String) -> bool:
	for b in g.buttons:
		if b.text.begins_with(label):
			b.pressed.emit();return true
	return false

func has_text(fragment:String)->bool:
	return g.ui.get_children().any(func(n):return (n is Label or n is Button) and n.text.contains(fragment))

func run():
	var deck=Deck.instantiate()
	g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://flight-trials-regression-"+str(OS.get_process_id())+".cfg"
	root.add_child(deck)
	await process_frame
	g.set_physics_process(false);g.set_process(false)
	g.selected_map="Graveyard Grid";g.selected_mode="Standard";g.launch(1)
	g.pilots[0].wallet=27
	ck(g.save_flight(),"Standard save written")
	var original:Dictionary=FS.read(g.settings_path,false).duplicate(true)
	var totals:Dictionary=g.archive.profile.totals.duplicate(true)
	g.selected_mode="Test Range";g.launch(1)
	ck(g.swarm.size()==3 and g.trials.key=="" and g.state=="flight","Test Range still opens to free practice")
	var q:Dictionary=g.pilots[0]
	g.update_edge_fog(q,1.0)
	q.p=g.ARENA_MIN;q.fog_left=.01;g.update_edge_fog(q,.1)
	ck(q.p==g.ARENA_SIZE*.5 and q.hp==q.maxhp and g.state=="flight","Practice boundary recovers instead of killing pilot")
	# Give every lingering projectile a stale reference; none may survive the reset.
	g.missiles=[{"target":g.swarm[0]}];g.rift_mines=[{}];g.return_blades=[{}];g.rounds=[{}];g.threats=[{}];g.weapon_traces=[{}]
	q.cool=3.1;q.secondary_clock=9.1;q.wallet=2
	g.reset_training_targets()
	ck(g.missiles.is_empty() and g.rift_mines.is_empty() and g.return_blades.is_empty() and g.rounds.is_empty() and g.threats.is_empty() and g.weapon_traces.is_empty(),"Reset clears old ordnance")
	ck(g.pilots[0].wallet==99 and g.pilots[0].cool==0 and g.pilots[0].secondary_clock==1.0 and g.spawn_timer==2.5,"Reset restores pilot kit, cooldowns and range clock")
	g.pause_run();ck(press_button("Flight Trials") and g.state=="trial_menu","Pause entry leads to course selection")
	ck(press_button("Target Sweep") and g.trials.key=="sweep","Real course picker starts Target Sweep")
	ck(g.swarm.size()==3 and g.run_map=="Heliopause" and g.contract.is_empty(),"Neutral measured arena has three marked targets")
	var tgt:Dictionary=g.swarm[0];var initial:Vector2=tgt.p
	g.trials.before(.25);ck(tgt.p!=initial and tgt.trial_number==0,"Moving target follows its trial sequence")
	g.hit_target(tgt,2.0,.15);g.resolve_hits()
	ck(g.trials.contacts==1 and g.trials.hits==0 and tgt.hp==1,"Partial damage contributes contact but no kill")
	g.hit_target(tgt,2.0,.15);g.resolve_hits();g.resolve_hits()
	ck(g.trials.hits==1 and g.trials.score_value()==100 and g.swarm.size()==3 and not g.swarm.has(tgt),"Real rail damage retires one target once and replaces it")
	g.pause_run();var paused:float=g.trials.elapsed
	g._physics_process(1.0)
	ck(g.trials.elapsed==paused and not g.save_flight(),"Pause freezes trial and does not write a campaign checkpoint")
	g.resume();g.trials.elapsed=29.99;g.advance(.12)
	ck(g.trials.result.points==100 and g.trials.elapsed==30 and g.state=="trial_result","Timed finish caps the clock and awards exact points")
	ck(g.trials.best("sweep")==100 and g.trials.best("slalom")==0,"Personal best belongs to this course")
	ck(has_text("This run: 100 points   /   Saved best: 100") and has_text("NEW PERSONAL BEST"),"Successful record shows the current and saved scores separately")
	ck(press_button("Retry Target Sweep") and g.trials.elapsed==0 and g.trials.hits==0 and g.trials.serial==3 and g.trials.result.is_empty(),"Single button retries the same fixed course from zero")
	g.trials.elapsed=7.0;g.trials.hits=3
	g.pause_run()
	ck(press_button("Restart Target Sweep") and g.state=="pause" and g.trials.elapsed==7.0,"Restart from Pause asks before changing the timer")
	ck(g.buttons[0].text=="Keep current attempt" and g.buttons[0].has_focus(),"Confirmation defaults to keeping the current run")
	g.menu_back()
	ck(g.state=="pause" and g.trials.hits==3 and g.trials.elapsed==7.0,"Back cancels without touching score or elapsed time")
	ck(press_button("Flight Trials") and press_button("Gate Slalom") and g.trials.key=="sweep","Changing courses also asks before abandoning an active trial")
	ck(press_button("Keep current attempt") and g.state=="trial_menu" and g.trials.elapsed==7.0,"Cancel from the chooser returns to the chooser")
	ck(press_button("Back to pause") and press_button("Restart Target Sweep") and press_button("Restart Target Sweep"),"Confirm restarts the current course")
	ck(g.state=="flight" and g.trials.elapsed==0 and g.trials.hits==0 and g.trials.best("sweep")==100 and g.trials.session_last.get("sweep_1p")==100,"Confirmed restart clears only the unfinished attempt")
	ck(FS.read(g.settings_path,false)==original,"Restart confirmation never changes campaign checkpoint")
	g.trials.elapsed=29.99;g.advance(.03)
	ck(not g.trials.result.record and g.trials.best("sweep")==100,"Worse retry never overwrites a record")
	ck(has_text("This run: 0 points   /   Saved best: 100") and has_text("100 points short"),"Worse results explain the gap without replacing the record")
	g.menu_back()
	ck(has_text("Target Sweep   /   Best: 100   /   Last: 0") and has_text("Gate Slalom   /   Best: -   /   Last: -"),"Menu distinguishes a real zero from an unplayed course")
	ck(g.state=="trial_menu" and press_button("Gate Slalom"),"Results back / course navigation works")
	g.pilots[0].p=g.contract.objects[2].p;g.trials.after()
	ck(g.trials.next_gate==0,"Out-of-order gates do not score")
	var count:int=g.trials.GATES.size()
	for i in count:
		g.pilots[0].p=g.contract.objects[i].p;g.advance(.5)
	ck(g.state=="trial_result" and g.trials.result.completed and g.trials.result.count==10 and g.trials.result.time==5,"Ten ordered gates complete early")
	ck(g.trials.result.points==1250 and g.trials.best("slalom")==1250,"Slalom awards gates plus time left")
	ck(press_button("Free practice") and g.run_map=="Graveyard Grid" and g.swarm.size()==3 and g.contract.is_empty(),"Returning to free practice restores map and dummies")
	g.trials.start("slalom");g.pilots[0].p=g.ARENA_MIN;g.pilots[0].fog_left=.001;g.update_edge_fog(g.pilots[0],.016)
	ck(g.trials.penalties==2 and g.trials.elapsed==2 and g.pilots[0].hp>0 and g.pilots[0].p==g.ARENA_SIZE*.5,"Timed boundary return adds two seconds only")
	g.trials.leave();g.hangar()
	ck(FS.read(g.settings_path,false)==original and g.archive.profile.totals==totals and g.best==0,"No campaign progress, unlock, or best inflation")
	g.selected_mode="Test Range";g.launch(2);g.trials.start("slalom")
	ck(g.trials.best("slalom")==0 and g.pilots.size()==2,"Crew PB is separate from solo")
	ck(not g.trials.session_last.has(g.trials.record_key("slalom")) and g.trials.session_last.get("slalom_1p")==1250,"Session last also stays separate by crew count")
	g.pilots[1].p=g.contract.objects[0].p;g.advance(.01)
	ck(g.trials.next_gate==1,"Second local seat may fly a gate for the crew")
	# Real boost across a gate with both tick endpoints outside its radius.
	g.trials.start("slalom")
	var gate: Vector2=g.contract.objects[0].p
	var runner: Dictionary=g.pilots[0]
	runner.p=gate-Vector2(82,0);runner.a=0.0;runner.boost=1.0
	g.advance(164.0/(runner.speed*3.25))
	ck(runner.p.distance_to(gate)>33 and g.trials.next_gate==1 and g.contract.objects[0].used,"A real boost through the gate scores with both endpoints outside")
	g.trials.start("slalom")
	runner=g.pilots[0];runner.p=gate+Vector2(-82,35);runner.a=0.0;runner.boost=1.0
	g.advance(164.0/(runner.speed*3.25))
	ck(g.trials.next_gate==0,"A near miss outside the radius earns no gate credit")
	# Force a frame long enough to cross two actual gates on the same line.
	var gate2: Vector2=g.contract.objects[1].p
	var ray: Vector2=gate.direction_to(gate2)
	var stride: float=gate.distance_to(gate2)+100.0
	g.trials.start("slalom")
	runner=g.pilots[0];runner.p=gate-ray*50;runner.a=ray.angle();runner.boost=1.0
	g.advance(stride/(runner.speed*3.25))
	ck(g.trials.next_gate==2 and g.contract.progress==2,"Two ordered crossings in one simulation step both score")
	g.trials.start("slalom")
	runner=g.pilots[0];runner.p=gate2+ray*50;runner.a=(-ray).angle();runner.boost=1.0
	g.advance(stride/(runner.speed*3.25))
	ck(g.trials.next_gate==1 and not g.contract.objects[1].used,"Crossing gate two before gate one earns no retroactive credit")
	# Seat index must not override the chronology of a two-player crossing.
	g.trials.start("slalom")
	for i in 2:
		var craft: Dictionary=g.pilots[i]
		var assigned_gate: Vector2=gate2 if i==0 else gate
		craft.p=assigned_gate-Vector2(70 if i==0 else 45,0)
		craft.a=0.0;craft.boost=1.0;craft.speed=400.0
	g.advance(.10)
	ck(g.trials.next_gate==2,"In one tick, a later seat can cross first and unlock an earlier seat's next gate")
	# Start at the arena boundary on a line whose direct reset would cross gate 1.
	g.trials.start("slalom")
	runner=g.pilots[0]
	var from_beacon: Vector2=g.trials.center().direction_to(gate)
	runner.p=g.trials.center()+from_beacon*((g.ARENA_MAX.x-g.trials.center().x)/from_beacon.x)
	runner.fog_left=.001
	g.advance(.016)
	ck(g.trials.next_gate==0 and g.trials.penalties==2 and runner.p==g.trials.center(),"Boundary teleport across a gate does not count as flight")
	# A downed pilot cannot clear a gate while the healthy wingmate stays outside.
	g.trials.start("slalom")
	g.pilots[0].hp=0;g.pilots[0].p=gate
	g.advance(.016)
	ck(g.trials.next_gate==0,"Downed pilots do not score even inside a gate")
	# Drive a whole gate run with normal touchscreen steering, not teleports.
	g.trials.start("slalom");g.touch_joystick_enabled=true
	for f in 1802:
		if g.state!="flight": break
		var pilot:Dictionary=g.pilots[0]
		var axis:Vector2=Vector2(pilot.p).direction_to(g.contract.objects[g.trials.next_gate].p)
		g.touch_sticks[0]={"offset":axis*g.TOUCH_STICK_TRAVEL,"origin":Vector2(100,440),"index":707}
		g.advance(1.0/60.0)
	ck(g.state=="trial_result" and g.trials.result.completed and g.trials.elapsed>3.0 and g.trials.elapsed<30.0,"Normal flight inputs navigate every reachable gate within 30 seconds")
	g.trials.start("sweep")
	for f in 1802:
		if g.state!="flight": break
		g.advance(1.0/60.0)
	ck(g.state=="trial_result" and g.trials.hits>0 and g.trials.elapsed>29.99,"Actual auto-rail/loadout and moving targets complete a full 1800-tick Sweep")
	# Beacon Hunt is a separate route-planning objective reached from the real picker.
	ck(press_button("Choose a trial") and press_button("Beacon Hunt"),"Beacon Hunt opens from the result course picker")
	ck(g.trials.key=="hunt" and g.contract.objects.size()==12 and g.swarm.is_empty() and g.trials.best("hunt")==0,"Fixed twelve-beacon field with independent initial PB")
	var last_beacon: Dictionary=g.contract.objects[11]
	for q2 in g.pilots: q2.p=last_beacon.p
	g.advance(.02)
	ck(g.trials.next_gate==1 and last_beacon.used and not g.contract.objects[0].used,"Any order allowed; two pilots claim a beacon only once")
	g.advance(.02)
	ck(g.trials.next_gate==1,"Claimed beacon stays claimed")
	g.trials.start("hunt")
	var beacon: Dictionary=g.contract.objects[0]
	var racer: Dictionary=g.pilots[0]
	racer.p=beacon.p-Vector2(70,0);racer.a=0.0;racer.boost=1.0
	g.advance(140.0/(racer.speed*3.25))
	ck(beacon.used and racer.p.distance_to(beacon.p)>beacon.r,"Fast boost crossing claims without an inside endpoint")
	g.trials.start("hunt")
	var outer: Vector2=g.contract.objects[0].p
	var direction: Vector2=g.trials.center().direction_to(outer)
	g.pilots[0].p=g.trials.center()+direction*((g.ARENA_MIN.x-g.trials.center().x)/direction.x)
	g.pilots[0].fog_left=.001
	g.advance(.016)
	ck(g.trials.next_gate==0 and g.trials.penalties==2 and g.pilots[0].p==g.trials.center(),"Beacon Hunt ignores boundary teleport path and adds normal time penalty")
	g.trials.start("hunt")
	g.pilots[0].hp=0;g.pilots[0].p=g.contract.objects[0].p
	g.advance(.016)
	ck(g.trials.next_gate==0,"Downed pilot cannot claim beacon")
	g.trials.start("hunt")
	g.pilots[0].p=g.contract.objects[0].p
	g.advance(.02);g.trials.elapsed=29.99;g.advance(.02)
	ck(g.state=="trial_result" and not g.trials.result.completed and g.trials.result.points==100 and g.trials.best("hunt")==100,"Time expiry records only collected beacons")
	ck(press_button("Retry Beacon Hunt") and g.trials.next_gate==0 and g.contract.objects.all(func(m):return not m.used),"Retry resets all markers and preserves saved best")
	# Navigate by ordinary touch steering, picking the nearest remaining marker.
	g.touch_joystick_enabled=true
	for f in 1802:
		if g.state!="flight": break
		var pilot:Dictionary=g.pilots[0]
		var closest:Dictionary={}
		var dist:=INF
		for m in g.contract.objects:
			if not m.used and pilot.p.distance_squared_to(m.p)<dist:
				dist=pilot.p.distance_squared_to(m.p)
				closest=m
		if closest.is_empty(): break
		var axis:Vector2=Vector2(pilot.p).direction_to(closest.p)
		g.touch_sticks[0]={"offset":axis*g.TOUCH_STICK_TRAVEL,"origin":Vector2(100,440),"index":707}
		g.advance(1.0/60.0)
	ck(g.state=="trial_result" and g.trials.result.completed and g.trials.result.count==12 and g.trials.result.points>1200 and g.trials.best("hunt")==g.trials.result.points,"Real touchscreen navigation collects all 12 beacons within the limit")
	ck(g.trials.best("hunt")>1200 and g.trials.session_last.has("hunt_2p") and not g.trials.session_last.has("hunt_1p"),"Crew beacon PB stays separate from solo")
	ck(FS.read(g.settings_path,false)==original and g.archive.profile.totals==totals,"Beacon Hunt leaves campaign checkpoint and totals unchanged")
	ck(press_button("Choose a trial") and press_button("Pulse Dodge"),"Pulse Dodge begins through real course picker")
	ck(g.trials.pulse_zones.size()==2 and g.trials.score_value()==0 and g.trials.best("dodge")==0,"Pulse warnings immediately target each crew member")
	var still: Dictionary=g.pilots[0]
	var dodger: Dictionary=g.pilots[1]
	var zone: Vector2=still.p
	# Hold one pilot still, move the other beyond both warning circles.
	dodger.p=zone+Vector2(250,0)
	g.advance(2.5)
	ck(g.trials.hits==1 and g.trials.contacts==1 and g.trials.pulse_count==1,"Only the pilot outside both zones scores on pulse one")
	g.trials.start("dodge")
	# Even a boundary teleport out of the warning zone is not a dodge.
	g.pilots[0].p=g.ARENA_MIN;g.pilots[0].fog_left=.001
	g.advance(.016)
	g.pilots[0].p=g.trials.center()+Vector2(350,0)
	g.advance(2.484)
	ck(g.trials.penalties==2 and g.trials.contacts>=1 and g.trials.pulse_count==1,"Boundary reset cannot score a dodge")
	g.trials.start("dodge");g.touch_joystick_enabled=true
	for f in 1802:
		if g.state!="flight": break
		for i in g.pilots.size():
			var pilot: Dictionary=g.pilots[i]
			var axis: Vector2=[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP][g.trials.pulse_count%4]
			g.touch_sticks[i]={"offset":axis*g.TOUCH_STICK_TRAVEL,"origin":Vector2(100,440),"index":707+i}
		g.advance(1.0/60.0)
	ck(g.state=="trial_result" and g.trials.elapsed>=29.99 and g.trials.hits>0 and g.trials.result.points==g.trials.hits*100,"Real touch-driven full timed trial scores actual dodges")
	ck(g.trials.best("dodge")==g.trials.result.points and g.trials.session_last.has("dodge_2p") and not g.trials.session_last.has("dodge_1p"),"Dodge record is separate by crew and course")
	ck(press_button("Retry Pulse Dodge") and g.trials.pulse_count==0 and g.trials.hits==0,"Retry restores warnings and score")
	ck(FS.read(g.settings_path,false)==original and g.archive.profile.totals==totals,"Pulse Dodge leaves campaign checkpoint and profile totals untouched")
	g.pause_run();ck(press_button("Flight Trials") and press_button("Signal Lock") and press_button("Switch to Signal Lock"),"Signal Lock opens from actual course menu with normal confirmation")
	ck(g.trials.lock_charge.size()==5 and g.trials.lock_done.size()==5 and g.trials.best("relay")==0,"Five fixed signal rings and independent record")
	var lock:Vector2=g.trials.center()+g.trials.LOCKS[0]
	for craft in g.pilots: craft.p=lock
	g.advance(.9)
	ck(is_equal_approx(g.trials.lock_charge[0],.9),"Two occupants do not double the lock rate")
	for craft in g.pilots: craft.p=lock+Vector2(100,0)
	g.advance(.1)
	ck(g.trials.lock_charge[0]==0,"Leaving before completion resets continuous lock")
	g.pilots[0].p=lock;g.pilots[0].hp=0
	g.advance(.9)
	ck(g.trials.lock_charge[0]==0,"Downed pilot cannot lock a signal")
	g.trials.start("relay")
	g.pilots[0].p=lock-Vector2(75,0);g.pilots[0].a=0;g.pilots[0].boost=1.0
	g.advance(150.0/(g.pilots[0].speed*3.25))
	ck(g.trials.lock_charge[0]==0,"Fast traversal is not a hold")
	g.trials.start("relay");g.pilots[0].p=g.ARENA_MIN;g.pilots[0].fog_left=.001
	g.pilots[1].p=g.trials.center()+Vector2(400,400)
	g.advance(.016)
	ck(g.trials.lock_charge[4]==0 and g.trials.penalties==2,"Boundary reset cannot grant lock dwell")
	g.trials.start("relay");g.touch_joystick_enabled=true
	for f in 1802:
		if g.state!="flight": break
		var pilot:Dictionary=g.pilots[0]
		var nearest_lock:Vector2=Vector2.ZERO
		var distance:=INF
		for i in g.trials.LOCKS.size():
			if g.trials.lock_done[i]:continue
			var point:Vector2=g.trials.center()+g.trials.LOCKS[i]
			if pilot.p.distance_squared_to(point)<distance:
				distance=pilot.p.distance_squared_to(point);nearest_lock=point
		var axis:Vector2=Vector2.ZERO if distance<100.0 else Vector2(pilot.p).direction_to(nearest_lock)
		g.touch_sticks[0]={"offset":axis*g.TOUCH_STICK_TRAVEL,"origin":Vector2(100,440),"index":707}
		g.advance(1.0/60.0)
	ck(g.state=="trial_result" and g.trials.result.completed and g.trials.result.count==5 and g.trials.result.points>=500,"Real steering and stationary holds clear the five-signal course")
	ck(g.trials.best("relay")==g.trials.result.points and g.trials.session_last.has("relay_2p") and not g.trials.session_last.has("relay_1p"),"Signal Lock has separate course and crew best")
	var disk:=ConfigFile.new()
	ck(disk.load(g.settings_path)==OK and disk.get_value("flight_trials","relay_2p",0)==g.trials.result.points,"Signal Lock record persists to disk")
	ck(press_button("Retry Signal Lock") and g.trials.lock_done.all(func(v):return not v) and g.trials.lock_charge.all(func(v):return v==0),"Retry clears every charge and lock")
	ck(FS.read(g.settings_path,false)==original and g.archive.profile.totals==totals,"Signal Lock leaves campaign and profile unchanged")
	g.trials.leave();g.hangar();g.selected_mode="Standard";g.launch(1)
	g.trials.start("sweep")
	ck(g.trials.key=="" and g.run_mode=="Standard","Ordinary campaign cannot start a practice trial")
	deck.queue_free()
	await process_frame
	print("FLIGHT TRIALS: ",checks-failed,"/",checks," passed")
	quit(1 if failed else 0)
