extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
const Race=preload("res://scripts/score_race.gd")
var g
var race
var checks:=0
var failures:=0
var zero:=[Vector2.ZERO,Vector2.ZERO]
var off:=[false,false]
func _initialize(): call_deferred("run")
func ck(ok: bool,why: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func press(device: int, button_value: int):
	var e:=InputEventJoypadButton.new()
	e.device=device;e.pressed=true;e.button_index=button_value
	race._input(e)

func run():
	var deck=Deck.instantiate()
	g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://rival-pilots-"+str(OS.get_process_id())+".cfg"
	root.add_child(deck)
	g.set_physics_process(false)
	g.sound=false
	g.music=false
	var entry=g.buttons.filter(func(b): return b.text=="Local Versus")[0]
	entry.pressed.emit()
	race=g.ui.get_node("ScoreRace")
	race.set_physics_process(false)
	ck(race.opponent==0 and race.length_index==1 and race.mode=="setup","Classic two-human setup stays default")
	race.pads=PackedInt32Array([63,64])
	press(63,JOY_BUTTON_DPAD_DOWN);press(63,JOY_BUTTON_DPAD_RIGHT)
	ck(race.setup_focus==4 and race.opponent==1,"Gamepad can select Cadet")
	press(63,JOY_BUTTON_DPAD_RIGHT)
	ck(race.opponent==2,"Ace accessible from gamepad")
	race.click_at(race.OPPONENT_BOX.end-Vector2(16,20))
	ck(race.opponent==0,"Touch cycles back to second human")
	race.click_at(race.OPPONENT_BOX.get_center()+Vector2(10,0))
	race.setup_action(3)
	race.integrate(3.0,zero,zero,off)
	var ev:=InputEventScreenTouch.new()
	ev.index=5;ev.pressed=true;ev.position=race.ORIGINS[1]+Vector2(75,75)
	race._input(ev);race.click_at(race.DASH_BOX[1].get_center());press(64,JOY_BUTTON_A)
	ck(race.touches.is_empty() and not race.dash_requested[1],"Human touch, gamepad and onscreen dash cannot hijack CPU seat")
	race._pad_changed(64,false)
	ck(race.mode=="live","Unplugging idle second pad never interrupts CPU opponent")
	ev.index=7;ev.position=race.ORIGINS[0]+Vector2(59,66)
	race._input(ev);ev.index=8;ev.position+=Vector2(50,0);race._input(ev)
	race.click_at(race.DASH_BOX[0].get_center())
	race.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var left:float=race.remaining
	for i in 30: race.integrate(.2,zero,zero,off)
	ck(race.mode=="paused" and race.remaining==left and race.pilots[1].p==Race.ARENA*Vector2(.5,.73) and race.touches.is_empty() and race.aim_touches.is_empty() and race.dash_requested==off,"OS pause alone truly freezes CPU/time and releases both P1 touches/dash")
	race.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	ck(race.mode=="paused","Foreground does not restart the clock")
	race.toggle_pause()
	race.reduced_motion=true
	var always:=true
	for i in 50:
		always=always and race.ship_visible(float(i)*.035)
	ck(always,"Reduced Motion keeps invulnerable ship visible throughout blink cycle")
	race.reduced_motion=false
	ck(not race.ship_visible(.10) and race.ship_visible(.16),"Original blinking retained for normal motion")
	var totals:=[0,0,0]
	var dash_totals:=[0,0,0]
	for level in [1,2]:
		for arena in 3:
			race.opponent=level
			race.arena_index=arena
			race.length_index=0
			race.reset_match()
			var human=Race.new()
			root.add_child(human)
			human.set_physics_process(false)
			human.length_index=0;human.arena_index=arena;human.reset_match()
			race.integrate(3,zero,zero,off);human.integrate(3,zero,zero,off)
			var equivalent:=true
			var origin: Vector2=race.pilots[1].p
			var moved:=false
			for n in 1801:
				# Deliberately feed irrelevant opposing inputs into the CPU seat.
				race.integrate(1.0/60.0,[Vector2.ZERO,Vector2.LEFT], [Vector2.ZERO,Vector2.DOWN],[false,true])
				# An ordinary human seat performing exactly the same legal inputs
				# must reach exactly the same position, hull, cooldown and score.
				human.integrate(1.0/60.0,[Vector2.ZERO,race.rival_move],[Vector2.ZERO,race.rival_aim],[false,race.rival_boost])
				var a:Dictionary=race.pilots[1]
				var b:Dictionary=human.pilots[1]
				equivalent=equivalent and a.p==b.p and a.score==b.score and a.hull==b.hull and a.cool==b.cool and a.tier==b.tier and a.dashes==b.dashes
				moved=moved or a.p.distance_to(origin)>35.0
			var slot:Dictionary=race.pilots[1]
			totals[level]+=int(slot.score)
			dash_totals[level]+=int(slot.dashes)
			ck(equivalent,"Input-matched human parity through complete race: %d / %d"%[level,arena])
			ck(moved and slot.intercepts>0 and slot.score>0 and race.mode=="results" and human.winner==race.winner,"CPU truly pilots and scores in arena "+str(arena))
			ck(race.rounds_played==1,"Fresh rival + arena isolates series")
			race.menu_action(1)
			ck(race.rounds_played==1 and race.remaining==30.0,"Rematch preserves series and resets race")
			human.free()
	ck(dash_totals[2]>0,"Ace actually uses interception dashes")
	ck(totals[2]>totals[1],"Ace outscored Cadet across identical three arena fixtures")
	race.opponent=0;race.reset_match()
	ck(race.rounds_played==0 and race.wins==[0,0] and race.ties==0,"Switching to human keeps CPU results out of couch series")
	race.menu_action(0)
	await process_frame
	ck(g.state=="hangar","Exit returns cleanly to hangar")
	print("Rival Pilots: ",checks-failures,"/",checks,"; Cadet/Ace scores ",totals.slice(1)," dashes ",dash_totals.slice(1))
	deck.queue_free()
	await process_frame
	quit(1 if failures else 0)
