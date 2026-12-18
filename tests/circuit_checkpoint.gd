extends SceneTree
## Disk-level checkpoint, record isolation, damaged input and pre-course-format Classic resume.
const Deck=preload("res://FlightDeck.tscn")
const Save=preload("res://scripts/flight_save.gd")
var checks:=0
var failures:=0

func _initialize(): exercise.call_deferred()

func check(ok: bool, why: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func make_game(cfg: String):
	var deck=Deck.instantiate()
	var g=deck.get_node("GameViewport/FlightGame")
	g.settings_path=cfg
	g.polish_nightmare=false
	root.add_child(deck)
	g.set_physics_process(false)
	g.sound=false
	g.music=false
	return g

func discard(g):
	g.get_parent().get_parent().free()

func first_fight(g,course):
	g.selected_mode="Boss Circuit"
	g.selected_circuit=course
	g.launch(1)
	g.advance(.016)

# Fast-forward time, then resolve the same combat and upgrade transitions as a player.
func clear_fight(g):
	for _pass in 20:
		if g.state!="flight": break
		for e in g.swarm: e.hp=0
		g.advance(.016)

func take_upgrade(g):
	if g.state!="upgrade": return
	if g.dock[0].choices.is_empty(): g.next_reward(0)
	else: g.install_module(g.dock[0].choices[0],0)
	g.advance(.016)

func finish_course(g):
	for _i in 8:
		if g.state=="results": return
		take_upgrade(g)
		if g.state=="flight":
			g.age+=2.0
			clear_fight(g)

func raw_save(cfg: String, data: Dictionary):
	var file=FileAccess.open(Save.path_for(cfg,false),FileAccess.WRITE)
	file.store_var(data)
	file.close()

func exercise():
	var base: String="user://course-qa-%d"%OS.get_process_id()
	var cfg:=base+"-new.cfg"
	var legacy_cfg:=base+"-old.cfg"
	var broken_cfg:=base+"-bad.cfg"
	var g=make_game(cfg)
	first_fight(g,0)
	g.age+=3.0
	clear_fight(g)
	check(g.state=="upgrade" and g.circuit_step==1 and g.circuit_splits.size()==1 and g.circuit_fight_start==-1.0,"F1 kill opens upgrade intermission and seals a completed split")
	take_upgrade(g)
	g.age+=1.75
	g.advance(.016)
	check(g.state=="flight" and g.circuit_step==1 and g.circuit_fight_start>=0.0,"F2 is active and owns an in-game start timestamp")
	check(g.save_flight(),"Save during an active circuit fight")
	var original: Dictionary=Save.read(cfg,false)
	if original.is_empty(): check(false,"Reading live checkpoint"); quit(1); return
	var f2_start: float=g.circuit_fight_start
	var f1: Array=g.circuit_splits.duplicate()
	discard(g)
	g=make_game(cfg)
	g.restore_flight(Save.read(cfg,false))
	check(g.circuit_step==1 and g.circuit_splits==f1 and g.circuit_fight_start==f2_start and g.age==original.age,"Cold restart preserves authored course split and in-fight timing without counting offline time")
	g.age+=2.0
	clear_fight(g)
	check(g.state=="upgrade" and g.circuit_splits.size()==2 and is_equal_approx(g.circuit_splits[0],f1[0]) and is_equal_approx(g.circuit_splits[1],g.age-f2_start),"Resumed F2 split exactly reflects campaign time, not the most recent session")
	finish_course(g)
	check(g.state=="results" and g.circuit_splits.size()==4 and not g.archive.profile.get("circuit_bests",{}).is_empty() and g.archive.result_record.get("circuit_record",false),"A genuinely completed four-fight run gets a record after restart")
	var recorded: Dictionary=g.archive.profile.get("circuit_bests",{}).duplicate(true)
	discard(g)
	g=make_game(cfg)
	check(not recorded.is_empty() and g.archive.profile.get("circuit_bests",{})==recorded,"The valid personal best survives a new process-equivalent deck")
	first_fight(g,2)
	check(g.save_flight() and Save.read(cfg,false).get("run_circuit")==2,"A non-Classic course ID survives a real checkpoint, not just the selected menu preset")
	discard(g)
	# Start with the actual Classic fight-2 snapshot; erase exactly the fields absent in pre-4.7.
	var old=original.duplicate(true)
	for key in ["integrity_sha256","run_circuit","circuit_fight_start","circuit_splits"]: old.erase(key)
	raw_save(legacy_cfg,old)
	g=make_game(legacy_cfg)
	var migrated:=Save.read(legacy_cfg,false)
	check(not migrated.is_empty(),"A pre-4.7 mid-fight checkpoint remains valid")
	if migrated.is_empty(): quit(1);return
	g.restore_flight(migrated)
	check(g.run_circuit==0 and g.circuit_splits.is_empty() and g.circuit_fight_start==-1.0,"Legacy Classic does not invent the two unknown clock readings")
	finish_course(g)
	check(g.state=="results" and g.circuit_splits.size()==4 and g.circuit_splits[0]==-1.0 and g.circuit_splits[1]==-1.0,"Legacy player still wins and sees unavailable first/second splits, later fights timed")
	check(g.archive.profile.get("circuit_bests",{}).is_empty() and not g.archive.result_record.get("circuit_record",false) and g.archive.result_record.get("circuit_total",-1.0)==-1.0,"Finishing an incomplete legacy timeline never mints a phantom personal best")
	discard(g)
	for invalid in [[0,1,2,3,4],[-2],[NAN],[INF],[-INF],["24.3"],[true],{}]:
		old.circuit_splits=invalid
		raw_save(broken_cfg,old)
		check(Save.read(broken_cfg,false).is_empty(),"Reject malformed split series")
	old.circuit_splits=[-1.0,1.0]
	for invalid in [-1,3,true,"0"]:
		old.run_circuit=invalid
		raw_save(broken_cfg,old)
		check(Save.read(broken_cfg,false).is_empty(),"Reject invalid Boss Circuit course ID")
	old.run_circuit=1
	for invalid in [NAN,INF,-0.25,false]:
		old.circuit_fight_start=invalid
		raw_save(broken_cfg,old)
		check(Save.read(broken_cfg,false).is_empty(),"Reject malformed fight-clock timestamp")
	old.circuit_fight_start=-1.0
	raw_save(broken_cfg,old)
	check(not Save.read(broken_cfg,false).is_empty(),"A partly known legacy timeline remains saveable")
	for file in [cfg,legacy_cfg,broken_cfg]:
		Save.remove(file,false)
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	print("Boss Circuit checkpoint: %s (%d checks, %d failures)"%["PASS" if failures==0 else "FAIL",checks,failures])
	quit(1 if failures else 0)
