extends "res://tests/online_regression.gd"
## Two independent ENet peers with separate settings and clip files. No physical Wi-Fi implied.

func owns_only_view(clip: Dictionary, seat: int) -> bool:
	for f in clip.get("frames",[]):
		if f.get("observer",-5)!=seat or f.ships.size()<=seat: return false
		if not f.center.is_equal_approx(f.ships[seat][0]): return false
	return clip.get("frames",[]).size()>=2

func _run_checks():
	var host=make_deck("WingLinkHost")
	var guest=make_deck("WingLinkGuest")
	for g in [host,guest]:
		for suffix in ["",".previous",".pending"]: test_files.append(g.archive.clip_path()+suffix)
	host.online_menu.host_address="127.0.0.1"
	host.online_menu.host_port=str(41000+OS.get_process_id()%8000)
	host.online_menu._host()
	guest.online.join_invite(host.online.invite_code())
	if not await wait_for(func():return host.online.has_partner() and guest.online.has_partner()):
		check(false,"Two authenticated loopback peers joined");_done();return
	# Lead knows exclusive goods, wing knows only the ghost plating receipt and two pets.
	host.archive.profile.unlocks["item/Sunspike"]=true
	host.archive.profile.mastery["Anvil"]=true
	host.archive.profile.unlocks["item/Ghost plating"]=true
	for k in ["item/Ghost plating","item/Harvest net","pet/Mender","pet/Emberling"]: guest.archive.profile.unlocks[k]=true
	guest.online_refresh_loadout(true)
	if not await wait_for(host.online_can_launch): check(false,"Guest can ready");_done();return
	host.launch(2)
	if not await wait_for(func():return guest.state=="flight"):check(false,"Both seats launch");_done();return
	check(guest.online_pilot==1 and not guest.archive.resumed,"Guest starts its own fresh recorder at seat two")
	var lead:Dictionary=host.pilots[0];var wing:Dictionary=host.pilots[1]
	check(not host.equipment_available("Citadel mesh",1) and host.equipment_available("Citadel mesh",0) and not host.equipment_available("Sunspike",1) and host.equipment_available("Ghost plating",1),"Launch remembers the correct seat's mastery and achievement unlocks")
	host.start_exchange()
	host.dock[0].stock=["Sunspike","Citadel mesh","Ghost plating"]
	host.dock[1].stock=["Mender","Ballast plate","Emberling","Harvest net"]
	wing.wallet=300
	host.show_shop();host.flight_network.sync_phase()
	if not await wait_for(func():return guest.state=="shop" and "Mender" in guest.dock[1].stock):check(false,"Both peers reached authoritative offers");_done();return
	for g in [host,guest]:
		check(g.exchange_services.gift_choices(0,1)==["Ghost plating"],"Neither seat previews gifts locked for the receiver")
	guest.flight_network.dock_action("gift","Harvest net",1)
	check(await wait_for(func():return not guest.flight_network._dock_pending) and "Harvest net" in host.dock[1].stock and "Harvest net" not in host.dock[0].stock,"Host refuses an ineligible recipient when the donor is a real remote guest")
	for k in ["Sunspike","Citadel mesh"]:
		host.flight_network.dock_action("gift",k,0)
		check(k in host.dock[0].stock and k not in host.dock[1].stock,"A locked gift cannot be transferred")
	host.flight_network.dock_action("gift","Ghost plating",0)
	check(await wait_for(func():return "Ghost plating" in guest.dock[1].stock and "Ghost plating" not in guest.dock[0].stock),"Eligible gift moves between both peers' real Exchange shelves")
	var starting: int=wing.wallet
	var counter:int=wing.get("collection_stats",{}).get("purchases",0)
	guest.flight_network.dock_action("buy","Mender",1)
	check(await wait_for(func():return guest.pilots[1].get("pet","")=="Mender"),"Guest adopts from its own real shelf")
	check(wing.wallet==starting-host.Collection.pet_price("Mender") and wing.collection_stats.purchases==counter+1,"Paid adoption charges and counts once, on its owner's seat")
	guest.flight_network.dock_action("buy","Ballast plate",1)
	check(await wait_for(func():return guest.pilots[1].cargo.has("Ballast plate")),"First hull item reaches both peers")
	check(not wing.get("wing_link",false) and guest.Collection.wing_link_progress(guest.pilots[1],guest.GOODS,"Ghost plating").will_activate,"Guest predicts activation before paying for a distinct second fitting")
	var preview=guest.buttons.filter(func(b):return b.get_meta("dock_action",[])==[1,"buy","Ghost plating"])
	check(preview.size()==1 and preview[0].tooltip_text.contains(guest.localized("ACTIVATES WING LINK")),"Guest sees link activation on the actual authorized shop offer")
	guest.flight_network.dock_action("buy","Ghost plating",1)
	check(await wait_for(func():return guest.pilots[1].get("wing_link",false)) and wing.get("wing_link",false) and not lead.get("wing_link",false),"Only the earning guest activates its Mender link on both peers")
	guest.flight_network.dock_action("buy","Emberling",1)
	check(await wait_for(func():return guest.pilots[1].get("pet","")=="Emberling") and not wing.get("wing_link",true),"Switching category deactivates the link")
	counter=wing.collection_stats.purchases;starting=wing.wallet
	host.dock[1].stock=["Mender","Ballast plate"];host.show_shop();host.flight_network.sync_phase()
	check(await wait_for(func():return guest.dock[1].stock==["Mender","Ballast plate"]),"Returning adopted pet can roll in ordinary stock")
	guest.flight_network.dock_action("gift","Ballast plate",1)
	check(await wait_for(func():return "Ballast plate" in guest.dock[0].stock and "Ballast plate" not in guest.dock[1].stock),"Guest can gift an eligible offer over the same connection")
	guest.flight_network.dock_action("buy","Mender",1)
	check(await wait_for(func():return guest.pilots[1].get("wing_link",false)) and wing.wallet==starting and wing.collection_stats.purchases==counter,"Free re-equip restores link without charging or counting another purchase")
	wing.wallet=40
	host.dock[1].stock=["Lens drone"];host.show_shop();host.flight_network.sync_phase()
	check(await wait_for(func():return "Lens drone" in guest.dock[1].stock and guest.pilots[1].wallet==40),"Guest gets authorized optical drone offer")
	guest.flight_network.dock_action("buy","Lens drone",1)
	check(await wait_for(func():return guest.pilots[1].cargo.get("Lens drone",0)==1) and wing.cargo.get("Lens drone",0)==1 and wing.companions.any(func(b):return b[0]=="Lens drone") and not lead.cargo.has("Lens drone"),"Real online purchase installs companion only on the owning seat")
	wing.wallet=40
	var guest_speed: float=wing.speed
	var guest_shield: float=wing.get("dash_shield",0.0)
	var lead_speed: float=lead.speed
	var lead_shield: float=lead.get("dash_shield",0.0)
	host.dock[1].stock=["Anchor plating"];host.show_shop();host.flight_network.sync_phase()
	check(await wait_for(func():return "Anchor plating" in guest.dock[1].stock and guest.pilots[1].wallet==40),"Guest receives Anchor offer")
	guest.flight_network.dock_action("buy","Anchor plating",1)
	check(await wait_for(func():return guest.pilots[1].cargo.get("Anchor plating",0)==1) and wing.cargo.get("Anchor plating",0)==1 and is_equal_approx(wing.speed,guest_speed*.94) and is_equal_approx(wing.get("dash_shield",0.0),guest_shield+.30) and not lead.cargo.has("Anchor plating") and is_equal_approx(lead.speed,lead_speed) and is_equal_approx(lead.get("dash_shield",0.0),lead_shield),"Real online Anchor tradeoff affects only its owner")
	wing.wallet=40
	var guest_rate: float=wing.rate
	var guest_income: int=wing.income
	var lead_rate: float=lead.rate
	var lead_income: int=lead.income
	host.dock[1].stock=["Siphon coil"];host.show_shop();host.flight_network.sync_phase()
	check(await wait_for(func():return "Siphon coil" in guest.dock[1].stock and guest.pilots[1].wallet==40),"Guest receives Siphon offer")
	guest.flight_network.dock_action("buy","Siphon coil",1)
	check(await wait_for(func():return guest.pilots[1].cargo.get("Siphon coil",0)==1) and wing.cargo.get("Siphon coil",0)==1 and is_equal_approx(wing.rate,guest_rate*1.15) and wing.income==guest_income+2 and not lead.cargo.has("Siphon coil") and is_equal_approx(lead.rate,lead_rate) and lead.income==lead_income,"Online Siphon tradeoff affects only its owner")
	wing.wallet=40
	var guest_pierce:int=wing.get("pierce",0)
	var guest_reach:float=wing.reach
	var lead_pierce:int=lead.get("pierce",0)
	var lead_reach:float=lead.reach
	host.dock[1].stock=["Focusing iris"];host.show_shop();host.flight_network.sync_phase()
	check(await wait_for(func():return "Focusing iris" in guest.dock[1].stock and guest.pilots[1].wallet==40),"Guest receives Focusing iris offer")
	guest.flight_network.dock_action("buy","Focusing iris",1)
	check(await wait_for(func():return guest.pilots[1].cargo.get("Focusing iris",0)==1) and wing.cargo.get("Focusing iris",0)==1 and wing.pierce==guest_pierce+1 and is_equal_approx(wing.reach,guest_reach-30) and not lead.cargo.has("Focusing iris") and lead.get("pierce",0)==lead_pierce and is_equal_approx(lead.reach,lead_reach),"Remote Iris purchase affects only the owning pilot")
	wing.wallet=40
	host.dock[1].stock=["Interdictor drone"];host.show_shop();host.flight_network.sync_phase()
	check(await wait_for(func():return "Interdictor drone" in guest.dock[1].stock and guest.pilots[1].wallet==40),"Guest receives Interdictor offer")
	guest.flight_network.dock_action("buy","Interdictor drone",1)
	check(await wait_for(func():return guest.pilots[1].cargo.get("Interdictor drone",0)==1) and wing.companions.any(func(b):return b[0]=="Interdictor drone") and not lead.cargo.has("Interdictor drone"),"Remote Interdictor deploys only for paying owner")
	host.flight_network.dock_action("leave","",0);guest.flight_network.dock_action("leave","",1)
	if not await wait_for(func():return guest.state=="flight" and host.state=="flight"):check(false,"Both pilots leave Exchange");_done();return
	# Lose a streamed visual flag between reliable phase updates. It must recover on
	# the next actual combat frame, not by opening the dock or triggering an encounter.
	guest.pilots[1].wing_link=false
	host.pilots[0].p=Vector2(360,450);host.pilots[1].p=Vector2(900,550)
	check(await wait_for(func():return guest.pilots[1].get("wing_link",false) and guest.archive.recent.size()>=3 and host.archive.recent.size()>=3),"Display frame restores authoritative Wing Link while each device records independently")
	host.pause_run()
	check(await wait_for(func():return guest.state=="pause"),"Both peers receive shared pause")
	var guest_save=guest.buttons.filter(func(b):return b.has_meta("recorder_pause_save"))
	check(guest_save.size()==1 and not guest_save[0].disabled,"Guest has a local pause recorder button")
	if guest_save.size()==1:guest_save[0].pressed.emit()
	check(guest.archive.clips.size()==1 and host.archive.clips.is_empty() and not FileAccess.file_exists(host.archive.clip_path()),"Saving a guest clip never writes a clip for the host")
	var host_save=host.buttons.filter(func(b):return b.has_meta("recorder_pause_save"))
	if host_save.size()==1:host_save[0].pressed.emit()
	check(host.archive.clips.size()==1 and guest.archive.clips.size()==1,"Host and guest each saved one clip")
	if not guest.archive.clips.is_empty() and not host.archive.clips.is_empty():
		check(owns_only_view(guest.archive.clips[0],1) and owns_only_view(host.archive.clips[0],0),"Every recorded frame follows the owning pilot, never the partner")
		var PlayerArchive=load("res://scripts/pilot_archive.gd")
		check(owns_only_view(PlayerArchive.new(guest).clips[0],1) and owns_only_view(PlayerArchive.new(host).clips[0],0),"Each device reloads only its own full-screen viewpoint")
	# The restored stage can be less than one second old (early dock / near-immediate
	# disconnect). A real resume is still a resume, never a fresh eligible ghost.
	host.age=.25
	guest.online.close()
	if not await wait_for(func():return not host.online.has_partner() and host.state=="online_lobby"):check(false,"Disconnect saves to the original crew");_done();return
	var reconnect=guest.buttons.filter(func(b):return b.get_meta("rejoin_lobby",false))
	if reconnect.size()!=1:check(false,"Authenticated rejoin is offered");_done();return
	reconnect[0].pressed.emit()
	if not await wait_for(func():return host.online.has_partner() and guest.online.has_partner()):check(false,"The same crew rejoined");_done();return
	guest.online_refresh_loadout(true)
	if not await wait_for(func():return host.online_can_launch() and not host.online_checkpoint().is_empty()):check(false,"Same-profile resume becomes available");_done();return
	host.restore_flight(host.online_checkpoint())
	check(await wait_for(func():return guest.state=="flight" and guest.archive.resumed and guest.pilots[1].get("wing_link",false)),"Restored guest retains valid companion, matching seat and exact resumed flag even before 0.75s")
	check(guest.online_pilot==1 and not guest.coop_split_active and host.archive.clips.size()==1 and guest.archive.clips.size()==1,"Reconnection keeps both local recordings and a single view per device")
	host.online.close()
	_done()
