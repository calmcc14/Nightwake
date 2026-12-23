extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
var checks:=0
var failures:=0
func _initialize():
	call_deferred("run_checks")
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func run_checks():
	var display=Deck.instantiate()
	var game=display.get_node("GameViewport/FlightGame")
	game.settings_path="user://furnace-cues-%d.cfg"%OS.get_process_id()
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound=false
	game.music=false
	game.polish_nightmare=false
	game.launch(1)
	check(game.state=="flight" and game.pilots.size()==1,"Actual FlightDeck launch")
	var director=game.encounter_director
	var pilot:Dictionary=game.pilots[0]
	var furnace:Dictionary=director.start("furnace",pilot.p+Vector2(180,0))
	var vent:Vector2=furnace.vents[0]
	check(game.furnace_armor_text(furnace)=="ARMOR ON","Cold armor on")
	check(is_equal_approx(director.target_guard(furnace,pilot.p),.19),"Cold damage guard unchanged")
	furnace.p=vent
	director.move(furnace,pilot,Vector2.ZERO,0.0,.016,[])
	check(game.furnace_armor_text(furnace)=="ARMOR OPEN","Actual heating opens armor")
	check(director.target_guard(furnace,pilot.p)==1.0,"Heat removes damage guard")
	furnace.p=vent+Vector2(100,0)
	director.move(furnace,pilot,Vector2.ZERO,0.0,2.61,[])
	check(game.furnace_armor_text(furnace)=="ARMOR ON","Cooling restores armor")
	check(is_equal_approx(director.target_guard(furnace,pilot.p),.19),"Guard restored")
	# Quantized checks avoid floating point ambiguity exactly at phase boundary.
	pilot.p=vent
	pilot.shield=0.0
	var hp:float=pilot.hp
	for phase in [.2,2.24,2.26,2.575,2.89]:
		game.age=furnace.birth+phase
		check(not game.furnace_vent_active(furnace,game.age),"No activation before original damage threshold")
		check(is_equal_approx(game.furnace_vent_charge(furnace,game.age),clampf((phase-2.25)/.65,0,1)),"Arc follows warning interval")
		director.move(furnace,pilot,Vector2.ZERO,0.0,.016,[])
		check(pilot.hp==hp,"No damage during warning")
		game.reduced_motion=true
		game.queue_redraw()
		await process_frame
	game.age=furnace.birth+2.91
	check(game.furnace_vent_active(furnace,game.age),"Active cue at original damage threshold")
	check(game.furnace_vent_charge(furnace,game.age)==1.0,"Filled arc on active cycle")
	director.move(furnace,pilot,Vector2.ZERO,0.0,.016,[])
	check(pilot.hp<hp,"Real active vent damage")
	game.queue_redraw()
	await process_frame
	game.age=furnace.birth+4.01
	pilot.shield=0.0
	hp=pilot.hp
	director.move(furnace,pilot,Vector2.ZERO,0.0,.016,[])
	check(pilot.hp==hp and not game.furnace_vent_active(furnace,game.age),"Cycle wraps to safe")
	check(game.furnace_vent_charge(furnace,game.age)==0.0,"Arc clears on wrap")
	game.polish_nightmare=true
	for title in ["ARMOR ON","ARMOR OPEN"]:
		var label:String=game.localized(title)
		check(label!=title and not label.is_empty(),"Localized armor status")
		check(ThemeDB.fallback_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x<180.0,"Badge measured width")
	print("Furnace cues: %d checks, %d failures"%[checks,failures])
	display.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)