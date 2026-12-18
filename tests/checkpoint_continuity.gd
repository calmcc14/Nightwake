extends SceneTree
## Checkpoint continuity through live contract hits and unrelated Versus sessions.
const Save = preload("res://scripts/flight_save.gd")
var failures := 0
var checks := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, message: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run():
	var cfg := "user://continuity-qa-%d.cfg" % OS.get_process_id()
	var deck = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	var game = deck.get_node("GameViewport/FlightGame")
	game.settings_path = cfg
	game.polish_nightmare = false
	root.add_child(deck)
	game.set_physics_process(false)
	game.launch(2)
	game.swarm.clear()
	game.ore_deposits.clear()
	game.rounds.clear()
	game.age=6.0
	game.contract={"kind":"antenna","progress":0.0,"goal":1.0,"done":false,"failed":false}
	var site: Vector2 = game.pilots[0].p
	game.contract_director.configure("antenna",site)
	var antenna: Dictionary = game.contract.objects[0]
	var pos: Vector2 = antenna.p
	game.rounds.append({"p":pos,"v":Vector2.RIGHT,"left":1.2,"power":1.0,"pierce":3,"color":Color.WHITE,"hit":[]})
	game.move_ammo(0.016)
	check(antenna.hp==8 and game.rounds.size()==1 and is_same(game.rounds[0].hit[0],antenna),"fixture: piercing round hits antenna once and stays in flight")
	check(game.save_flight(),"save mid-projectile")
	game.move_ammo(0.016)
	check(antenna.hp==8,"uninterrupted shot does not hit an antenna twice")
	var saved := Save.read(cfg,false)
	check(not saved.is_empty(),"read live checkpoint with contract target")
	if not saved.is_empty():
		game.restore_flight(saved)
		game.set_physics_process(false)
		var restored: Dictionary = game.contract.objects[0]
		check(game.rounds[0].hit.size()==1 and is_same(game.rounds[0].hit[0],restored),"reattach hit reference to the restored live objective, not a copied Dictionary")
		game.move_ammo(0.016)
		check(restored.hp==8,"resumed shot does not damage antenna a second time")
		# Collocated lookalikes are distinct objects, and removed targets are not rebound.
		var ore_a: Dictionary={"p":pos,"hp":3,"maxhp":3,"r":12,"flash":0.0,"cut":[0,0,0,0]}
		var ore_b: Dictionary=ore_a.duplicate(true)
		game.ore_deposits.assign([ore_a,ore_b])
		game.missiles=[{"p":pos,"dir":Vector2.RIGHT,"life":3,"rank":1,"color":Color.WHITE,"target":ore_b},{"p":pos,"dir":Vector2.RIGHT,"life":3,"rank":1,"color":Color.WHITE,"target":ore_a.duplicate(true)}]
		game.rounds[0].hit.append(ore_a)
		game.rounds[0].hit.append(ore_b)
		check(game.save_flight(),"save overlapping ore and an orphaned target")
		game.restore_flight(Save.read(cfg,false))
		game.set_physics_process(false)
		check(is_same(game.missiles[0].target,game.ore_deposits[1]) and not is_same(game.missiles[0].target,game.ore_deposits[0]),"same-position, equal-stat ores do not swap identities")
		check(game.missiles[1].target.hp==0 and game.rounds[0].hit.size()==3,"detached target remains invalid; piercing preserves enemy/ore/contract contacts")
		var before := FileAccess.get_file_as_bytes(Save.path_for(cfg,false))
		var best_before = game.best
		game.hangar()
		game.launch_versus()
		check(game.state=="versus" and not game.save_flight(), "Versus cannot replace the campaign checkpoint")
		var race = game.ui.get_node_or_null("ScoreRace")
		if race:
			race.set_physics_process(false)
			check(race.mode=="setup","Versus opens the preflight rules instead of entering campaign")
			race.adjust_rule(0,-1)
			race.adjust_rule(1,1)
			race.setup_action(3)
			check(race.remaining==30.0 and race.mode=="countdown","30-second Crosswind round has its own clock")
			race.integrate(3.01,[Vector2.ZERO,Vector2.ZERO],[Vector2.ZERO,Vector2.ZERO],[false,false])
			race.pilots[0].score=123
			race.remaining=0.01
			race.integrate(0.02,[Vector2.ZERO,Vector2.ZERO],[Vector2.ZERO,Vector2.ZERO],[false,false])
			check(race.mode=="results" and race.wins[0]==1,"Versus victory is local to the series")
			race.return_requested.emit()
		check(game.state=="menu" or game.state=="hangar","Versus exits to hangar")
		check(before==FileAccess.get_file_as_bytes(Save.path_for(cfg,false)) and best_before==game.best,"entering and leaving Versus preserves campaign and personal best")
		# Suspend inside the secret encounter, reload, finish, and inspect identity again.
		game.restore_flight(Save.read(cfg,false))
		game.set_physics_process(false)
		var chicken=load("res://scripts/chicken_encounter.gd")
		for seed_value in 10000:
			if chicken.qualifies(seed_value):
				game.run_seed=seed_value
				break
		var payout: int=game.pilots[0].wallet
		var entry_score: int=game.score
		check(chicken.offer(game,chicken.ROUND),"optional encounter found from a real seeded campaign")
		var boss: Dictionary=chicken.find(game)
		if not boss.is_empty():
			chicken.accept(game,boss)
			chicken.phase(game,boss,4)
			check(game.save_flight(),"campaign captures an active optional boss without discarding the suspended flight")
			game.restore_flight(Save.read(cfg,false))
			game.set_physics_process(false)
			boss=chicken.find(game)
			check(boss.get("phase")==4,"checkpoint resumes the same boss phase")
			chicken.leave(game,boss,true)
			check(game.pilots[0].wallet==payout+chicken.AWARD and game.score==entry_score+750,"winning after reload pays once")
			check(is_same(game.missiles[0].target,game.ore_deposits[1]) and game.rounds[0].hit.any(func(o):return is_same(o,game.contract.objects[0])),"return from suspended boss restores real campaign target identities")
			game.restore_flight(Save.read(cfg,false))
			game.set_physics_process(false)
			check(chicken.find(game).is_empty() and game.pilots[0].wallet==payout+chicken.AWARD and not chicken.offer(game,chicken.ROUND),"post-win reload stays in the original flight; the same reward cannot repeat")
		var active = Save.read(cfg,false)
		active.erase("integrity_sha256")
		active["return_blades"]=[{"pilot":9}]
		var invalid=FileAccess.open(Save.path_for(cfg,false),FileAccess.WRITE)
		invalid.store_var(active)
		invalid.close()
		check(Save._read_one(Save.path_for(cfg,false),false).is_empty(),"out-of-range return-blade seat cannot crash resume")
		active["return_blades"]=[]
		active.rounds[0]["contract_hits"]=[8888]
		invalid=FileAccess.open(Save.path_for(cfg,false),FileAccess.WRITE)
		invalid.store_var(active)
		invalid.close()
		check(Save._read_one(Save.path_for(cfg,false),false).is_empty(),"invalid contract reference cannot reach gameplay")
	Save.remove(cfg,false)
	if FileAccess.file_exists(cfg): DirAccess.remove_absolute(cfg)
	await process_frame
	root.remove_child(deck)
	deck.free()
	print("Checkpoint continuity: %d/%d checks passed" % [checks-failures,checks])
	quit(1 if failures else 0)
