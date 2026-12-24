extends SceneTree
const Season=preload("res://scripts/seasonal_events.gd")
const Deck=preload("res://FlightDeck.tscn")
const FS=preload("res://scripts/flight_save.gd")
var g
var checks:=0
var failures:=0
func _initialize(): call_deferred("run")
func ck(ok:bool,detail:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(detail)

func date(year:int,month:int,day:int)->Dictionary:
	return {"year":year,"month":month,"day":day}

func press(prefix:String)->bool:
	for b in g.buttons:
		if b.text.begins_with(prefix):
			b.pressed.emit()
			return true
	return false
func has(fragment:String)->bool:
	return g.ui.get_children().any(func(n): return (n is Label or n is Button) and n.text.contains(fragment))

func run():
	ck(Season.active(date(2026,12,23))=="" and Season.active(date(2026,12,24))=="christmas" and Season.active(date(2026,12,26))=="christmas" and Season.active(date(2026,12,27))=="","Christmas window")
	ck(Season.active(date(2027,10,29))=="" and Season.active(date(2027,10,30))=="halloween" and Season.active(date(2027,10,31))=="halloween" and Season.active(date(2027,11,1))=="","Halloween window")
	ck(Season.easter_day(2027)==date(2027,3,28) and Season.easter_day(2028)==date(2028,4,16),"Gregorian computus")
	ck(Season.active(date(2027,3,25))=="" and Season.active(date(2027,3,26))=="easter" and Season.active(date(2027,3,29))=="easter" and Season.active(date(2027,3,30))=="","Easter Friday-Monday")
	ck(Season.easter_day(2029)==date(2029,4,1) and Season.active(date(2029,4,1))=="" and Season.active(date(2029,3,31))=="easter","April Fools retains priority")
	for item in [[2025,12,14],[2026,12,4],[2027,12,24],[2028,12,12],[2029,12,1],[2030,12,20],[2031,12,9],[2032,11,27],[2034,12,6]]:
		var day:Dictionary=date(item[0],item[1],item[2])
		var start:float=Time.get_unix_time_from_datetime_dict(day)
		ck(Season.hanukkah_start(item[0])==start,"Hanukkah calendar matches Hebcal start %d"%item[0])
		ck(Season.is_hanukkah(day) and Season.is_hanukkah(Time.get_datetime_dict_from_unix_time(int(start+8*86400))) and not Season.is_hanukkah(Time.get_datetime_dict_from_unix_time(int(start+9*86400))),"Nine local civil dates include eight nights %d"%item[0])
	ck(Season.active(date(2026,12,3))=="" and Season.active(date(2026,12,4))=="hanukkah" and Season.active(date(2026,12,12))=="hanukkah","Hanukkah date boundaries")
	ck(Season.active(date(2027,12,24))=="winter" and Season.active(date(2027,12,27))=="hanukkah" and Season.active(date(2028,1,1))=="hanukkah" and Season.active(date(2028,1,2))=="","Combined event and cross-year dates")
	for mode in ["christmas","halloween","easter","hanukkah","winter"]:
		ck(Season.selected(date(2026,8,8),PackedStringArray(["--season="+mode]))==mode,"Command line previews "+mode)
	ck(Season.selected(date(2026,12,24),PackedStringArray(["--season=none"]))=="" and Season.selected(date(2026,12,24),PackedStringArray(["--season=bogus"]))=="christmas","Preview off and invalid fallback")
	var deck=Deck.instantiate()
	g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://seasonal-test-"+str(OS.get_process_id())+".cfg"
	g.online.profile_path="user://seasonal-test-"+str(OS.get_process_id())+"-online.cfg"
	g.polish_nightmare=false
	g.seasonal_event=""
	root.add_child(deck)
	await process_frame
	g.sound=false;g.music=false
	g.set_physics_process(false);g.set_process(false)
	for theme in ["christmas","halloween","hanukkah","winter"]:
		g.seasonal_event=theme;g.hangar()
		ck(has(Season.title(theme).to_upper()) and not has("Easter Egg Hunt"),"Actual hangar theme "+theme)
	g.seasonal_event=""
	g.hangar()
	ck(not has("Easter Egg Hunt") and not has("CHRISTMAS AT NIGHTWAKE"),"Normal hangar does not advertise a holiday")
	ck(Season.accent("")==g.ICE,"Ordinary ICE accent remains identical")
	g.selected_mode="Standard";g.launch(1)
	g.pilots[0].wallet=27
	ck(g.save_flight(),"Existing campaign checkpoint")
	var before:Dictionary=FS.read(g.settings_path,false).duplicate(true)
	var totals:Dictionary=g.archive.profile.totals.duplicate(true)
	g.hangar()
	g.seasonal_event="easter"
	g.hangar()
	ck(has("EASTER AT NIGHTWAKE") and press("Easter Egg Hunt") and g.trials.key=="eggs" and g.run_mode=="Test Range" and g.state=="flight","Actual hangar action launches Easter course")
	ck(g.contract.objects.size()==6 and g.swarm.is_empty() and g.trials.serial==6,"Six active eggs and no training targets")
	ck(g.contract.objects.any(func(egg):return egg.points==50),"A gold egg is visible from the first spawn")
	var first:Dictionary=g.contract.objects[0]
	var first_points:int=first.points
	g.pilots[0].p=first.p
	g.advance(.01)
	ck(g.trials.egg_points==first_points and g.trials.next_gate==1 and g.contract.objects.size()==6 and not g.contract.objects.has(first),"Collects and replenishes a single egg")
	g.advance(.01)
	ck(g.trials.next_gate==1 and g.trials.egg_points==first_points,"Same egg cannot score again")
	g.pause_run()
	var elapsed:float=g.trials.elapsed
	g._physics_process(.5)
	ck(g.trials.elapsed==elapsed and not g.save_flight(),"Pause freezes clock and Test Range preserves checkpoint")
	ck(press("Flight Trials") and has("Easter Egg Hunt"),"Easter course in actual pause menu")
	for b in g.buttons:
		ck(b.position.y+b.size.y<630,"Seasonal course menu buttons fit above footer")
	ck(press("Back to pause"),"Back to pause works")
	g.resume()
	g.trials.elapsed=29.99
	g.advance(.05)
	ck(g.state=="trial_result" and g.trials.result.points==first_points and g.trials.best("eggs")==first_points and g.trials.result.time==30,"Timer ends at exact 30 seconds with weighted score")
	ck(has("Easter Egg Hunt") and has("Saved best"),"Actual result screen has Easter score")
	ck(press("Retry Easter Egg Hunt") and g.trials.egg_points==0 and g.trials.serial==6,"Retry resets eggs and score only")
	ck(g.trials.best("eggs")==first_points and FS.read(g.settings_path,false)==before,"Retry keeps separate best and previous campaign")
	# All eggs are independently weighted; collect every remaining egg with the
	# actual advance path and observe an exact result (no campaign point awards).
	var expected:=0
	var kinds:Dictionary={}
	for i in g.trials.EGG_SITES.size():
		var marker:Dictionary=g.contract.objects[0]
		expected+=int(marker.points)
		kinds[marker.egg_kind]=true
		g.pilots[0].p=marker.p
		g.advance(.01)
	ck(kinds.size()==3 and g.trials.result.count==g.trials.EGG_SITES.size() and g.trials.result.points==expected and g.trials.result.completed,"Collecting all colors finishes with exact weighted result")
	ck(g.score==0 and g.archive.profile.totals==totals and FS.read(g.settings_path,false)==before,"No campaign score/totals/checkpoint change")
	g.hangar();g.selected_mode="Test Range";g.launch(2);g.trials.start("eggs")
	var marker:Dictionary=g.contract.objects[0]
	for pilot in g.pilots: pilot.p=marker.p
	g.advance(.01)
	ck(g.trials.next_gate==1 and g.trials.egg_points==marker.points and g.trials.best("eggs")==0,"Two pilots crossing one egg score once and crew PB differs")
	marker=g.contract.objects[0]
	g.pilots[0].p=marker.p-Vector2(80,0);g.pilots[1].p=g.ARENA_SIZE*.5
	g.pilots[0].a=0;g.pilots[0].boost=.5
	g.advance(.25)
	ck(g.trials.next_gate==2,"Actual dash sweeps through an egg")
	g.trials.start("eggs")
	g.pilots[0].p=g.ARENA_MIN
	g.pilots[0].fog_left=.001
	g.advance(.05)
	ck(g.trials.next_gate==0 and g.trials.penalties==2.0,"Boundary reset cannot teleport through eggs")
	g.hangar();g.seasonal_event="";g.selected_mode="Test Range";g.launch(1)
	g.trials.start("eggs")
	ck(g.trials.key=="","Off-season trial cannot start without preview")
	g.hangar();g.polish_nightmare=true;g.seasonal_event="easter";g.hangar()
	ck(has("POLSKI KOSZMAR") and not has("Easter Egg Hunt"),"Original Polish edition supersedes seasonal theme")
	print("Seasonal event regression: %d checks, %d failures"%[checks,failures])
	deck.queue_free()
	await process_frame
	quit(1 if failures else 0)
