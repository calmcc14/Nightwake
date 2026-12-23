extends SceneTree
const Cards=preload("res://scripts/ship_cards.gd")
var cases:=0
var failures:=0

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
	cases+=1
	if not ok:
		failures+=1
		push_error(label)

func day_after(day:String,delta:int)->String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(day+"T00:00:00"))+86400*delta)

func run():
	# Every pre-expansion day follows the original modulo-three schedule,
	# including the last legacy day and dates in stored mission receipts.
	var old_templates: Array=[
		["Flight Score: finish with 600 points",600,0,false],
		["Crystal Sweep: collect 20 crystals in a flight",0,20,false],
		["Victory Run: win with 500 points",500,0,true]
	]
	for day in ["1970-01-01","2000-02-29","2026-12-21","2026-12-22","2026-12-23"]:
		var old:Dictionary=Cards.mission(day)
		var index:=posmod(int(Time.get_unix_time_from_datetime_string(day+"T00:00:00")/86400.0),3)
		check([old.description,old.score_goal,old.crystals_goal,old.require_win]==old_templates[index] and old.day==day and old.reward==Cards.MISSION_REWARD,"Legacy UTC objective preserved: "+day)

	var expected: Array=[
		[300,10,false],[600,0,false],[0,12,true],[0,20,false],
		[450,15,false],[500,0,true],[600,20,true]
	]
	var seen:Array=[]
	for offset in expected.size():
		var day:=day_after("2026-12-24",offset)
		var mission:Dictionary=Cards.mission(day)
		check([mission.score_goal,mission.crystals_goal,mission.require_win]==expected[offset],"Expanded goal matches: "+day)
		check(mission.day==day and mission.reward==3 and mission.description not in seen,"Distinct advertised objective with unchanged reward: "+day)
		seen.append(mission.description)
		check(Cards._mission_met(mission,mission.score_goal,mission.crystals_goal,true),"Exact thresholds qualify: "+day)
		if mission.score_goal>0:
			check(not Cards._mission_met(mission,mission.score_goal-1,mission.crystals_goal,true),"Missing score alone rejects: "+day)
		if mission.crystals_goal>0:
			check(not Cards._mission_met(mission,mission.score_goal,mission.crystals_goal-1,true),"Missing crystals alone rejects: "+day)
		check(Cards._mission_met(mission,mission.score_goal,mission.crystals_goal,false)==not mission.require_win,"Victory gate matches data: "+day)
		var repeated:Dictionary=Cards.mission(day_after(day,7))
		check([repeated.description,repeated.score_goal,repeated.crystals_goal,repeated.require_win]==[mission.description,mission.score_goal,mission.crystals_goal,mission.require_win],"Deterministic seven-day recurrence: "+day)
		mission.score_goal=999999
		check(Cards.mission(day).score_goal==expected[offset][0],"Caller cannot mutate canonical objective: "+day)
	check(Cards.mission("2026-12-23").description!=Cards.mission("2026-12-24").description,"Transition never repeats final legacy objective")
	check(Cards.mission("2026-12-30").description!=Cards.mission("2026-12-31").description,"Cycle boundary rotates")
	check(Cards.mission("2026-12-32").is_empty() and Cards.mission("2027-02-29").is_empty(),"Bad dates still rejected")
	check(not Cards.mission("2028-02-29").is_empty(),"Leap day in expanded schedule valid")
	check(not Cards._mission_met({},9000,9000,true),"No objective can never be credited")

	# Real ledger still tracks the launch date and rewards only current UTC day.
	var today:=Time.get_date_string_from_system(true)
	var current:Dictionary=Cards.mission(today)
	check(current==Cards.mission(),"Default and explicit UTC dates agree")
	var path:="user://rotation-%d.cfg"%OS.get_process_id()
	var ledger:=Cards.new(path)
	check(not ledger.complete_mission(0,"yesterday",day_after(today,-1),9999,9999,true),"Stale launch date cannot mint current mission reward")
	check(not ledger.complete_mission(0,"tomorrow",day_after(today,1),9999,9999,true),"Future launch date cannot mint credit")
	check(ledger.complete_mission(0,"run-a",today,current.score_goal,current.crystals_goal,true),"Current UTC exact goal earns credit")
	check(not ledger.complete_mission(0,"run-b",today,9999,9999,true),"No repeat claim with another flight")
	check(ledger.complete_mission(1,"run-a",today,current.score_goal,current.crystals_goal,true),"Same crew flight can qualify an independent seat")
	var cold:=Cards.new(path)
	check(cold.snapshot(0).credits==3 and cold.snapshot(1).credits==3 and cold.snapshot(2).credits==0,"Reward persists and is seat isolated")
	check(cold.mission_claimed(0,today) and not cold.complete_mission(0,"run-a",today,9999,9999,true),"Cold reload cannot re-mint claimed receipt")
	print("DAILY MISSION ROTATION: %d checks, %d failures"%[cases,failures])
	quit(1 if failures else 0)
