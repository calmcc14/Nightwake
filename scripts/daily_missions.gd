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

func objective_lines(mission:Dictionary,last:Dictionary)->Array[String]:
	var lines:Array[String]=[]
	var scored:int=mission.get("score_goal",0)
	var harvested:int=mission.get("crystals_goal",0)
	if scored>0:lines.append("Score: %s / %d"%["--" if last.is_empty() else str(last.score),scored])
	if harvested>0:lines.append("Crystals recovered: %s / %d"%["--" if last.is_empty() else str(last.crystals),harvested])
	if mission.get("require_win",false):lines.append("Campaign victory: %s"%("Not attempted" if last.is_empty() else "Yes" if last.won else "No"))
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
	line("Credits are earned automatically once per UTC day per pilot.",Vector2(56,503),17,g.MUTED,"rules")
	line("Abandoned flights, online play and practice do not earn mission credits.",Vector2(56,528),17,g.MUTED,"eligible")
	g.button("Back to Ship Cards",Vector2(56,568),300,leave,true).set_meta("daily_action","back")
	g.button("Refresh mission",Vector2(373,568),260,draw).set_meta("daily_action","refresh")
	g.setup_spatial_menu()
	g.cancel_confirmation=leave

func leave():
	game.cards_ui.draw()
