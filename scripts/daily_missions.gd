extends RefCounted
## Rotating, local daily mission briefing. The ShipCards model owns validation
## and the atomic currency ledger; this controller never writes currency directly.
var game
var seat:=0
var latest:Dictionary={}

func _init(g):game=g

func complete_mission(pilot:int, metrics:Dictionary, run_id:String)->bool:
	if pilot<0 or pilot>=4 or run_id.is_empty():return false
	var day:String=game.run_mission_day
	var mission:Dictionary=game.ship_cards.mission()
	if day.is_empty() or day!=mission.get("day",""):return false
	if game.online.mode!=game.online.OFFLINE and not (game.online.mode==game.online.HOST and game.online.running and pilot==0):return false
	var score:int=maxi(0,int(metrics.get("score",0)))
	var crystals:int=maxi(0,int(metrics.get("crystals",0)))
	var won:bool=metrics.get("won",false)==true
	latest[pilot]={"day":day,"score":score,"crystals":crystals,"won":won}
	return game.ship_cards.complete_mission(pilot,run_id,day,score,crystals,won)

func last_completed(pilot:int,day:String)->Dictionary:
	var last:Dictionary=latest.get(pilot,{})
	return last.duplicate(true) if last.get("day","")==day else {}

static func next_reset_countdown(unix_seconds:float)->String:
	# Unix time has UTC whole-day boundaries. The game clock is not used.
	var seconds:=86400-posmod(int(floor(unix_seconds)),86400)
	return "%02d:%02d:%02d"%[int(seconds/3600.0),int((seconds%3600)/60.0),seconds%60]

func reset_caption()->String:
	return "Next reset in "+next_reset_countdown(Time.get_unix_time_from_system())+"  /  UTC midnight"

func tick_reset(caption:Label,shown_day:String):
	if not is_instance_valid(caption) or game.state!="daily_missions":return
	if shown_day!=game.ship_cards.mission().get("day",""):
		# Redraw the actual new objective/claim state, not just the countdown.
		# Keep keyboard/controller focus on the same action through rollover.
		var focused:Control=game.get_viewport().gui_get_focus_owner()
		var action:String=focused.get_meta("daily_action","") if is_instance_valid(focused) else ""
		draw()
		if not action.is_empty():game.focus_menu_control("daily_action",action)
		return
	caption.text=reset_caption()

func numeric_progress(name:String,goal:int,actual:int,has_result:bool)->String:
	var remaining:=maxi(0,goal-actual)
	return "%s: %s / %d   |   %s"%[name,str(actual) if has_result else "--",goal,"Met" if remaining==0 else "Need %d more"%remaining]

func objective_lines(mission:Dictionary,last:Dictionary)->Array[String]:
	var lines:Array[String]=[]
	var scored:int=mission.get("score_goal",0)
	var harvested:int=mission.get("crystals_goal",0)
	var has_result:=not last.is_empty()
	# Co-op uses the actual shared flight score; recovered crystals belong to
	# this pilot. Neither metric is a live reading or accumulating daily total.
	if scored>0:lines.append(numeric_progress("Flight score",scored,int(last.get("score",0)),has_result))
	if harvested>0:lines.append(numeric_progress("Your crystals",harvested,int(last.get("crystals",0)),has_result))
	if mission.get("require_win",false):
		lines.append("Campaign victory: "+("Yes   |   Met" if last.get("won",false) else "No   |   Win required" if has_result else "--   |   Win required"))
	return lines

func show(pilot:=0):
	if game.online.running or game.online.mode!=game.online.OFFLINE:return
	if pilot<0 or pilot>=4:return
	if game.state not in ["ship_cards","daily_missions","hangar"]:return
	seat=pilot
	draw()

func line(value:String,point:Vector2,size:int,tint:Color,tag:String):
	var caption:Label=game.caption(value,point,size,tint,false)
	caption.set_meta("daily_label",tag)
	return caption

