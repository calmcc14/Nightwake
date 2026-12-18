extends SceneTree
## Entry-point integration. No debug spawn switch or live user save is required.
const DECK := preload("res://FlightDeck.tscn")
const Event := preload("res://scripts/chicken_encounter.gd")
var errors:=0

func _initialize():
	call_deferred("run")

func check(ok:bool, label:String):
	if not ok:
		errors+=1
		push_error(label)

func seek(g,seed_value:int):
	g.run_seed=seed_value
	g.age=150.0
	g.next_dock=180
	g.active_round=5
	g.swarm.clear()
	g.encountered.erase("chicken")
	g.begin_round()
	return Event.find(g)

func run():
	var display=DECK.instantiate()
	var g=display.get_node("GameViewport/FlightGame")
	g.settings_path="user://chicken-%s.cfg"%OS.get_process_id()
	root.add_child(display)
	g.set_physics_process(false)
	g.music=false
	g.sound=false
	g.launch(2)
	var yes:=0
	var no:=0
	while not Event.qualifies(yes): yes+=1
	while Event.qualifies(no): no+=1
	check(Event.qualifies(yes) and not Event.qualifies(no),"Seeded trigger repeatability")
	var rolled:=0
	for i in 10000:
		if Event.qualifies(i): rolled+=1
	check(rolled>=65 and rolled<=140,"Rate sanity: %d/10000"%rolled)
	var miss: Dictionary=seek(g,no)
	check(miss.is_empty(),"Normal wave remains unchanged on miss")
	for mode in ["Test Range","Boss Circuit","Seeded Flight","Route Map","Endless Wake"]:
		g.run_mode=mode
		check(not Event.offer(g,6),"No secret in "+mode)
	g.run_mode="Standard"
	check(not Event.offer(g,5),"Only wave six rolls")
	var e: Dictionary=seek(g,yes)
	check(not e.is_empty() and e.phase==0 and not e.accepted,"Natural invite through begin_round")
	if e.is_empty():
		quit(1)
		return
	var start_age:float=g.age
	var base_score:int=g.score
	var wallet:int=g.pilots[0].wallet
	var initial_pos:Vector2=g.pilots[0].p
	var rng_state:int=e.cargo_hold.rng
	var base_hp:float=g.pilots[0].hp
	g.hit_target(e,999999,.1)
	check(e.hp==e.maxhp,"Invitation not activated by autofire")
	g.advance(7.01)
	check(g.swarm.is_empty() and g.age==start_age and g.rng.state==rng_state and g.pilots[0].p==initial_pos and g.score==base_score,"Ignored signal resumes exact campaign")
	g.begin_round()
	check(not Event.offer(g,6),"No repeat roll in resumed wave")
	e=seek(g,yes)
	g.request_flight_action(1,"ping")
	check(not e.accepted,"Wingmate cannot accept for pilot one")
	g.request_flight_action(0,"ping")
	check(e.accepted and e.phase==0,"Host Ping accepts")
	g.advance(2.7)
	check(e.phase==0 and e.hp==e.maxhp,"A few seconds of anticipation")
	g.advance(.31)
	check(e.phase==1 and e.hp<e.maxhp,"First shot lands and opens phase one")
	g.hit_target(e,999999,.1)
	check(e.hp>e.maxhp*.9,"Cannot skip the first windup")
	var seen:={}
	for n in range(1,13):
		check(e.phase==n,"All twelve phases entered in order: "+str(n))
		for step in 130:
			for q in g.pilots: q.shield=3
			g.advance(1.0/60)
			for h in e.hazards: seen[h.kind]=true
		if n==3:
			g.save_flight()
			var loaded:Dictionary=g.FlightSave.read(g.settings_path,false)
			check(loaded.swarm[0].phase==3 and loaded.swarm[0].cargo_hold.age==start_age,"Mid-fight save carries live phase and return snapshot")
			g.restore_flight(loaded)
			e=Event.find(g)
			check(e.phase==3 and e.accepted and g.stage_sites.is_empty(),"Checkpoint resumes side arena")
		g.hit_target(e,999999,.1)
		check(e.phase==n+1,"One oversized shot advances exactly one phase")
	check(seen.has_all(["egg","scratch","mine","beam","fuse","ring"]),"All hazard classes exercised")
	check(e.phase==13 and not e.hazards.size(),"Final cry precedes explosion")
	g.advance(.45)
	check(not Event.find(g).is_empty(),"Final cry is not cut short")
	g.advance(1.26)
	check(Event.find(g).is_empty() and g.age==start_age and g.pilots[0].p==initial_pos and g.pilots[0].hp==base_hp,"Victory returns the original crew and clock")
	check(g.pilots[0].wallet==wallet+12 and g.score==base_score+750 and not g.boss_arrived,"Bonus paid without Warden or campaign completion")
	Event.leave(g,e,true)
	check(g.pilots[0].wallet==wallet+12 and g.score==base_score+750,"Stale callback cannot duplicate a reward")
	e=seek(g,yes)
	g.show_pause()
	g.chicken_menu_action(true)
	check(e.accepted and g.state=="flight","Menu can opt in without Ping")
	g.advance(3.01)
	var first:Dictionary=g.pilots[0]
	first.shield=0
	var before:float=first.hp
	var scratch=Event.add(e,"scratch",first.p-Vector2(80,0),0,0,1.23,1.0,0,160,9)
	Event.hazard_tick(g,e,.98)
	check(first.hp==before,"Scratch waits a full second")
	Event.hazard_tick(g,e,.03)
	check(first.hp<before,"Scratch damages only after its tell")
	g.show_pause()
	g.chicken_menu_action(false)
	check(Event.find(g).is_empty() and g.state=="flight" and g.pilots[0].hp==base_hp,"Pause withdrawal restores hull; no extra reward")
	e=seek(g,yes)
	Event.accept(g,e)
	g.advance(3.01)
	for q in g.pilots: q.hp=0
	g.advance(.01)
	check(Event.find(g).is_empty() and g.pilots[0].hp==base_hp and g.state=="flight" and g.score==base_score+750,"Bonus defeat is not campaign defeat")
	g.FlightSave.remove(g.settings_path,false)
	DirAccess.remove_absolute(g.settings_path)
	display.queue_free()
	print("Chicken integration: ",errors," failures; qualifying seeds ",rolled,"/10000")
	quit(1 if errors else 0)
