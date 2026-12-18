extends SceneTree
## Trial PBs are isolated by course and player count; the saved campaign never belongs to training.
const Deck=preload("res://FlightDeck.tscn")
const Save=preload("res://scripts/flight_save.gd")
var checks:=0
var failures:=0
func _initialize():go.call_deferred()
func ck(ok:bool,msg:String):
	checks+=1
	if not ok:failures+=1;push_error(msg)
func load_game(cfg:String):
	var d=Deck.instantiate();var g=d.get_node("GameViewport/FlightGame")
	g.settings_path=cfg;g.online.profile_path=cfg+".network"
	root.add_child(d);g.set_physics_process(false);g.sound=false;g.music=false
	return g
func close_game(g):g.get_parent().get_parent().free()
func range_launch(g,n:int):
	g.selected_mode="Test Range";g.launch(n)
func disk_except_trials(cfg:String)->Dictionary:
	var disk=ConfigFile.new();disk.load(cfg)
	var values:Dictionary={}
	for section in disk.get_sections():
		if section=="flight_trials":continue
		values[section]={}
		for k in disk.get_section_keys(section):values[section][k]=disk.get_value(section,k)
	return values
func go():
	var cfg="user://trials-qa-%d.cfg"%OS.get_process_id()
	var g=load_game(cfg)
	g.archive.track_goal("First sparks");g.launch(2)
	g.pilots[0].wallet=41;g.pilots[1].wallet=63;g.kills=7;g.score=436
	ck(g.save_flight(),"Real multiplayer campaign saved before any practice")
	var path=Save.path_for(cfg,false);var campaign=FileAccess.get_file_as_bytes(path)
	ck(campaign.size()>0,"Nonempty genuine persisted campaign baseline")
	g.hangar()
	var bank:Dictionary=g.archive.profile.duplicate(true)
	var pb:int=g.best
	range_launch(g,1)
	var start_settings:Dictionary=disk_except_trials(cfg)
	g.trials.start("not-a-course")
	ck(g.trials.key=="" and g.state=="flight","Unknown trials leave free practice undisturbed")
	g.trials.start("sweep")
	ck(g.trials.key=="sweep" and g.trials.best("sweep")==0 and g.swarm.size()==3,"New solo sweep starts with three real targets and no record")
	for i in 3:
		g.hit_target(g.swarm[0],3.0,.15);g.resolve_hits()
	ck(g.trials.hits==3 and g.trials.result.is_empty() and g.trials.best("sweep")==0,"Destroying targets does not prematurely bank a best")
	g._physics_process(.125)
	g.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var clock:float=g.trials.elapsed
	g._physics_process(2)
	ck(g.state=="pause" and g.trials.elapsed==clock and FileAccess.get_file_as_bytes(path)==campaign,"Mobile pause-only freezes trial timer without overwriting the real flight")
	g.notification(Node.NOTIFICATION_APPLICATION_RESUMED);g.resume()
	g.trials.before(30);g.trials.after()
	ck(g.state=="trial_result" and g.trials.result.points==300 and g.trials.result.record and g.trials.best("sweep")==300,"Actual damaging hits and expiry earn precisely one completed sweep PB")
	var file_at_record=FileAccess.get_file_as_bytes(cfg)
	g.trials.finish();g.trials.show_result()
	ck(FileAccess.get_file_as_bytes(cfg)==file_at_record and g.trials.result.get("previous",-1)==0,"Reopening an awarded result does not rewrite a previous record or its receipt")
	g.trials.start("sweep");g.trials.before(30);g.trials.after()
	ck(g.trials.result.points==0 and not g.trials.result.record and g.trials.result.previous==300 and FileAccess.get_file_as_bytes(cfg)==file_at_record,"A worse retry does not replace an existing PB or write settings")
	var blocker=ProjectSettings.globalize_path(cfg+".trial-pending")
	DirAccess.make_dir_absolute(blocker)
	g.trials.start("sweep")
	for i in 4:
		g.hit_target(g.swarm[0],3.0,.15);g.resolve_hits()
	g.trials.before(30);g.trials.after()
	ck(g.trials.result.points==400 and g.trials.result.get("save_failed",false) and not g.trials.result.record and g.trials.best("sweep")==300 and FileAccess.get_file_as_bytes(cfg)==file_at_record,"A failed best-score save cannot claim a record or harm the real shared config")
	DirAccess.remove_absolute(blocker)
	g.trials.leave()
	ck(g.trials.key=="" and g.state=="flight" and g.swarm.size()==3 and g.trials.result.is_empty(),"Free practice fully clears the timed challenge")
	ck(g.archive.profile==bank and g.best==pb and disk_except_trials(cfg)==start_settings and FileAccess.get_file_as_bytes(path)==campaign,"Only trial PBs changed; campaign cash, achievements, active pin, best, and saved flight stayed untouched")
	close_game(g);g=load_game(cfg)
	range_launch(g,1)
	ck(g.trials.best("sweep")==300 and g.trials.best("slalom")==0,"Solo sweep best survives cold restart and cannot leak into Slalom")
	g.hangar();range_launch(g,2)
	ck(g.trials.best("sweep")==0 and g.trials.best("slalom")==0,"Solo PB does not count as a co-op PB")
	g.trials.start("slalom")
	var markers:Array=g.contract.objects
	g.pilots[1].p=markers[2].p;g.trials.after()
	ck(g.trials.next_gate==0,"P2 cannot claim a later slalom gate early")
	for i in 10:
		g.trials.before(.5);g.pilots[i%2].p=markers[i].p;g.trials.after()
	ck(g.state=="trial_result" and g.trials.result.points==1250 and g.trials.result.completed and g.trials.result.count==10,"Both couch pilots share the ordered gates and receive an exact time-based team score")
	g.trials.leave();g.hangar();range_launch(g,3)
	ck(g.trials.best("slalom")==0 and g.trials.best("sweep")==0,"P3 count cannot inherit a two-pilot record")
	close_game(g);g=load_game(cfg)
	range_launch(g,2)
	ck(g.trials.best("slalom")==1250 and g.trials.best("sweep")==0,"A cold restart correctly loads only the earned two-pilot course record")
	g.trials.start("slalom");g.trials.before(.5)
	ck(g.trials.key=="slalom" and g.trials.result.is_empty(),"An active unfinished practice session is abandoned before loading a real campaign")
	g.hangar();g.restore_flight(Save.read(cfg,false))
	ck(g.trials.key=="" and g.trials.result.is_empty() and g.trials.baseline.is_empty(),"Resuming an existing real campaign clears abandoned trial state and prevents a ghost challenge HUD")
	ck(g.pilots[0].wallet==41 and g.pilots[1].wallet==63 and g.kills==7 and g.score==436 and g.run_mode=="Standard" and g.archive.profile==bank,"Original two-pilot campaign resumes with exact wallets, score, kills, progress and pilot count")
	g.trials.start("sweep")
	ck(g.trials.key=="" and g.state=="flight" and g.run_mode=="Standard","Trial API cannot activate in the resumed campaign")
	close_game(g);Save.remove(cfg,false)
	print("Flight Trials persistence: %s (%d checks, %d failures)"%["PASS" if failures==0 else "FAIL",checks,failures]);quit(1 if failures else 0)
