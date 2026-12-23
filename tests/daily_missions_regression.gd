extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
const CardModel=preload("res://scripts/ship_cards.gd")
const Daily=preload("res://scripts/daily_missions.gd")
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
func named_button(title:String)->Button:
	for b in g.buttons:
		if b.text==title:return b
	return null
func press_pad(index:int):
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.device=21;e.button_index=index;e.pressed=down
		root.push_input(e)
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
	var collection:=named_button("Card Collection")
	check(collection!=null,"Actual Hangar exposes collection")
	collection.grab_focus();press_pad(JOY_BUTTON_A)
	check(g.state=="ship_cards","Controller opens actual Hangar collection")
	click(named_button(">"));await process_frame
	check(g.cards_ui.seat==1,"Pointer selects second local pilot")
	var daily_button:=named_button("Daily missions")
	daily_button.grab_focus();press_pad(JOY_BUTTON_A)
	await process_frame
	check(g.state=="daily_missions" and g.daily_missions.seat==1,"Collection opens Daily Missions for selected pilot")
	var mission:Dictionary=CardModel.mission()
	check(label("day")!=null and mission.day in label("day").text and "00:00 UTC" in label("day").text,"UTC reset and today's date visible")
	check(label("description")!=null and label("description").text==mission.description,"Current real model objective is visible")
	check(label("reward").text=="Reward: %d mission credits"%mission.reward,"Exact model reward displayed")
	check("online co-op" in label("rules").text and "Abandoned" in label("eligible").text and "practice" in label("eligible").text,"Ordinary online co-op eligibility and exclusions accurately visible")
	check("shared flight score and your crystals" in label("eligible").text,"Shared team score and personal crystal count distinguished")
	var epoch:=Time.get_unix_time_from_datetime_string("2026-12-24T00:00:00")
	check(Daily.next_reset_countdown(epoch)=="24:00:00" and Daily.next_reset_countdown(epoch-1.0)=="00:00:01" and Daily.next_reset_countdown(epoch+3661.0)=="22:58:59","Deterministic UTC midnight countdown boundaries")
	check(label("reset")!=null and label("reset").text.begins_with("Next reset in ") and "UTC midnight" in label("reset").text,"Visible reset countdown")
	var reset_label:=label("reset")
	reset_label.text="test countdown"
	await create_timer(1.2).timeout
	check(label("reset")==reset_label and reset_label.text.begins_with("Next reset in "),"Countdown timer updates without rebuilding menu")
	action("refresh").grab_focus()
	var old_reset_id:=reset_label.get_instance_id()
	g.daily_missions.tick_reset(reset_label,"2000-01-01");await process_frame
	check(label("reset").get_instance_id()!=old_reset_id and mission.day in label("day").text and view.gui_get_focus_owner()==action("refresh"),"Rollover redraw uses new actual day and preserves selected controller action")
	var both:Dictionary={"score_goal":600,"crystals_goal":20,"require_win":true}
	var lines:Array[String]=g.daily_missions.objective_lines(both,{})
	check(lines.size()==3 and lines[0].contains("Need 600 more") and lines[1].contains("Need 20 more") and lines[2].contains("Win required"),"No completed result shows unmet score, crystal and victory goals")
	lines=g.daily_missions.objective_lines(both,{"score":450,"crystals":12,"won":false})
	check("450 / 600" in lines[0] and "Need 150 more" in lines[0] and "12 / 20" in lines[1] and "Need 8 more" in lines[1] and "No" in lines[2],"Exact remaining goals from latest personal result and shared score")
	lines=g.daily_missions.objective_lines(both,{"score":900,"crystals":21,"won":true})
	check(lines.all(func(value):return "Met" in value) and not lines.any(func(value):return "Need" in value),"Exceeded goals clamp remaining values and report victory met")
	for offset in range(7):
		var future_date:=Time.get_date_string_from_unix_time(int(epoch)+offset*86400)
		var future:Dictionary=CardModel.mission(future_date)
		var description_label:=label("description")
		var desc_width:float=description_label.get_theme_font("font").get_string_size(future.description,HORIZONTAL_ALIGNMENT_LEFT,-1,description_label.get_theme_font_size("font_size")).x
		check(desc_width<=995 and g.daily_missions.objective_lines(future,{}).size()<=3,"Mission description and requirements fit for "+future_date)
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
	check(g.daily_missions.last_completed(0,mission.day).is_empty(),"Latest completed flight remains isolated by pilot")
	check(g.daily_missions.last_completed(1,"2000-01-01").is_empty(),"Previous UTC day progress hidden")
	click(action("refresh"));await process_frame
	var objective_text:Array[String]=[]
	for n in g.ui.get_children():
		if n is Label and n.get_meta("daily_label","")=="objective":objective_text.append(n.text)
	check(objective_text==g.daily_missions.objective_lines(mission,g.daily_missions.last_completed(1,mission.day)),"Menu renders exact latest completed result, not fabricated live metrics")
	check(g.daily_missions.complete_mission(1,{"score":1000,"crystals":40,"won":true},"qualifying"),"Eligible objective earns mission credit")
	check(not g.daily_missions.complete_mission(1,{"score":1000,"crystals":40,"won":true},"repeat"),"Same UTC day can't earn twice")
	check(g.ship_cards.snapshot(0).credits==0 and g.ship_cards.snapshot(1).credits==mission.reward,"Only selected seat ledger changes")
	check(CardModel.new(g.settings_path).snapshot(1).credits==mission.reward,"Credit persists in fresh model")
	click(action("refresh"));await process_frame
	check(label("status").text=="CLAIMED TODAY" and label("balance").text=="Balance: %d mission credits"%mission.reward,"Claim and balance refresh visibly")
	check(g.ship_cards.buy(1,"Scout"),"Credits buy card from same atomic ledger")
	click(action("refresh"));await process_frame
	check(label("balance").text=="Balance: 0 mission credits" and label("status").text=="CLAIMED TODAY","Purchase spends credit without allowing re-claim")
	# A validated historical fixture represents two completed non-consecutive
	# mission days. Today's actual reward already exists from the tests above.
	var ledger:Dictionary=g.ship_cards._data.duplicate(true)
	ledger.seats[1].missions["2000-01-01"]="historic-1"
	ledger.seats[1].missions["2000-02-11"]="historic-2"
	check(g.ship_cards._commit(ledger),"Valid two-day historical fixture")
	check(g.ship_cards.prepare_trade(1,"milestone-pending","Scout","Anvil","friend",true),"Pending card transfer fixture")
	var stale:=CardModel.new(g.settings_path)
	check(g.ship_cards.mission_milestones(1).completed==3 and not g.ship_cards.claim_mission_milestone(0,3),"Lifetime count is seat-specific")
	click(action("milestones"));await process_frame
	check(label("milestone_total").text.contains("3 mission days completed") and label("milestone_rules").text.contains("No streaks or expiry"),"Lifetime milestone screen reachable and non-expiring")
	check(not action("claim_3").disabled and action("claim_7").disabled,"Only qualifying milestone enabled")
	click(action("claim_3"));await process_frame
	check(action("claim_3").disabled and label("milestone_status_3").text=="CLAIMED","Claim visibly completes")
	check(g.ship_cards.snapshot(1).credits==3 and not g.ship_cards.claim_mission_milestone(1,3),"Exactly-once bonus")
	check(not stale.claim_mission_milestone(1,3),"Stale instance cannot re-claim bonus")
	var cold:=CardModel.new(g.settings_path)
	check(cold.mission_milestones(1).claimed.has(3) and cold.snapshot(1).credits==3 and cold.mission_claimed(1,mission.day),"Milestone and daily ledger survive reload")
	check(cold.trade_state("milestone-pending")=="prepared" and cold.pending_trades(1).size()==1 and cold.snapshot(1).counts.Scout==0,"Pending trade preserved unchanged")
	check(not cold.claim_mission_milestone(1,7) and not cold.claim_mission_milestone(1,4),"Reject unmet and unknown threshold")
	click(action("back_milestones"));await process_frame
	check(label("balance").text=="Balance: 3 mission credits" and label("status").text=="CLAIMED TODAY","Back returns to original daily mission without changing today's receipt")
	press_pad(JOY_BUTTON_B);await process_frame
	check(g.state=="ship_cards" and g.cards_ui.seat==1,"Controller Back returns to same collection seat")
	print("DAILY MISSIONS: %d checks, %d failures"%[cases,failures])
	quit(1 if failures else 0)