func draw():
	var g=game
	var mission:Dictionary=g.ship_cards.mission()
	var day:String=mission.get("day","")
	var snapshot:Dictionary=g.ship_cards.snapshot(seat)
	var claimed:bool=g.ship_cards.mission_claimed(seat,day)
	var last:=last_completed(seat,day)
	g.state="daily_missions"
	g.draw_menu_background(.95)
	line("Daily Missions",Vector2(56,61),43,g.WHITE,"title")
	line("PILOT %02d   /   %s UTC   /   Resets at 00:00 UTC"%[seat+1,day],Vector2(57,121),17,g.MUTED,"day")
	var reset:Label=line(reset_caption(),Vector2(57,144),16,g.ICE,"reset")
	# The timer belongs to the label, so leaving/redrawing this menu frees it.
	var timer:=Timer.new()
	timer.wait_time=1.0
	reset.add_child(timer)
	timer.timeout.connect(tick_reset.bind(reset,day))
	timer.start()
	g.menu_card(Rect2(56,167,1039,321),g.GOLD if claimed else g.ICE)
	line(mission.get("description","Today's mission"),Vector2(78,184),22,g.WHITE,"description")
	line("Reward: %d mission credits"%int(mission.get("reward",0)),Vector2(78,224),19,g.GOLD,"reward")
	line("Balance: %d mission credits"%int(snapshot.get("credits",0)),Vector2(78,256),19,g.ICE,"balance")
	line("CLAIMED TODAY" if claimed else "Complete in one eligible campaign flight",Vector2(78,297),20,g.GOLD if claimed else g.WHITE,"status")
	line("Latest eligible completed flight this session:",Vector2(78,334),17,g.MUTED,"progress")
	var y:=363
	for value in objective_lines(mission,last):
		line(value,Vector2(78,y),19,g.ICE,"objective")
		y+=29
	line("Credits are earned once per UTC day per pilot in eligible solo, local and online co-op flights.",Vector2(56,503),16,g.MUTED,"rules")
	line("Abandoned flights, fixed-score formats and practice do not count. Co-op uses shared flight score and your crystals.",Vector2(56,528),16,g.MUTED,"eligible")
	g.button("Back to Ship Cards",Vector2(56,568),300,leave,true).set_meta("daily_action","back")
	g.button("Refresh mission",Vector2(373,568),260,draw).set_meta("daily_action","refresh")
	g.button("Lifetime milestones",Vector2(650,568),320,show_milestones).set_meta("daily_action","milestones")
	g.setup_spatial_menu()
	g.cancel_confirmation=leave

func show_milestones():
	draw_milestones()

func draw_milestones(note: String=""):
	var g=game
	var progress: Dictionary=g.ship_cards.mission_milestones(seat)
	var balance: int=g.ship_cards.snapshot(seat).credits
	g.state="daily_missions"
	g.draw_menu_background(.95)
	line("Lifetime mission milestones",Vector2(56,55),39,g.WHITE,"title")
	line("PILOT %02d   /   %d mission days completed   /   %d credits"%[seat+1,progress.completed,balance],Vector2(56,114),20,g.ICE,"milestone_total")
	line("Earn bonus credits at your own pace. No streaks or expiry.",Vector2(56,147),18,g.MUTED,"milestone_rules")
	var y:=186
	for goal in g.ship_cards.MILESTONE_REWARDS:
		var reward:int=g.ship_cards.MILESTONE_REWARDS[goal]
		var claimed:bool=progress.claimed.has(goal)
		var eligible:bool=progress.completed>=goal
		g.menu_card(Rect2(56,y,1039,70),g.GOLD if claimed else g.ICE)
		line("%d mission days   /   +%d credits"%[goal,reward],Vector2(78,y+10),21,g.WHITE,"milestone_%d"%goal)
		line("CLAIMED" if claimed else "%d / %d completed"%[mini(progress.completed,goal),goal],Vector2(78,y+39),16,g.GOLD if claimed else g.MUTED,"milestone_status_%d"%goal)
		var b:Button=g.button("Claim bonus" if not claimed else "Claimed",Vector2(815,y+12),260,claim_milestone.bind(goal),eligible and not claimed)
		b.disabled=claimed or not eligible or g.ship_cards.read_only or balance+reward>g.ship_cards.MAX_CREDITS
		b.set_meta("daily_action","claim_%d"%goal)
		y+=83
	line(note,Vector2(56,524),16,g.ICE,"milestone_note")
	g.button("Back to Daily Missions",Vector2(56,568),335,draw,true).set_meta("daily_action","back_milestones")
	g.setup_spatial_menu()
	g.cancel_confirmation=draw

func claim_milestone(goal:int):
	var ok:bool=game.ship_cards.claim_mission_milestone(seat,goal)
	draw_milestones("Bonus credited. Spend it on cards or Workshop stamps." if ok else "Could not claim bonus; your balance has not changed.")

func leave():
	game.cards_ui.draw()
