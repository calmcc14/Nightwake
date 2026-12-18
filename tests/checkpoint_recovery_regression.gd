extends SceneTree
## Real FlightDeck save/recovery regression; all files belong to a throwaway profile.
const Save = preload("res://scripts/flight_save.gd")
var failures := 0
var checks := 0

func _initialize():
	call_deferred("run")

func verify(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func bytes_at(path: String, data: PackedByteArray):
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(data)
	file.close()

func legacy_at(path: String, data: Dictionary):
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_var(data)
	file.close()

func run():
	var cfg := "user://recovery-qa-%s.cfg" % OS.get_process_id()
	var checkpoint := Save.path_for(cfg, false)
	var linked := Save.path_for(cfg, true)
	var deck = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	var game = deck.get_node("GameViewport/FlightGame")
	game.settings_path = cfg
	game.polish_nightmare = false
	root.add_child(deck)
	game.set_physics_process(false)
	game.launch(2)
	game.score = 200
	game.age = 5
	game.pilots[1].wallet = 19
	verify(game.save_flight(), "save co-op checkpoint")
	var v3 := Save.read(cfg, false)
	verify(v3.get("score") == 200, "newest checkpoint wins")
	if v3.is_empty():
		quit(1)
		return
	game.score = 300
	game.age = 10
	game.pilots[1].wallet = 29
	verify(game.save_flight(), "rotate checkpoint")
	verify(Save._read_one(checkpoint+".bak",false).get("score")==200, "Windows rotation replaces an already-existing backup with the previous score")
	var complete := FileAccess.get_file_as_bytes(checkpoint)
	var damaged := complete.duplicate()
	damaged[damaged.size() / 2] ^= 0x10
	bytes_at(checkpoint, damaged)
	verify(Save.read(cfg,false).get("score")==200, "bit damage falls back to previous flight snapshot")
	# A recovery read never destroys files; a subsequent good write can still repair it.
	game.hangar()
	var resume_buttons = game.buttons.filter(func(b): return b.text == "Resume flight")
	verify(resume_buttons.size() == 1, "hangar offers recovered run")
	if not resume_buttons.is_empty(): resume_buttons[0].pressed.emit()
	verify(game.state == "flight" and game.pilots.size() == 2 and game.pilots[1].wallet == 19 and game.score == 200, "resume through the actual hangar action")
	verify(game.save_flight(), "save successfully after recovering")
	bytes_at(checkpoint, complete.slice(0,3))
	verify(Save.read(cfg,false).get("score")==200, "saving after recovery kept healthy backup")
	bytes_at(checkpoint, complete.slice(0,-32))
	verify(Save.read(cfg,false).get("score")==200, "missing checksum trailer rejected")
	DirAccess.remove_absolute(checkpoint)
	verify(Save.read(cfg,false).get("score")==200, "interrupted rename still recovers")
	bytes_at(checkpoint+".tmp", complete)
	verify(Save.read(cfg,false).get("score")==200, "a fully staged but unpromoted save cannot eclipse the last committed backup")
	# Simulate failure promoting .tmp: OS sees a nonempty directory at the
	# primary destination. No permission changes or interference with real saves.
	var conflict := DirAccess.make_dir_absolute(checkpoint)
	verify(conflict==OK, "created QA-only obstruction")
	if conflict==OK:
		bytes_at(checkpoint+"/obstruction",PackedByteArray([1]))
		verify(not game.save_flight(), "promotion error is reported, not mistaken for a save")
		verify(Save.read(cfg,false).get("score")==200, "backup survives a failed promotion")
		DirAccess.remove_absolute(checkpoint+"/obstruction")
		DirAccess.remove_absolute(checkpoint)
	var legacy := v3.duplicate(true)
	legacy.erase("integrity_sha256")
	for version in [1,2,3]:
		legacy.version=version
		legacy.score=800+version
		legacy.partner=""
		if version < 3: legacy.erase("crew")
		else: legacy.crew=[]
		legacy_at(checkpoint,legacy)
		verify(Save.read(cfg,false).get("score")==800+version,"read v%d offline data" % version)
	legacy.version=2
	legacy.partner="copilot"
	legacy.score=912
	legacy_at(linked,legacy)
	verify(Save.read(cfg,true).get("crew")==["copilot"], "migrate v2 online roster")
	verify(Save.read(cfg,false).get("score")==803, "online and couch slots remain separate")
	legacy.version=3
	legacy.crew=[]
	legacy.missiles=[{"target":999999}]
	legacy_at(checkpoint,legacy)
	verify(Save.read(cfg,false).get("score")==200,"bad legacy projectile index cannot crash resume")
	legacy.missiles=[]
	legacy.run_mode="No such flight mode"
	legacy_at(checkpoint,legacy)
	verify(Save.read(cfg,false).get("score")==200,"unknown mode cannot crash hangar")
	Save.remove(cfg,false)
	verify(Save.read(cfg,false).is_empty() and not FileAccess.file_exists(checkpoint+".bak"),"finished flight cannot reappear from backup")
	verify(Save.read(cfg,true).get("score")==912,"local completion leaves network run intact")
	game.selected_mode="Standard"
	game.launch(1)
	game.age=10
	game.score=19
	verify(game.save_flight(),"start real flight before practice")
	game.selected_mode="Test Range"
	game.launch(1)
	game.finish(false)
	verify(Save.read(cfg,false).get("score")==19,"finishing practice preserves real run")
	Save.remove(cfg,false)
	Save.remove(cfg,true)
	if FileAccess.file_exists(cfg): DirAccess.remove_absolute(cfg)
	root.remove_child(deck)
	deck.free()
	print("Checkpoint recovery: %d/%d checks passed" % [checks-failures,checks])
	quit(1 if failures else 0)