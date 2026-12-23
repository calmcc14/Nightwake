extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
const CardModel=preload("res://scripts/ship_cards.gd")
var g
var view:SubViewport
var failures:=0
var cases:=0

func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	cases+=1
	if not ok:failures+=1;push_error(msg)
func label(tag:String)->Label:
	for n in g.ui.get_children():
		if n is Label and n.get_meta("daily_label","")==tag:return n
	return null
func action(tag:String)->Button:
	for b in g.buttons:
		if b.get_meta("daily_action","")==tag:return b
	return null
func click(b:Button):
	if b==null:return
	var where:=b.get_global_transform_with_canvas()*(b.size*.5)
	var e:=InputEventMouseButton.new();e.position=where;e.global_position=where;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true;view.push_input(e,true)
	e=e.duplicate();e.pressed=false;view.push_input(e,true)
func run():
	var deck=Deck.instantiate()
	g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://daily-ui-%d.cfg"%OS.get_process_id()
	g.online.profile_path=g.settings_path+".online"
	root.add_child(deck)
	view=deck.game_viewport
	g.set_physics_process(false);g.set_process(false);g.sound=false;g.music=false
	await process_frame
	g.cards_ui.open();g.cards_ui.switch_seat(1);g.cards_ui.open_missions()
	await process_frame
	check(g.state=="daily_missions" and g.daily_missions.seat==1,"Collection opens Daily Missions for selected pilot")
	var mission:Dictionary=CardModel.mission()
	check(label("day")!=null and mission.day in label("day").text and "00:00 UTC" in label("day").text,"UTC reset and today's date visible")
	check(label("description")!=null and label("description").text==mission.description,"Current real model objective is visible")
	check(label("reward").text=="Reward: %d mission credits"%mission.reward,"Exact model reward displayed")
	check(label("balance").text=="Balance: 0 mission credits","Fresh seat balance zero")
	check("Complete in one eligible" in label("status").text,"Unclaimed single-run objective")
	for n in g.ui.get_children():
		if n is Label and n.has_meta("daily_label"):
			var width:float=n.get_theme_font("font").get_string_size(n.text,HORIZONTAL_ALIGNMENT_LEFT,-1,n.get_theme_font_size("font_size")).x
			check(n.position.x+width<=1136 and n.position.y+n.get_minimum_size().y<=640,"Daily label fits: "+n.text)
	check(not g.daily_missions.complete_mission(1,{"score":1000,"crystals":40,"won":true},"no-day"),"Missing launch day rejected")
	g.run_mission_day="2000-01-01"
	check(not g.daily_missions.complete_mission(1,{"score":1000,"crystals":40,"won":true},"yesterday"),"Stale launch day cannot award today's mission")
	g.run_mission_day=mission.day
	# Deterministic completed-result test fixture; FlightDeck finish-hook regression
	# separately verifies gameplay eligibility and true completion/defeat.
	check(not g.daily_missions.complete_mission(1,{"score":10,"crystals":0,"won":false},"below-goal"),"Unmet mission pays nothing")
	check(g.daily_missions.last_completed(1,mission.day).score==10,"Latest eligible attempt recorded for screen")
	check(g.daily_missions.last_completed(1,"2000-01-01").is_empty(),"Previous UTC day progress hidden")
	check(g.daily_missions.complete_mission(1,{"score":1000,"crystals":40,"won":true},"qualifying"),"Eligible objective earns mission credit")
	check(not g.daily_missions.complete_mission(1,{"score":1000,"crystals":40,"won":true},"repeat"),"Same UTC day can't earn twice")
	check(g.ship_cards.snapshot(0).credits==0 and g.ship_cards.snapshot(1).credits==mission.reward,"Only selected seat ledger changes")
	check(CardModel.new(g.settings_path).snapshot(1).credits==mission.reward,"Credit persists in fresh model")
	click(action("refresh"));await process_frame
	check(label("status").text=="CLAIMED TODAY" and label("balance").text=="Balance: %d mission credits"%mission.reward,"Claim and balance refresh visibly")
	check(g.ship_cards.buy(1,"Scout"),"Credits buy card from same atomic ledger")
	click(action("refresh"));await process_frame
	check(label("balance").text=="Balance: 0 mission credits" and label("status").text=="CLAIMED TODAY","Purchase spends credit without allowing re-claim")
	click(action("back"));await process_frame
	check(g.state=="ship_cards" and g.cards_ui.seat==1,"Back returns to same collection seat")
	print("DAILY MISSIONS: %d checks, %d failures"%[cases,failures])
	quit(1 if failures else 0)
