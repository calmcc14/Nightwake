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
	race.integrate(3.01,[Vector2.ZERO,Vector2.ZERO],[Vector2.ZERO,Vector2.ZERO],[false,false])
	assert(race.mode=="live")
	assert(race.remaining==60)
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
	race.menu_action(1)
	assert(race.mode=="countdown" and race.remaining==60 and race.pilots[0].score==0)
	race.integrate(3.01,zeros,zeros,no_dash)
	race.remaining=.05
	race.integrate(.07,zeros,zeros,no_dash)
	assert(race.mode=="results" and race.winner==-1)
	race.menu_action(0)
	await process_frame
	assert(ui.state=="hangar")
	ui.queue_free()
	await process_frame
	print("Nightwake Godot local Versus: hangar entry, fair spawns, scoring, 1/40/80/120 surge, dash, respawn, pause, cutoff, win, draw, rematch, and safe return verified.")
	quit()
