extends SceneTree
## Informational headless CPU/I/O probe; this does not measure battery life or GPU FPS.
const Save = preload("res://scripts/flight_save.gd")
func _initialize(): run.call_deferred()

func run():
	var cfg := "user://save-bench-%d.cfg"%OS.get_process_id()
	var deck = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	var game = deck.get_node("GameViewport/FlightGame")
	game.settings_path=cfg
	game.polish_nightmare=false
	root.add_child(deck)
	game.set_physics_process(false)
	game.launch(4)
	game.age=10.0
	game.swarm.clear()
	game.rounds.clear()
	game.missiles.clear()
	var output := []
	for n in [16,128,256]:
		game.swarm.clear()
		game.rounds.clear()
		game.missiles.clear()
		for i in n:
			game.swarm.append({"p":Vector2(i%32*23,i/32*29),"hp":8.0,"r":7.0,"kind":"raider"})
		for i in n*2:
			var hits := []
			for k in 4: hits.append(game.swarm[(i*7+k*23)%n])
			game.rounds.append({"p":Vector2(300,300),"v":Vector2(500,0),"hit":hits,"left":1.0,"power":1,"pierce":3,"color":Color.WHITE})
		for i in maxi(1,n/4): game.missiles.append({"p":Vector2(300,300),"dir":Vector2.RIGHT,"life":1,"rank":1,"target":game.swarm[(i*11)%n]})
		var samples := []
		for j in 6:
			var started := Time.get_ticks_usec()
			if not game.save_flight(): push_error("write failed"); quit(1); return
			var elapsed := Time.get_ticks_usec()-started
			if j>0: samples.append(elapsed)
		samples.sort()
		var data := Save.read(cfg,false)
		if data.rounds.size()!=n*2: push_error("measured checkpoint not readable"); quit(1); return
		output.append({"targets":n,"rails":n*2,"missiles":game.missiles.size(),"median_us":samples[2],"max_us":samples[4]})
	print("Checkpoint CPU/I/O (fixed synthetic loads; microseconds): ",JSON.stringify(output))
	Save.remove(cfg,false)
	if FileAccess.file_exists(cfg): DirAccess.remove_absolute(cfg)
	root.remove_child(deck)
	deck.free()
	quit()
