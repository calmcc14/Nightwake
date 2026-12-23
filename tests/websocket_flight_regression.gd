extends "res://tests/online_regression.gd"
## Real three-peer independent profile ledgers and authority phase transport.
var packets:Dictionary={}
var bad_packet:=false

func record_packet(_revision:int,p:Dictionary,name:String):
	if not p.has("pilots"):return
	var slot:int=p.pilot
	for i in p.pilots.size():
		var row:Dictionary=p.pilots[i]
		if i!=slot and (row.has("_card_binding") or row.has("_card_result")):bad_packet=true
	if p.state=="results" and p.pilots[slot].has("_card_result"):
		packets[name]=p.pilots[slot]._card_result.duplicate(true)

func count(deck,key:String,seat:=0)->int:return deck.ship_cards.snapshot(seat).counts.get(key,0)
func ready(d):
	d.online_refresh_loadout(true)
func seed_cards(d):
	for key in d.ShipCards.KEYS:check(d.ship_cards.award(0,"badge-"+key,key),"Fixture earns "+key)
	check(d.ship_cards.redeem(0,"founder") and d.ship_cards.redeem(0,"veteran"),"Both earned badges redeemed")
	for key in ["Interceptor","Firefly","Bastion"]:check(d.ship_cards.award(0,"equip-"+key,key),"Fixture duplicate "+key)
	check(d.ship_cards.equip(0,["Interceptor","Firefly","Bastion"]),"Three distinct veteran cards equipped")

