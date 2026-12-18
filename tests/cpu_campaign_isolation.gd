extends SceneTree
## Actual FlightDeck -> Versus -> hangar twice on the same saved campaign, isolated device.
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
func game_signature(r)->Array:
	var out:Array=[r.winner,r.rounds_played,r.ties,r.wins.duplicate(),r.elapsed,r.remaining]
	for q in r.pilots:
		out.append([q.p,q.hp if q.has("hp") else q.hull,q.score,q.tier,q.dashes,q.intercepts,q.enemies.duplicate(true),q.shots.duplicate(true),q.rng.state])
	return out
func run():
	var cfg="user://cpu-isolation-%d.cfg"%OS.get_process_id()
	var initial=enter(cfg)
	initial.archive.track_goal("First sparks")
	initial.launch(2)
	initial.kills=7;initial.score=123;initial.pilots[0].wallet=59
	check(initial.save_flight(),"A real resumable two-pilot campaign exists before Versus")
	var path=Save.path_for(cfg,false)
	var run_before=FileAccess.get_file_as_bytes(path)
	var config_before=FileAccess.get_file_as_bytes(cfg)
	var bank:Dictionary=initial.archive.profile.duplicate(true)
	var pb:int=initial.best
	check(run_before.size()>0 and config_before.size()>0,"Baseline is a real checkpoint and settings file")
	initial.get_parent().get_parent().free()
	for cpu in [1,2]:
		var normal:Array=[]
		for reduce in [false,true]:
			var g=enter(cfg)
			g.reduced_motion=reduce
			g.launch_versus()
			var r=g.ui.get_node("ScoreRace");r.set_physics_process(false)
			check(r.mode=="setup" and r.reduced_motion==reduce,"Real Versus inherits the accessibility setting")
			for n in cpu:r.setup_action(4)
			r.adjust_rule(0,-1);r.adjust_rule(1,1);r.adjust_rule(1,1);r.setup_action(3)
			check(r.opponent==cpu and r.countdown==3 and r.remaining==30 and r.arena_index==2,"Player-selected 30s Relay Ring and CPU are respected")
			r.touches[0]={"origin":Vector2.ZERO,"now":Vector2.RIGHT};r.aim_touches[0]={"now":Vector2.ONE};r.dash_requested[0]=true
			r.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			r._physics_process(0.75)
			check(r.mode=="paused" and r.countdown==3 and r.touches.is_empty() and r.aim_touches.is_empty() and not r.dash_requested[0],"Mobile pause without a focus signal clears inputs and freezes countdown")
			r.notification(Node.NOTIFICATION_APPLICATION_RESUMED);r.menu_action(1)
			r.integrate(3.0,[Vector2.ZERO,Vector2.ZERO],[Vector2.UP,Vector2.UP],[false,false])
			for n in 1800:
				if n==900:
					var before=game_signature(r)
					r.notification(Node.NOTIFICATION_APPLICATION_PAUSED);r._physics_process(8.0)
					check(r.mode=="paused" and game_signature(r)==before,"Mid-race app pause does not advance score, CPU clock or either arena RNG")
					r.menu_action(1)
				var dx=1.0 if (n%240)<120 else -1.0
				r.integrate(1.0/60.0,[Vector2(dx,.20),Vector2.ZERO],[Vector2.UP,Vector2.ZERO],[n%121==0,false])
			r.integrate(.05,[Vector2.ZERO,Vector2.ZERO],[Vector2.UP,Vector2.ZERO],[false,false])
			check(r.mode=="results" and r.rounds_played==1 and r.pilots[1].score>0 and r.pilots[1].dashes>0,"Rival actually played, scored, dashed and finished exactly once")
			if reduce: check(game_signature(r)==normal,"Reduced motion yields identical scores, ship and enemy states, elapsed time, and RNG state for CPU "+str(cpu))
			else: normal=game_signature(r)
			r.menu_action(0)
			check(g.state=="hangar" and g.archive.profile==bank and g.best==pb and g.archive.tracked_goal()=="First sparks","Completing CPU Versus changes neither progress, achievements, tracker nor personal best")
			check(FileAccess.get_file_as_bytes(path)==run_before and FileAccess.get_file_as_bytes(cfg)==config_before,"Campaign save and device settings survive the match byte for byte")
			g.get_parent().get_parent().free()
	var recovered=enter(cfg)
	recovered.restore_flight(Save.read(cfg,false))
	check(recovered.state=="flight" and recovered.kills==7 and recovered.pilots[0].wallet==59 and recovered.pilots.size()==2,"Actual existing campaign resumes after four CPU matches")
	recovered.get_parent().get_parent().free();Save.remove(cfg,false)
	print("CPU Versus campaign isolation: %s (%d checks, %d failures)"%["PASS" if fails==0 else "FAIL",cases,fails]);quit(1 if fails else 0)
