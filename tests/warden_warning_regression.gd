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
	game.settings_path="user://warden-warning-%d.cfg"%OS.get_process_id()
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound=false
	game.music=false
	game.polish_nightmare=false
	game.launch(1)
	check(game.state=="flight" and game.pilots.size()==1,"Actual FlightDeck launch")
	var e:Dictionary=game.spawn_enemy("warden")
	e.p=game.pilots[0].p+Vector2(125,0)
	e.warn=0.0
	e.shift=0.0
	e.erase("charge_to")
	check(game.warden_warning_text(e)=="","Idle")
	var names:=["FAN SHOTS","RING SHOTS","CHARGE LANE","SPLIT SHOTS","NOVA BURST"]
	var seen:Dictionary={}
	for phase in 3:
		e.phase=phase
		for remix in 3:
			e.remix=remix
			for pattern in 4:
				e.pattern=pattern
				e.warn=.25
				var title:String=game.warden_warning_text(e)
				seen[title]=true
				check(title==names[game.warden_attack(e)],"Selected attack matches")
				game.reduced_motion=true
				check(game.warden_warning_text(e)==title,"Reduced motion keeps text")
	check(seen.size()==5,"All attacks covered")
	e.shift=.5
	check(game.warden_warning_text(e)=="PHASE SHIFT","Phase shift priority")
	e.charge_to=e.p+Vector2(100,0)
	check(game.warden_warning_text(e)=="CHARGE ACTIVE","Active travel priority")
	e.erase("charge_to")
	e.shift=0.0
	e.warn=0.0
	check(game.warden_warning_text(e)=="","Expired cue clears")
	game.polish_nightmare=true
	for title in names+["PHASE SHIFT","CHARGE ACTIVE"]:
		var label:String=game.localized(title)
		check(label!=title and not label.is_empty(),"Translated")
		check(ThemeDB.fallback_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x<180.0,"Badge fits")
	e.warn=.4
	game.queue_redraw()
	await process_frame
	await process_frame
	print("Warden warning: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)