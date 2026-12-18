extends SceneTree
## Nightwake: test the shipped scene, including its four-pilot renderer and audio mixer.
const Deck = preload("res://FlightDeck.tscn")
var failures := 0

func _initialize():
	call_deferred("run_checks")

func check(ok: bool, msg: String):
	if not ok:
		failures+=1
		push_error(msg)

func run_checks():
	var display = Deck.instantiate()
	var game = display.get_node("GameViewport/FlightGame")
	game.settings_path="user://tactical-hud-test-%d.cfg" % OS.get_process_id()
	game.online.profile_path="user://tactical-online-test-%d.cfg" % OS.get_process_id()
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.polish_nightmare=false
	game.sound=false
	game.music=false
	game.launch(4)
	check(game.pilots.size()==4 and game.state=="flight","Four pilots enter through FlightDeck")
	if game.pilots.size()!=4:
		quit(1)
		return
	check(game.nav_sector(Vector2(-10,-5))=="A1" and game.nav_sector(game.ARENA_SIZE)=="D4","Sector grid clamps exact borders")
	check(game.nav_sector(game.ARENA_SIZE*Vector2(.5,.25))=="C2","Sector letters mark columns and numbers mark rows")
	for i in 4:
		game.pilots[i].p=game.ARENA_SIZE*Vector2(.1+.7*(i%2),.1+.7*floori(i*.5))
	game.pilots[0].fittings=[[0,2,1]]
	game.pilots[0].companions=[["Mender","hull",true]]
	game.archive.capture()
	check(not game.archive.recent.is_empty(),"Archive captured first frame")
	var frame: Dictionary=game.archive.recent.back()
	game.pilots[0].fittings[0][2]=4
	game.pilots[0].companions[0][0]="Another"
	check(frame.ships[0][5][0][2]==1 and frame.ships[0][6][0][0]=="Mender","Replay holds immutable fittings and pet")
	game.frame_replay_camera(frame)
	for ship in frame.ships:
		check(Rect2(0,62,1152,580).has_point(game.world_to_screen(ship[0])),"Spread-out local pilots remain on tape")
	frame.observer=2
	frame.center=frame.ships[2][0]
	game.frame_replay_camera(frame)
	check(game.world_to_screen(frame.center).is_equal_approx(Vector2(576,347)) and is_equal_approx(game.camera_zoom,.84),"Guest playback keeps local pilot in frame")
	game.online_pilot=2
	check(game.nav_origin()==game.pilots[2].p,"Guest calls sectors relative to its own ship")
	game.online_pilot=-1
	game.contract.clear()
	game.salvage.clear()
	game.ore_deposits=[{"p":game.ARENA_SIZE*.01,"hp":1,"maxhp":1},{"p":game.crew_center(),"hp":1,"maxhp":1}]
	var nav: Array=game.navigation_targets().filter(func(target): return target.marker==String.chr(0x25C6))
	check(nav.size()==1 and nav[0].p.is_equal_approx(game.crew_center()),"Navigation marks nearest ore")
	game.ore_deposits.clear()
	game.pilots[2].hp=0
	game.pilots[2].revive=.6
	game.pilots[0].companions.clear()
	game.queue_redraw()
	await process_frame
	await process_frame
	if "--capture-tactical-screen" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var img: Image=display.game_viewport.get_texture().get_image()
		check(img!=null and not img.is_empty(),"Live FlightDeck frame rendered")
		if img!=null and not img.is_empty():
			check(img.save_png("res://.build/tactical-test/cockpit.png")==OK,"Captured test frame")
	var mixer=game.audio
	mixer.stop_music()
	mixer.stop_effects()
	mixer.cue("alarm",-9)
	mixer.cue("pad",-20)
	check(is_equal_approx(mixer.music_duck_db,-4) and is_equal_approx(mixer.music_voices[(mixer.music_cursor+13)%14].volume_db,-24),"Critical cue makes space in incoming score without altering its base volume")
	mixer._process(.65)
	check(is_zero_approx(mixer.music_duck_db),"Score recovers smoothly after critical cue")
	mixer.cue("gem",-13)
	check(is_zero_approx(mixer.music_duck_db),"Common pickups do not lower the score")
	mixer.cue("revive",-12)
	mixer.stop_music()
	check(is_zero_approx(mixer.music_duck_db) and mixer.music_voices.all(func(v): return not v.playing),"Music mute clears ducking and stops every note")
	display.free()
	await process_frame
	print("Tactical display regression checks: ", "PASS" if failures==0 else "FAIL")
	quit(failures)
