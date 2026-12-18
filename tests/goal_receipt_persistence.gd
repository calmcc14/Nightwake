extends SceneTree
## Isolated library, real pause/finish flows. Preview cannot bank awards or silently reset a goal.
const Deck=preload("res://FlightDeck.tscn")
const Save=preload("res://scripts/flight_save.gd")
var cases:=0
var fails:=0
func _initialize(): run.call_deferred()
func check(ok:bool,msg:String):
	cases+=1
	if not ok:
		fails+=1;push_error(msg)
func enter(cfg:String):
	var d=Deck.instantiate();var g=d.get_node("GameViewport/FlightGame")
	g.settings_path=cfg;g.online.profile_path=cfg+".network"
	root.add_child(d);g.set_physics_process(false);g.sound=false;g.music=false
	return g
func close(g): g.get_parent().get_parent().free()
func projected(g,name:String,bank:int,planned:int):
	g.archive.track_goal(name)
	var data:Dictionary=g.archive.goal_progress()
	check(data.get("banked")==bank and data.get("projected")==planned,"%s shows banked %d / projected %d, got %s"%[name,bank,planned,data])
func run():
	var cfg="user://goal-qa-%d.cfg"%OS.get_process_id()
	var g=enter(cfg)
	g.archive.profile.totals={"kills":7,"score":1000,"chain":4,"wave":1,"crystals":30}
	g.archive.commit()
	check(g.archive.track_goal("First sparks") and not g.archive.track_goal("no such achievement") and g.archive.tracked_goal()=="First sparks","Unknown goal cannot replace a legitimate tracking choice")
	close(g);g=enter(cfg)
	check(g.archive.tracked_goal()=="First sparks","Tracking choice survives a genuinely fresh scene from serialized settings")
	g.launch(2)
	g.kills=2;g.score=419;g.best_chain=2;g.pilots[0].collection_stats={"crystals":3};g.pilots[1].collection_stats={"crystals":5}
	g.age=89;g.wave_delay=30;g.active_round=7
	g.pause_run()
	var profile_before:Dictionary=g.archive.profile.duplicate(true)
	var file_before=FileAccess.get_file_as_bytes(cfg)
	for i in 4:
		var preview:Dictionary=g.archive.goal_progress()
		check(preview.get("banked")==7 and preview.get("projected")==9 and g.state=="pause","Pause projects unbanked kills without changing state")
	check(g.archive.profile==profile_before and FileAccess.get_file_as_bytes(cfg)==file_before and not g.archive.has_unlock("pet","Emberling"),"Repeated preview is byte-for-byte read only and does not grant the pet")
	projected(g,"Bright fuse",1000,1000)
	g.score=1230;projected(g,"Bright fuse",1000,1230)
	projected(g,"Quick draw",4,4)
	projected(g,"Long look",1,1)
	g.age=91;projected(g,"Long look",1,2)
	projected(g,"Shiny things",30,38)
	projected(g,"Into the oven",0,0)
	projected(g,"Scratched paint",0,0)
	g.archive.track_goal("First sparks")
	g.kills=4;g.score=1500;g.contracts_cleared=3;g.best_chain=6
	g.pilots[1].collection_stats.crystals=16
	var p:Dictionary=g.archive.goal_progress()
	check(p.get("banked")==7 and p.get("projected")>=10 and not g.archive.has_unlock("pet","Emberling"),"Reaching threshold in-flight remains a prediction, not a saved award")
	g.finish(false)
	var rows:Array=g.archive.result_record.get("reward_receipt",[]).duplicate(true)
	var earned:Array=[]
	for row in rows: earned.append(row.get("achievement",""))
	check(earned.has("First sparks") and earned.has("Bright fuse") and earned.has("Scratched paint") and earned.has("Shiny things") and earned.has("Cold front") and earned.size()>=5,"Full loss-flight receipt contains pet, hull and map rewards together")
	check(rows==g.archive.new_reward_rows and g.archive.tracked_goal()=="" and g.archive.has_unlock("pet","Emberling") and g.archive.has_unlock("hull","Firefly"),"Banking actually grants rewards and clears the completed tracker")
	var banked:Dictionary=g.archive.profile.totals.duplicate(true)
	var paid:Dictionary=g.archive.profile.unlocks.duplicate(true)
	var log_size:int=g.archive.profile.log.size()
	for i in 3:
		g.archive.show_receipt(0)
		g.show_results()
		g.finish(false)
	check(g.archive.profile.totals==banked and g.archive.profile.unlocks==paid and g.archive.profile.log.size()==log_size and g.archive.result_record.reward_receipt==rows,"Opening the whole receipt and results repeatedly cannot double issue totals, grants or log rows")
	check(not g.archive.track_goal("First sparks") and g.archive.tracked_goal()=="","Already-owned reward cannot be tracked again")
	close(g);g=enter(cfg)
	check(g.archive.tracked_goal()=="" and g.archive.profile.totals==banked and g.archive.profile.log.front().get("reward_receipt",[])==rows,"Reopening the game preserves completed tracking state, full receipt, and banked counts")
	g.archive.track_goal("Warden hunter")
	g.selected_mode="Test Range";g.launch(1);g.kills=200;g.score=10000;g.age=89;g.pause_run()
	var practice:Dictionary=g.archive.goal_progress()
	check(not practice.get("eligible",false) and practice.get("projected",0)==practice.get("banked",0),"Test Range cannot predict progress toward a tracked win")
	g.finish(false)
	check(g.archive.profile.totals==banked and g.archive.profile.log.size()==log_size and g.archive.tracked_goal()=="Warden hunter","Test Range cannot bank achievements, clear the tracker or append a new flight receipt")
	check(g.archive.track_goal("") and g.archive.tracked_goal()=="","Player can explicitly clear a tracked goal")
	close(g);g=enter(cfg)
	check(g.archive.tracked_goal()=="","Manual clearing survives restarting the game")
	close(g)

	for stale in ["retired achievement ID","First sparks",{"future_format":1},null]:
		var disk=ConfigFile.new()
		disk.load(cfg)
		var archived:Dictionary=disk.get_value("archive","pilot",{})
		if stale==null: archived.erase("tracked_goal")
		else: archived.tracked_goal=stale
		disk.set_value("archive","pilot",archived);disk.save(cfg)
		g=enter(cfg)
		check(g.archive.tracked_goal()=="" and g.archive.goal_progress().is_empty() and g.archive.profile.totals==banked,"Archived unknown, earned, wrong-typed and absent tracker fields fail softly without losing banked progress")
		close(g)
	Save.remove(cfg,false)
	print("Goal/receipt persistence: %s (%d checks, %d failures)"%["PASS" if fails==0 else "FAIL",cases,fails]);quit(1 if fails else 0)
