extends SceneTree

const Race := preload("res://scripts/score_race.gd")
const BUILD := preload("res://FlightGame.tscn")
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ui = BUILD.instantiate()
	root.add_child(ui)
	await process_frame
	var entry:Button
	for b in ui.buttons:
		if b.text=="Local Versus":entry=b
	assert(entry!=null)
	entry.pressed.emit()
	assert(ui.state=="versus")
	var race = ui.ui.get_node("ScoreRace")
	assert(race!=null)
	race.set_physics_process(false)
	assert(race.mode=="setup" and race.length_index==1 and race.arena_index==0)
	# Start takes visitors straight into the classic 60-second race unless they change rules.
	# D-pad updates options, stick navigation uses a release dead zone, Start launches.
	race.pads[0]=63
	var pad:=InputEventJoypadButton.new()
	pad.device=63;pad.pressed=true;pad.button_index=JOY_BUTTON_DPAD_UP
	race._input(pad);race._input(pad)
	assert(race.setup_focus==6 and not race.first_to_two and race.catch_up_pressure)
	race._input(pad)
	assert(race.setup_focus==5)
	race._input(pad)
	assert(race.setup_focus==1)
	pad.button_index=JOY_BUTTON_DPAD_RIGHT;race._input(pad)
	assert(race.arena_index==1)
	var axis:=InputEventJoypadMotion.new()
	axis.device=63;axis.axis=JOY_AXIS_LEFT_X;axis.axis_value=-.9;race._input(axis);race._input(axis)
	assert(race.arena_index==0)
	axis.axis_value=0;race._input(axis)
	var key:=InputEventKey.new()
	key.keycode=KEY_TAB;key.pressed=true;race._input(key)
	assert(race.setup_focus==5)
	pad.button_index=JOY_BUTTON_START;race._input(pad)
	race.pads[0]=-1
	race.integrate(3.01,[Vector2.ZERO,Vector2.ZERO],[Vector2.ZERO,Vector2.ZERO],[false,false])
	assert(race.mode=="live")
	assert(race.remaining==60)
	# Losing a human pilot's controller pauses without consuming match time.
	race.pads[0]=63
	race.pads[1]=64
	race._pad_changed(64,false)
	assert(race.mode=="paused" and race.pause_notice.begins_with("P2 controller disconnected"))
	race.integrate(2.0,[Vector2.ZERO,Vector2.ZERO],[Vector2.ZERO,Vector2.ZERO],[false,false])
	assert(race.remaining==60)
	race._pad_changed(64,true)
	assert(race.mode=="paused" and race.pads[1]==64)
	race.menu_action(1)
	assert(race.mode=="live" and race.pause_notice=="")
	race.pads[0]=-1
	race.pads[1]=-1
	var drag1:=InputEventScreenTouch.new()
	drag1.index=11;drag1.position=Vector2(130,220);drag1.pressed=true
	race._input(drag1)
	var drag2:=InputEventScreenTouch.new()
	drag2.index=12;drag2.position=Vector2(820,265);drag2.pressed=true
	race._input(drag2)
	assert(race.touches.size()==2)
	var motion:=InputEventScreenDrag.new()
	motion.index=11;motion.position=Vector2(180,220);race._input(motion)
	motion.index=12;motion.position=Vector2(820,215);race._input(motion)
	assert(race.direction_for(0).x>.8 and race.direction_for(1).y<-.8)
	drag1.pressed=false;drag2.pressed=false
	race._input(drag1);race._input(drag2)
	assert(race.touches.is_empty())
	var zeros:=[Vector2.ZERO,Vector2.ZERO]
	var no_dash:=[false,false]
	race.integrate(.5,zeros,zeros,no_dash)
	assert(race.pilots[0].enemies[0].p==race.pilots[1].enemies[0].p)
	race.pilots[0].enemies=[{"p":Vector2(130,180),"kind":0,"hp":1}]
	race.pilots[0].p=Vector2(130,210)
	race.pilots[0].shots.clear()
	race.pilots[0].gun=0
	for i in 12:race.integrate(1.0/60,zeros,zeros,no_dash)
	assert(race.pilots[0].score==10 and race.pilots[1].score==0)
	assert(race.pilots[1].tier==1 and race.pilots[0].tier==0)
	assert(Race.score_gap_label(10,0)=="LEAD +10")
	assert(Race.score_gap_label(0,10)=="BEHIND -10")
	assert(Race.score_gap_label(10,10)=="TIED")
	# At normal capacity only the trailing side admits a sixth enemy.
	for i in 2:
		race.pilots[i].enemies.clear()
		race.pilots[i].shots.clear()
		race.pilots[i].gun=1.0
		race.pilots[i].spawn=0.0
		for j in 5: race.pilots[i].enemies.append({"p":Vector2(12,12),"kind":0,"hp":2})
	race.integrate(.01,zeros,zeros,no_dash)
	assert(race.pilots[0].enemies.size()==5 and race.pilots[1].enemies.size()==6)
	for n in [0,1,39,40,79,80,119,120,800]:
		assert(Race.tier_for(n)==[0,1,1,2,2,3,3,4,4][[0,1,39,40,79,80,119,120,800].find(n)])
	var before: Vector2=race.pilots[1].p
	race.integrate(.033,[Vector2.ZERO,Vector2.LEFT],zeros,[false,true])
	assert(race.pilots[1].p.x<before.x-10)
	race.pilots[0].hull=1
	race.pilots[0].inv=0.0
	race.pilots[0].enemies=[{"p":race.pilots[0].p,"kind":1,"hp":4}]
	race.integrate(.01,zeros,zeros,no_dash)
	assert(race.pilots[0].respawn==2.0 and race.pilots[0].score==10)
	for i in 121:race.integrate(1.0/60,zeros,zeros,no_dash)
	assert(race.pilots[0].hull==4 and race.pilots[0].score==10)
	var t: float=race.remaining
	race.toggle_pause()
	race.integrate(.5,zeros,zeros,no_dash)
	assert(race.mode=="paused" and race.remaining==t)
	race.toggle_pause()
	race.pilots[0].score=70
	race.pilots[1].score=100
	race.remaining=.015
	race.integrate(.2,zeros,zeros,no_dash)
	assert(race.mode=="results" and race.winner==1)
	assert(race.rounds_played==1 and race.wins==[0,1])
	race.menu_action(1)
	assert(race.mode=="countdown" and race.remaining==60 and race.pilots[0].score==0)
	race.integrate(3.01,zeros,zeros,no_dash)
	race.remaining=.05
	race.integrate(.07,zeros,zeros,no_dash)
	assert(race.mode=="results" and race.winner==-1)
	assert(race.ties==1 and race.rounds_played==2)
	race.menu_action(2)
	assert(race.mode=="setup")
	assert(race.click_at(race.RULE_ROWS[0].position+Vector2(15,20)))
	assert(race.length_index==0)
	assert(race.click_at(race.RULE_ROWS[1].end-Vector2(15,20)))
	assert(race.arena_index==1)
	race.click_at(race.SETUP_GO.get_center())
	assert(race.remaining==30 and race.rounds_played==0)
	race.integrate(3,zeros,zeros,no_dash)
	var xs: float=race.pilots[0].p.x
	for i in 60:race.integrate(1.0/60,zeros,zeros,no_dash)
	assert(race.pilots[0].p.x>xs+10 and race.pilots[0].p==race.pilots[1].p)
	race.remaining=.01
	race.integrate(.03,zeros,zeros,no_dash)
	var reset_time: float=race.remaining
	race.integrate(100,zeros,zeros,no_dash)
	assert(race.remaining==reset_time and race.rounds_played==1)
	race.menu_action(2)
	race.adjust_rule(0,-1)
	race.adjust_rule(1,1)
	race.setup_action(3)
	assert(race.remaining==120 and race.arena_index==2)
	race.integrate(3,zeros,zeros,no_dash)
	race.pilots[0].p=race.ring_center()
	race.pilots[1].p=Vector2(12,12)
	for pilot in race.pilots:pilot.gun=.5;pilot.spawn=1
	race.integrate(.1,zeros,zeros,no_dash)
	assert(abs(race.pilots[0].gun-.3)<.001 and abs(race.pilots[1].gun-.4)<.001)
	# Four held fingers (move + aim per player) plus two independent dash taps.
	var touch:=InputEventScreenTouch.new()
	touch.pressed=true
	for i in 2:
		touch.index=i+1;touch.position=race.ORIGINS[i]+Vector2(110,110);race._input(touch)
		touch.index=i+3;touch.position=race.ORIGINS[i]+race.pilots[i].p+Vector2(45,0);race._input(touch)
		touch.index=i+5;touch.position=race.DASH_BOX[i].get_center();race._input(touch)
	assert(race.touches.size()==2 and race.aim_touches.size()==2 and race.dash_requested==[true,true])
	assert(race.aim_for(0).x>.95 and race.aim_for(1).x>.95)
	var crossing:=InputEventScreenDrag.new()
	crossing.index=1;crossing.position=race.ORIGINS[1]+Vector2(90,110);race._input(crossing)
	assert(race.direction_for(0).x>.8 and race.direction_for(1)==Vector2.ZERO)
	touch.index=3;touch.pressed=false;touch.canceled=true;race._input(touch)
	assert(race.aim_touches.size()==1 and race.touches.size()==2 and race.aim_for(0)==Vector2.ZERO)
	race.toggle_pause()
	assert(race.aim_touches.is_empty() and race.touches.is_empty() and race.dash_requested==[false,false])
	race.open_setup()
	assert(race.click_at(race.SERIES_BOX.get_center()) and race.first_to_two)
	race.setup_action(3)
	assert(race.rounds_played==0 and race.series_champion()==-1)
	# A draw before and between wins does not decide the series.
	for result in [-1,0,-1,0]:
		race.integrate(3.01,zeros,zeros,no_dash)
		race.pilots[0].score=10 if result==0 else 0
		race.pilots[1].score=0
		race.remaining=.01
		race.integrate(.02,zeros,zeros,no_dash)
		assert(race.winner==result and race.mode=="results")
		if race.wins[0]<2:
			assert(race.series_champion()==-1)
			race.menu_action(1)
	assert(race.series_champion()==0 and race.wins==[2,0] and race.ties==2)
	race.menu_action(1)
	assert(race.mode=="countdown" and race.rounds_played==0 and race.wins==[0,0] and race.ties==0)
	assert(race.first_to_two and race.series_champion()==-1)
	# Equal pressure keeps identical caps and spawn pace even with different scores.
	race.open_setup()
	assert(race.click_at(race.PRESSURE_BOX.get_center()) and not race.catch_up_pressure)
	race.click_at(race.SETUP_GO.get_center())
	race.integrate(3.01,zeros,zeros,no_dash)
	race.pilots[0].score=120
	for i in 2:
		race.pilots[i].gun=10.0
		race.pilots[i].spawn=0.0
		for j in 5: race.pilots[i].enemies.append({"p":Vector2(12,12),"kind":0,"hp":2})
	race.integrate(.01,zeros,zeros,no_dash)
	assert(race.pilots[0].enemies.size()==5 and race.pilots[1].enemies.size()==5)
	assert(race.pilots[0].tier==0 and race.pilots[1].tier==0)
	for i in 2: race.pilots[i].enemies.pop_back()
	race.integrate(.01,zeros,zeros,no_dash)
	assert(race.pilots[0].enemies.size()==5 and race.pilots[1].enemies.size()==5)
	assert(is_equal_approx(race.pilots[0].spawn,race.pilots[1].spawn))
	race.remaining=.01
	race.integrate(.02,zeros,zeros,no_dash)
	race.menu_action(1)
	assert(not race.catch_up_pressure and race.wins==[1,0] and race.rounds_played==1)
	race.open_setup()
	assert(race.click_at(race.PRESSURE_BOX.get_center()) and race.catch_up_pressure)
	race.setup_action(3)
	assert(race.wins==[0,0] and race.rounds_played==0)
	race.toggle_pause()
	race.menu_action(0)
	await process_frame
	assert(ui.state=="hangar")
	ui.queue_free()
	await process_frame
	print("Nightwake Godot local Versus: preflight controller/keyboard, 30/60/120 seconds, three arenas, two-pilot multi-touch, score/surge, respawn, pause, series/rematch and safe return verified.")
	quit()
