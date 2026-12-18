extends "res://tests/online_regression.gd"
## Actual three-peer ENet; local favorites are never part of a network identity or packet.
var seen_phase:=0
var leaked:=false

func private_key(x:Variant)->bool:
	var s:=var_to_str(x)
	return "PRIVATE_LOCKER_" in s or "seat_0_favorites" in s or "favorite_bank" in s

func on_phase(_rev:int,p:Dictionary):
	seen_phase+=1
	if private_key(p):leaked=true

func btn(g,meta:String,value:Variant=true):
	for b in g.buttons:
		if b.has_meta(meta) and b.get_meta(meta)==value:return b
	return null

func roster_row(d,id:int)->Dictionary:
	for row in d.online.roster:
		if row.id==id:return row
	return {}

func _run_checks():
	var host=make_deck("LockerLead");var guest=make_deck("LockerWing");var third=make_deck("LockerThree")
	var expected=[["Scout","Guardian","Lance beam"],["Moth","Skirmisher","Rift mine"],["Scout","Railgunner","Seeker rack"]]
	var players=[host,guest,third]
	for i in 3:
		var d=players[i];var keys:Array=expected[i]
		d.rig=keys[0];d.tracks[0]=keys[1];d.hardpoints[0]=keys[2]
		check(d.locker.store(0,0,"PRIVATE_LOCKER_"+str(i)),"Private favorite seeded on device "+str(i))
		d.rig="Scout";d.tracks[0]="Railgunner";d.hardpoints[0]="Arc coil";d.online_refresh_loadout(false)
		if i>0:d.online.phase_received.connect(on_phase)
	host.online_menu.host_address="127.0.0.1";host.online_menu.host_port=str(43500+OS.get_process_id()%6800)
	host.online_menu._host()
	guest.online.join_invite(host.online.invite_code())
	if not await wait_for(func():return guest.online.has_partner()):check(false,"Guest joined");_done();return
	third.online.join_invite(host.online.invite_code())
	if not await wait_for(func():return guest.online.roster.size()==3 and third.online.roster.size()==3):check(false,"Three peers ready in lobby");_done();return
	var gid:int=guest.online.multiplayer.get_unique_id()
	var tid:int=third.online.multiplayer.get_unique_id()
	guest.online_menu._ready_up();third.online_menu._ready_up()
	if not await wait_for(host.online_can_launch):check(false,"Two guests ready");_done();return
	# Other-seat labels/favorites and extra preferences are never transmitted.
	var pref:Dictionary=guest.online.local_preferences.duplicate(true)
	pref.favorite_bank=guest.locker.entries(0)
	guest.online.set_loadout(guest.online.local_loadout,true,pref)
	check(not private_key(guest.online.local_preferences),"No favorite metadata enters outgoing gameplay preferences")
	host.online_menu._select_pilot(tid)
	for d in players:
		var b=btn(d,"online_locker")
		if not b:check(false,"Lobby shows an accessible locker for each device");_done();return
		b.pressed.emit()
		check(d.state=="loadout_locker" and d.locker.owner_slot==0,"Locker opens this device's local seat even when a host has highlighted another pilot")
		check(d.locker.entries(1)==[{},{},{}] and not d.locker.apply(1,0,true),"No remote or second on-device seat can be inspected or equipped")
		d.locker.leave()
	check(host.online_can_launch() and guest.online.local_ready and third.online.local_ready,"Browsing or canceling leaves valid readiness intact")
	check(guest.locker.store(0,1,"PRIVATE_LOCKER_SPARE") and guest.online.local_ready,"Saving a spare favorite alone does not unready or send")
	btn(guest,"online_locker").pressed.emit()
	btn(guest,"equip_favorite",0).pressed.emit()
	check(await wait_for(func():return not host.online.guests[gid].ready and host.online.guests[gid].loadout==expected[1]),"Explicit equipment changed guest's own seat and un-readied that seat")
	check(guest.state=="online_lobby" and third.online.local_ready and host.online.guests[tid].ready and host.rig=="Scout","Third guest and host loadout not altered")
	check(not host.online_can_launch(),"Launch blocked until changed guest explicitly confirms")
	guest.online_menu._ready_up()
	check(await wait_for(host.online_can_launch),"Changed guest confirms again")
	check(guest.locker.apply(0,0,true) and guest.online.local_ready and host.online_can_launch(),"Equipping the already-equipped favorite never revokes Ready")
	# Simulate an outdated profile record whose hull is no longer unlocked.
	var bank:Array=guest.locker.raw(0)
	bank[2]={"label":"PRIVATE_LOCKER_LOCKED","hull":"Interceptor","path":"Guardian","secondary":"Lance beam"}
	guest.settings.set_value("locker",guest.locker.fav_key(0),bank)
	check(guest.locker.entries(0)[2].is_empty() and not guest.locker.apply(0,2,true) and guest.online.local_ready and host.online_can_launch(),"No-longer-eligible favorite cannot send a loadout or drop readiness")
	# Same UI flow for host updates public equipped keys, never their local bank.
	btn(host,"online_locker").pressed.emit();btn(host,"equip_favorite",0).pressed.emit()
	check(await wait_for(func():return roster_row(guest,1).get("loadout",[])==expected[0]),"Host's real choice synced, not highlighted seat")
	check(host.online_can_launch() and not private_key(guest.online.roster) and not private_key(third.online.roster) and not private_key(host.online.guests),"Public roster/host state expose equipped keys only, not private favorite labels or banks")
	# Destination changes invalidate an already-open dialog without changing a ready loadout.
	btn(guest,"online_locker").pressed.emit()
	host.selected_mode="Bounty Board";host.online_menu.show()
	check(await wait_for(func():return guest.state=="online_lobby" and not btn(guest,"online_locker")),"Host fixed format closes guest's old locker")
	check(not guest.locker.apply(0,1,true) and guest.online.local_ready,"Fixed-format apply is rejected, keeps readiness")
	host.selected_mode="Standard";host.online_menu.show()
	check(await wait_for(func():return btn(guest,"online_locker")!=null),"Ordinary host mode restores locker")
	# Launching while a previously-ready guest browses is allowed; explicit late callbacks cannot overwrite flight.
	btn(guest,"online_locker").pressed.emit();host.launch(3)
	if not await wait_for(func():return guest.state=="flight" and third.state=="flight"):check(false,"Host launch takes all users out of menus");_done();return
	var slot:int=guest.online_pilot
	check(slot>0 and host.pilots[slot].rig==expected[1][0] and host.pilots[slot].track==expected[1][1] and host.pilots[slot].hardpoint==expected[1][2],"Ready crew launches its actual chosen equipment")
	var prev:Array=guest.online.local_loadout.duplicate()
	check(not guest.locker.apply(0,1,true),"Stale equip cannot change a live flight")
	guest.online.set_loadout(["Moth","Guardian","Rift mine"],false,{"favorite_bank":"PRIVATE_LOCKER_LATE"})
	check(guest.online.local_loadout==prev and not leaked and seen_phase>=2,"Neither stale lobby state nor private presets enter phase packets in flight")
	host.suspend_flight();await wait_for(func():return guest.state=="online_lobby")
	if btn(guest,"online_locker"):
		btn(guest,"online_locker").pressed.emit();host.online.close()
		check(await wait_for(func():return guest.state=="online" and not guest.online.has_partner()),"Host departure dismisses the outdated private lobby")
	else:check(false,"Suspended ordinary flight returns to enabled lobby")
	for d in players:d.online.close()
	_done()
