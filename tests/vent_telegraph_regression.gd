extends SceneTree

const Deck = preload("res://FlightDeck.tscn")
const StageLayout = preload("res://scripts/stage_layout.gd")
var checks := 0
var failures := 0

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
	game.settings_path = "user://vent-telegraph-%d.cfg" % OS.get_process_id()
	root.add_child(display)
	game.set_physics_process(false)
	game.set_process(false)
	game.sound=false
	game.music=false
	for location in ["Ember Reach","Cinder Vault"]:
		game.selected_map=location
		game.selected_danger=0
		game.launch(1)
		check(game.run_map==location,"Launch selected arena")
		var vents: Array = game.stage_sites.filter(func(site): return site.kind=="vent")
		check(not vents.is_empty(),"Arena has vents")
		var vent: Dictionary=vents[0]
		var pilot: Dictionary=game.pilots[0]
		pilot.p=vent.p
		pilot.shield=0.0
		var offset: float=vent.index*1.51
		var cycle_base:=ceilf(offset/StageLayout.VENT_PERIOD)*StageLayout.VENT_PERIOD-offset
		var original_hp: float=pilot.hp
		for phase in [0.1,5.64,5.66,6.275,6.89]:
			game.age=cycle_base+phase
			check(not StageLayout.vent_erupting(vent,game.age),"Never erupt early")
			check(is_equal_approx(StageLayout.vent_charge(vent,game.age),clampf((phase-5.65)/1.25,0.0,1.0)),"Warning arc tracks exact deterministic fraction")
			game.apply_stage_contact(pilot,.016,true)
			check(pilot.hp==original_hp,"No damage during warning")
			game.reduced_motion=true
			game.queue_redraw()
			await process_frame
		game.age=cycle_base+6.91
		check(StageLayout.vent_erupting(vent,game.age),"Eruption starts at original threshold")
		check(StageLayout.vent_charge(vent,game.age)==1.0,"Full at active state")
		game.apply_stage_contact(pilot,.016,true)
		check(pilot.hp<original_hp,"Real vent collision hurts at eruption")
		game.queue_redraw()
		await process_frame
		pilot.shield=0.0
		var remaining: float=pilot.hp
		game.age=cycle_base+8.01
		check(not StageLayout.vent_erupting(vent,game.age) and StageLayout.vent_charge(vent,game.age)==0.0,"Return to idle at wrap")
		game.apply_stage_contact(pilot,.016,true)
		check(pilot.hp==remaining,"Cycle wrap no longer damages")
		for site in vents:
			var sample:=17.543
			check(is_equal_approx(StageLayout.vent_charge(site,sample),StageLayout.vent_charge(site,sample+8.0)),"Every site keeps original eight-second timing")
	print("Vent telegraph: %d checks, %d failures" % [checks,failures])
	display.queue_free()
	await process_frame
	quit(1 if failures else 0)