func _run_checks():
	var host=make_deck("CardLead")
	var guest=make_deck("CardWing")
	var third=make_deck("CardThree")
	var players=[host,guest,third]
	for d in players:
		test_files.append(d.settings_path+".shipcards")
		d.best=1000
		d.archive.profile.unlocks["hull/Firefly"]=true
		d.archive.profile.unlocks["hull/Bastion"]=true
	seed_cards(guest)
	host.rig="Interceptor";guest.rig="Firefly";third.rig="Bastion"
	guest.online.phase_received.connect(record_packet.bind("guest"))
	third.online.phase_received.connect(record_packet.bind("third"))
	host.online_menu.host_address="127.0.0.1";host.online_menu.host_port=str(43500+OS.get_process_id()%6800)
	check(host.online.host_websocket("127.0.0.1",int(host.online_menu.host_port)),"Open WebSocket host")
	guest.online.join_invite(host.online.invite_code())
	if not await wait_for(func():return guest.online.has_partner()):check(false,"Guest joined");_done();return
	third.online.join_invite(host.online.invite_code())
	if not await wait_for(func():return guest.online.roster.size()==3 and third.online.roster.size()==3):check(false,"Three peers in lobby");_done();return
	ready(guest);ready(third)
	if not await wait_for(host.online_can_launch):check(false,"Ready crew");_done();return
	host.launch(3)
	if not await wait_for(func():return guest.state=="flight" and third.state=="flight"):check(false,"Launch all peers");_done();return
	host.set_physics_process(false)
	var snapshot = []
	guest.online.frame_received.connect(func(rev,data):snapshot.append([rev,data]))
	host.set_physics_process(true)
	check(await wait_for(func():return not snapshot.is_empty()),"WS channel two real snapshot received")
	host.set_physics_process(false)
	guest.online.send_input(host.online._flight_revision,Vector2.RIGHT,Vector2.RIGHT,false,false)
	check(await wait_for(func():return host.online.has_fresh_controls(guest.online_pilot)),"WS channel one input received")
	var gs:int=guest.online_pilot
	var ts:int=third.online_pilot
	check(gs>0 and ts>0 and gs!=ts,"Two guests have distinct remote slots")
	var token:String=host.run_card_token
	check(not token.is_empty() and guest.flight_network._guest_card_run.get("run","")==token and third.flight_network._guest_card_run.get("run","")==token,"Host start binds exact run to both private profiles")
	check(host.pilots[gs].get("ship_cards_equipped",[])==["Bastion","Firefly","Interceptor"] and host.pilots[gs].get("ship_card_badge",false) and host.pilots[gs].get("ship_card_veteran_badge",false),"Host applies bounded guest-selected veteran perks and both badges")
	check(host.pilots[ts].get("ship_cards_equipped",[]).is_empty() and not host.pilots[ts].get("ship_card_badge",false),"Other guest gains none of selected guest's perks")
	check(not bad_packet,"Only own row carries binding")
	var malformed:Dictionary={"binding":guest.flight_network._guest_card_run.duplicate(true),"score":int(guest.score),"crystals":0,"cleared":true,"defeat":false}
	malformed.binding.profile=third.online.profile_id
	check(guest.flight_network._guest_card_receipt(malformed,gs,true)=={"card":"","mission":false},"Wrong recipient profile rejected")
	malformed.binding=guest.flight_network._guest_card_run.duplicate(true)
	check(guest.flight_network._guest_card_receipt(malformed,gs,true)=={"card":"","mission":false},"Premature victory rejected against nonwinning frame")
	# Preserve actual authoritative host checkpoint and reconnect the same group.
	host.suspend_flight()
	if not await wait_for(func():return guest.state=="online_lobby" and third.state=="online_lobby"):check(false,"Suspended to lobby");_done();return
	ready(guest);ready(third)
	if not await wait_for(host.online_can_launch):check(false,"Ready after suspend");_done();return
	var checkpoint:Dictionary=host.online_checkpoint()
	check(checkpoint.get("run_card_token","")==token,"Checkpoint preserves eligible run token")
	if checkpoint.is_empty():_done();return
	host.restore_flight(checkpoint)
	if not await wait_for(func():return guest.state=="flight" and third.state=="flight"):check(false,"Resume crew");_done();return
	check(guest.flight_network._guest_card_run.get("run","")==token and third.flight_network._guest_card_run.get("run","")==token,"Resumed crew binds preserved token")
	gs=guest.online_pilot;ts=third.online_pilot
	var before_guest:=count(guest,"Firefly")
	var before_third:=count(third,"Bastion")
	var before_host:=count(host,"Interceptor")
	host.score=1500
	for slot in host.pilots.size():host.pilots[slot].collection_stats={"crystals":40+slot}
	# Deterministic authoritative completion fixture. Combat tests verify actual Warden.
	host.boss_arrived=true;host.swarm.clear()
	host.finish(true)
	if not await wait_for(func():return guest.state=="results" and third.state=="results"):check(false,"Results shared");_done();return
	check(count(guest,"Firefly")==before_guest+1 and count(third,"Bastion")==before_third+1 and count(host,"Interceptor")==before_host+1,"All participating pilots earn own flown hull")
	var day:String=host.run_mission_day
	for d in players:
		check(d.ship_cards.snapshot(0).credits==d.ShipCards.MISSION_REWARD,"Real authoritative completed mission grants local credits")
		var slot:int=0 if d==host else d.online_pilot
		var latest:Dictionary=d.daily_missions.last_completed(0,day)
		check(latest.get("score",-1)==1500 and latest.get("crystals",-1)==40+slot and latest.get("won",false),"Latest daily briefing uses shared flight score and this device's personal crystals, not another pilot's")
		for i in range(1,4):
			check(d.ship_cards.snapshot(i).credits==0 and d.ship_cards.snapshot(i).counts.values().all(func(n):return n==0),"Remote crew never writes another local seat")
			check(d.daily_missions.last_completed(i,day).is_empty(),"No daily briefing progress leaked into another local seat")
	check(packets.size()==2 and packets.guest.binding.profile==guest.online.profile_id and packets.third.binding.profile==third.online.profile_id and not bad_packet,"Only owner receives final run receipt")
	check(guest.result_view.get("earned_ship_cards",[]).has("P1: Firefly") and third.result_view.get("earned_ship_cards",[]).has("P1: Bastion"),"Guests see their own real card awards")
	# Force another reliable result revision as a reconnect/retransmit analogue,
	# then reopen profile sidecar to verify the model's durable replay protection.
	host.flight_network._last_phase.clear();host.flight_network.sync_phase()
	await process_frame;await process_frame
	check(count(guest,"Firefly")==before_guest+1 and count(third,"Bastion")==before_third+1,"Repeated result cannot duplicate award")
	var reopened=guest.ShipCards.new(guest.settings_path)
	check(reopened.snapshot(0).counts.Firefly==before_guest+1 and reopened.snapshot(0).credits==guest.ShipCards.MISSION_REWARD,"Award and credits persist")
	var wrong=packets.guest.duplicate(true);wrong.crystals+=1
	check(guest.flight_network._guest_card_receipt(wrong,gs,true)=={"card":"","mission":false},"Altered metric receipt rejected")
	host.flight_network.to_lobby()
	if not await wait_for(func():return guest.state=="online_lobby" and third.state=="online_lobby"):check(false,"Return to lobby");_done();return
	ready(guest);ready(third)
	if not await wait_for(host.online_can_launch):check(false,"Ready second run");_done();return
	host.launch(3)
	if not await wait_for(func():return guest.state=="flight" and third.state=="flight"):check(false,"Second run begins");_done();return
	host.score=9999
	for q in host.pilots:q.collection_stats={"crystals":100}
	# Abort without all-down defeat or Warden clearance cannot mint credits/cards.
	host.finish(false)
	if not await wait_for(func():return guest.state=="results" and third.state=="results"):check(false,"Abort results");_done();return
	check(count(guest,"Firefly")==before_guest+1 and count(third,"Bastion")==before_third+1,"Aborted attempt yields no further cards")
	check(guest.ship_cards.snapshot(0).credits==guest.ShipCards.MISSION_REWARD and third.ship_cards.snapshot(0).credits==third.ShipCards.MISSION_REWARD,"Aborted attempt yields no extra credits")
	for d in players:
		check(d.daily_missions.last_completed(0,day).get("score",-1)==1500,"Abandoned flight cannot replace the latest eligible daily briefing")
	for d in players:d.online.close()
	_done()
