extends SceneTree
## Simulate mobile lifecycle notifications in isolation; no real mobile device required.
const Deck=preload("res://FlightDeck.tscn")
const Save=preload("res://scripts/flight_save.gd")
var checks:=0
var failures:=0

func _initialize(): run.call_deferred()
func check(ok: bool,note: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(note)
func enter(cfg):
	var deck=Deck.instantiate()
	var g=deck.get_node("GameViewport/FlightGame")
	g.settings_path=cfg
	g.online.profile_path=cfg+".network"
	root.add_child(deck)
	g.set_physics_process(false)
	g.sound=false;g.music=false
	g.mobile_flight_buttons=true;g.touch_joystick_enabled=true
	return deck
func touch(view,id:int,p:Vector2,down:bool):
	var e:=InputEventScreenTouch.new();e.index=id;e.position=p;e.pressed=down
	view.push_input(e,true)
func drag(view,id:int,p:Vector2):
	var e:=InputEventScreenDrag.new();e.index=id;e.position=p
	view.push_input(e,true)
func open_tray(view,g,slot):
	for row in g.mobile_flight_button_rows():
		if row.size()==4 and row[0]=="tray" and row[3]==slot:
			var p:Vector2=row[2].get_center()
			touch(view,22,p,true);touch(view,22,p,false);return

func run():
	var cfg="user://sleep-wingman-%d.cfg"%OS.get_process_id()
	var deck=enter(cfg)
	var g=deck.get_node("GameViewport/FlightGame")
	g.launch(2)
	await process_frame
	touch(deck.game_viewport,8,Vector2(140,415),true);drag(deck.game_viewport,8,Vector2(235,415))
	touch(deck.game_viewport,9,Vector2(770,400),true);drag(deck.game_viewport,9,Vector2(680,400))
	open_tray(deck.game_viewport,g,1)
	check(g.touch_direction(0)==Vector2.RIGHT and g.touch_direction(1)==Vector2.LEFT and g.wingman_trays.get(1,false),"Two independent thumbs and P2 drawer are active before backgrounding")
	g.pilots[0].wallet=12;g.pilots[1].wallet=78;g.pilots[1].hp=2
	# Deliberately do not send FOCUS_OUT first: platforms can background or evict an app.
	g.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(g.state=="pause" and g.touch_sticks.is_empty() and g.wingman_trays.is_empty(),"A standalone mobile pause releases both thumbs, closes tools, and pauses local flight")
	var saved:=Save.read(cfg,false)
	check(saved.get("squad")==2 and saved.pilots[1].wallet==78 and saved.pilots[1].hp==2,"The mobile lifecycle saves the latest two pilots before OS eviction")
	check(not saved.has("wingman_trays") and not saved.has("touch_sticks"),"Transient finger ownership and open drawers never enter a checkpoint")
	if saved.is_empty(): deck.free(); finish_now(cfg); return
	# A warm return cannot fire or steer until the pilots resume and touch the screen again.
	g.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(g.state=="pause" and g.touch_direction(0)==Vector2.ZERO and g.touch_direction(1)==Vector2.ZERO,"Warm foregrounding does not unpause or synthesize steering")
	deck.free()
	deck=enter(cfg);g=deck.get_node("GameViewport/FlightGame")
	g.restore_flight(Save.read(cfg,false))
	check(g.state=="flight" and g.squad==2 and g.pilots[0].wallet==12 and g.pilots[1].wallet==78 and g.pilots[1].hp==2,"Cold restore keeps both pilots' actual state")
	drag(deck.game_viewport,9,Vector2(680,470));touch(deck.game_viewport,8,Vector2(235,415),false)
	check(g.touch_sticks.is_empty() and g.wingman_trays.is_empty() and g.touch_direction(0)==Vector2.ZERO and g.touch_direction(1)==Vector2.ZERO,"Late drag or release from dead pointer IDs cannot move either ship after restart")
	touch(deck.game_viewport,9,Vector2(770,400),true);drag(deck.game_viewport,9,Vector2(850,400))
	check(g.touch_direction(1)==Vector2.RIGHT and g.touch_direction(0)==Vector2.ZERO,"Reused finger ID belongs to P2 only after a fresh press")
	deck.free()
	finish_now(cfg)
func finish_now(cfg):
	Save.remove(cfg,false)
	print("Touch lifecycle checkpoint: %s (%d checks, %d failures)"%["PASS" if failures==0 else "FAIL",checks,failures])
	quit(1 if failures else 0)
