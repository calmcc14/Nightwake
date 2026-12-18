extends "res://tests/online_regression.gd"
## Three separate local profiles using an actual ENet host and two simultaneous guests.
var leaked_private:=false
var observed:=0

func inspect_phase(_rev:int,payload:Dictionary):
	if not payload.has("pilots"):return
	observed+=1
	if var_to_str(payload).contains("LOCAL_ARCHIVE_MARKER"): leaked_private=true
	for i in payload.pilots.size():
		if i==payload.pilot: continue
		for field in ["collection_stats","last_hits","damage_sources","mastery","revives_done"]:
			if payload.pilots[i].has(field): leaked_private=true
		if payload.pilots[i].has("unlocked_pets"): leaked_private=true
		if payload.state!="shop":
			for key in ["blueprints","collection_items","wishlist","pet_owned"]:
				if payload.pilots[i].has(key):leaked_private=true

func goal(g,target:String,bank:int,project:int)->bool:
	var s:Dictionary=g.archive.goal_progress()
	return s.get("key")==target and s.get("banked")==bank and s.get("projected")==project

func receipt_has(g,name_key:String)->bool:
	return g.archive.new_reward_rows.any(func(row):return row.get("achievement")==name_key)

func _run_checks():
	var host=make_deck("ReceiptLead")
	var wing=make_deck("ReceiptWing")
	var third=make_deck("ReceiptThird")
	var devices=[host,wing,third]
	var pins=["Breakaway","Shiny things","Paid in scrap"]
	var metrics=["dashes","crystals","purchases"]
	var banks=[18,43,4]
	for i in 3:
		var d=devices[i]
		d.archive.profile.totals={metrics[i]:banks[i]}
		d.archive.profile.trophies["LOCAL_ARCHIVE_MARKER_"+str(i)]={"local":true}
		check(d.archive.track_goal(pins[i]),"Private pin is accepted for device "+str(i))
		if i>0: d.online.phase_received.connect(inspect_phase)
	host.online_menu.host_address="127.0.0.1"
	host.online_menu.host_port=str(41500+OS.get_process_id()%7000)
	host.online_menu._host()
	wing.online.join_invite(host.online.invite_code())
	if not await wait_for(func():return wing.online.has_partner()):check(false,"First guest joined");_done();return
	third.online.join_invite(host.online.invite_code())
	if not await wait_for(func():return host.online.guests.size()==2 and third.online.has_partner() and wing.online.roster.size()==3):check(false,"Three distinct peers joined");_done();return
	for d in [wing,third]: d.online_refresh_loadout(true)
	if not await wait_for(host.online_can_launch):check(false,"Both guests ready");_done();return
	host.launch(3)
	if not await wait_for(func():return wing.state=="flight" and third.state=="flight"):check(false,"Both joined same flight");_done();return
	var slots=[0,wing.online_pilot,third.online_pilot]
	check(slots[1]!=slots[2],"Each remote peer controls a distinct seat")
	for i in 3:
		var slot:int=slots[i]
		var d=devices[i]
		check(goal(d,pins[i],banks[i],banks[i]),"Fresh flight has only its device's bank and pin")
		# Simulate exactly two authoritative gameplay awards; these are production counters, not local archive edits.
		for n in 2: host.collection_count(host.pilots[slot],metrics[i])
	host.kills=13;host.best_chain=6
	check(await wait_for(func(): return goal(host,pins[0],18,20) and goal(wing,pins[1],43,45) and goal(third,pins[2],4,6)),"Distinct owner-only counts update all three live estimates without a dock or pause")
	check(await wait_for(func():return wing.kills==13 and third.best_chain==6),"Shared team milestones are current between phase changes")
	var currency:Dictionary=third.archive.profile.totals.duplicate(true)
	# Suspending and restoring must not bank any estimate or send the host's pin to another profile.
	host.suspend_flight()
	if not await wait_for(func():return wing.state=="online_lobby" and third.state=="online_lobby"):check(false,"Crew suspended");_done();return
	for d in [wing,third]:d.online_refresh_loadout(true)
	if not await wait_for(host.online_can_launch):check(false,"Crew can restore");_done();return
	host.restore_flight(host.online_checkpoint())
	check(await wait_for(func():return wing.state=="flight" and third.state=="flight" and goal(wing,pins[1],43,45) and goal(third,pins[2],4,6)),"Exact checkpoint reseats both guests and preserves local-only pins and unbanked progress")
	check(third.archive.profile.totals==currency,"Pause/restore never commits tracked progress")
	host.pause_run()
	check(await wait_for(func():return wing.state=="pause" and third.state=="pause"),"Local projection visible during shared pause")
	for i in 3:
		var d=devices[i]
		check(d.archive.tracked_goal()==pins[i] and d.archive.profile.totals.get(metrics[i])==banks[i],"Pause does not share or advance local lifetime progress")
	host.resume();host.finish(false)
	if not await wait_for(func():return wing.state=="results" and third.state=="results"):check(false,"All peers finish");_done();return
	for i in 3:
		var d=devices[i]
		check(d.archive.tracked_goal().is_empty() and d.archive.profile.totals.get(metrics[i])==banks[i]+2,"Only a completed run clears each earned pin and banks the owner's totals")
		for j in 3:
			check(receipt_has(d,pins[j])==(i==j),"Personal receipt cannot claim teammate's achievement")
		check(receipt_has(d,"First sparks") and receipt_has(d,"Quick draw"),"Shared combat and chain reward still belongs to each crew member")
		var controls=d.buttons.filter(func(b):return b.get_meta("open_reward_receipt",false))
		check(controls.size()==1,"Only one new receipt entry is shown")
		if controls.size()==1: controls[0].pressed.emit()
		check(d.state=="reward_receipt","Each device can inspect its own receipt")
	var rev:int=host.flight_network.revision
	host.flight_network.sync_phase()
	check(rev==host.flight_network.revision and wing.state=="reward_receipt" and third.state=="reward_receipt","Browsing local receipts never creates a phantom phase or closes another pilot's view")
	host.archive.close_receipt();host.flight_network.sync_phase()
	await create_timer(.12).timeout
	check(wing.state=="reward_receipt" and third.state=="reward_receipt" and wing.archive.profile.log.size()==1 and third.archive.profile.log.size()==1,"Closing one receipt does not clear another or bank a second result")
	for i in 3:
		var archived=load("res://scripts/pilot_archive.gd").new(devices[i])
		check(archived.profile.log.size()==1 and archived.profile.achievements.has(pins[i]) and not archived.profile.achievements.has(pins[(i+1)%3]),"Each profile reloads only its own result and unlocks")
	check(not leaked_private and observed>=6,"Reliable phase packets contain no other seat's private run counters, damage history, or stored archive markers")
	host.online.close()
	_done()
