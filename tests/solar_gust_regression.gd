extends SceneTree

const Deck = preload("res://FlightDeck.tscn")
const StageLayout = preload("res://scripts/stage_layout.gd")
var failures := 0
var checks := 0

func _initialize():
	call_deferred("run_checks")

func check(ok: bool, message: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func run_checks():
	var display = Deck.instantiate()
	var game = display.get_node("GameViewport/FlightGame")
	game.settings_path="user://solar-gust.cfg"
	root.add_child(display)
	game.set_physics_process(false)
	game.set_process(false)
	game.selected_map="Solar Tide"
	game.selected_danger=0
	game.launch(1)
	check(game.run_map=="Solar Tide","Selected Solar Tide flight")
	check(game.stage_sites.size()==3,"Three solar bands")
	for band in game.stage_sites:
		var cycle_base := 10.0-float(band.index)*3.0
		var sign_x := 1.0 if band.index%2==0 else -1.0
		for phase in [0.1,6.4,6.6,7.25,7.99,8.01,9.9,10.01]:
			game.age=cycle_base+phase
			var active: bool=phase>=8 and phase<10
			var expected := 135.0 if active else 85.0
			var charge := clampf((fposmod(phase,10.0)-6.5)/1.5,0.0,1.0)
			var center := StageLayout.position(band,game.age)
			check(StageLayout.gust_active(band,game.age)==active,"Accurate active phase")
			check(is_equal_approx(StageLayout.gust_charge(band,game.age),charge),"Accurate warning fill")
			check(StageLayout.wind(game.stage_sites,center,game.age).is_equal_approx(Vector2(expected*sign_x,0)),"Current speed and direction")
			check(StageLayout.wind([band],center+Vector2(0,band.r+1),game.age)==Vector2.ZERO,"No push outside band")
			var pilot: Dictionary=game.pilots[0]
			pilot.p=center
			pilot.brake=2.0
			pilot.fire=200.0
			game.move_pilot(0,.1)
			check(is_equal_approx(pilot.p.x,center.x+expected*sign_x*.1),"Real pilot movement uses same gust speed")
			game.reduced_motion=true
			game.queue_redraw()
			await process_frame
		var repeat_age := cycle_base+8.25
		check(StageLayout.gust_active(band,repeat_age+10.0),"Phase repeats each ten seconds")
	var frost := StageLayout.layout("Frostline",game.ARENA_SIZE,1)
	for band in frost.filter(func(site): return site.kind=="tide"):
		var sample := 8.5
		check(not StageLayout.gust_active(band,sample),"Frostline has no new gusts")
		check(StageLayout.gust_charge(band,sample)==0.0,"Frostline has no warning")
		var direction := 1.0 if band.index%2==0 else -1.0
		check(StageLayout.wind([band],StageLayout.position(band,sample),sample).is_equal_approx(Vector2(85.0*direction,0)),"Frostline base speed unchanged")
	var sample_age := 8.25
	game.age=sample_age
	var current_band: Dictionary=game.stage_sites[0]
	var center := StageLayout.position(current_band,sample_age)
	var pilot: Dictionary=game.pilots[0]
	pilot.p=center
	pilot.brake=2.0
	pilot.fire=200.0
	check(game.save_flight(),"Save in the middle of an active gust")
	var saved := preload("res://scripts/flight_save.gd").read(game.settings_path,false)
	check(not saved.is_empty(),"Read the gust checkpoint")
	if not saved.is_empty():
		game.restore_flight(saved)
		game.set_physics_process(false)
		check(is_equal_approx(game.age,sample_age),"Restore exact gust phase time")
		var restored_band: Dictionary=game.stage_sites[0]
		check(StageLayout.gust_active(restored_band,game.age),"Restore arena and gust state")
		game.move_pilot(0,.1)
		check(is_equal_approx(game.pilots[0].p.x,center.x+13.5),"Restored pilot experiences the same gust")

	print("Solar gust: %d checks, %d failures" % [checks,failures])
	display.queue_free()
	await process_frame
	quit(1 if failures else 0)
