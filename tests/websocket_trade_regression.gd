extends SceneTree
## Actual two peer Godot ENet loopback and flight lobby UI; disposable profiles.
const Deck=preload("res://FlightGame.tscn")
const Cards=preload("res://scripts/ship_cards.gd")
var fails:=0
var checks:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	checks+=1
	if not ok:fails+=1;push_error(msg)
func wait_for(condition:Callable,seconds:=5.0)->bool:
	var deadline:=Time.get_ticks_msec()+int(seconds*1000.0)
	while not condition.call() and Time.get_ticks_msec()<deadline:await process_frame
	return condition.call()
func deck(name:String):
	var branch:=Node.new()
	branch.name=name
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(),branch.get_path())
	var game=Deck.instantiate()
	game.polish_nightmare=false
	game.settings_path="user://trade-b14-%d-%s.cfg"%[OS.get_process_id(),name]
	game.online.profile_path=game.settings_path+".online"
	branch.add_child(game)
	game.sound=false;game.music=false
	game.open_online()
	return game
func count(game,key:String)->int:return game.ship_cards.snapshot(0).counts[key]
func button(game,label:String)->Button:
	for b in game.buttons:
		if b.text==label:return b
	return null
func has_label(game,text:String)->bool:
	for child in game.ui.get_children():
		if child is Label and child.text==text:return true
	return false
func run():
	var a=deck("Host")
	var b=deck("Guest")
	a.online_menu.display_name="Seller";a.online_menu.host_address="127.0.0.1"
	a.online_menu.host_port=str(39000+OS.get_process_id()%10000)
	check(a.online.host_websocket("127.0.0.1",int(a.online_menu.host_port)),"Host opens private TCP lobby")
	var invite:String=a.online.invite_code()
	check(invite.begins_with("NW23-WS|") and b.online.join_invite(invite),"Guest joins complete WebSocket invite")
	check(await wait_for(func():return a.online.has_partner() and b.online.has_partner()),"Both real peers connect")
	if not a.online.has_partner():quit(1);return
	var ta=a.online_menu.trade
	var tb=b.online_menu.trade
	check(not ta.begin_offer(a.online.partner_id,"Scout","Anvil"),"Unfriended peer cannot trade")
	a.online.request_friend()
	check(await wait_for(func():return b.online.friend_request=="incoming"),"Friend request received")
	b.online.answer_friend(true)
	check(await wait_for(func():return a.online.is_friend() and b.online.is_friend()),"Mutual authenticated friendship established")
	check(Cards.KEYS.size()==7 and Cards.KEYS.has("Interceptor") and Cards.KEYS.has("Firefly") and Cards.KEYS.has("Bastion"),"All seven known card keys are available")
	check(a.buttons.any(func(btn):return btn.has_meta("online_card_collection")) and b.buttons.any(func(btn):return btn.has_meta("online_card_collection")),"Both peers see their own collection button in lobby")
	var pref:Dictionary={"ship_cards":["Bastion","INVALID","Bastion","Scout","Firefly","Interceptor","Needle"],"ship_card_badges":["veteran","founder"],"counts":{"Scout":999},"credits":999,"ship_cards_seat_1":["Moth"],"rail_power":99999}
	var sanitized:Dictionary=b.online.sanitize_preferences(pref)
	check(sanitized.ship_cards==["Bastion","Firefly","Scout"] and sanitized.ship_card_badges==["founder","veteran"],"Only three distinct known card keys and two badge keys survive")
	check(not sanitized.has("counts") and not sanitized.has("credits") and not sanitized.has("ship_cards_seat_1") and not sanitized.has("rail_power"),"No inventory, currency, other seat or raw statistics")
	b.online.set_loadout(b.online.local_loadout,true,pref)
	check(await wait_for(func():return a.online.member(a.online.partner_id).get("ready",false) and a.online.member(a.online.partner_id).preferences.get("ship_cards",[])==sanitized.ship_cards),"Host receives authenticated sender own cards and readiness")
	check(await wait_for(func():return b.online.roster.size()==2 and b.online.roster[1].get("ship_cards",[])==sanitized.ship_cards),"Only equipped keys and badge keys appear in real guest roster")
	check(b.online.roster[1].get("ship_card_badges",[])==sanitized.ship_card_badges and not b.online.roster[1].has("preferences") and not b.online.roster[1].has("counts"),"Roster hides private preference payload and counts")
	pref.ship_cards=["Scout","Firefly","Bastion"]
	b.online.set_loadout(b.online.local_loadout,true,pref)
	check(await wait_for(func():return a.online.member(a.online.partner_id).get("ready",false)) and b.online.local_ready,"Equivalent card order keeps ready")
	pref.ship_cards=["Scout","Firefly","Interceptor"]
	b.online.set_loadout(b.online.local_loadout,true,pref)
	check(await wait_for(func():return not a.online.member(a.online.partner_id).get("ready",true)) and not b.online.local_ready,"Actual equipped change dirties readiness even with ready=true")
	b.online.set_loadout(b.online.local_loadout,true,pref)
	check(await wait_for(func():return a.online.member(a.online.partner_id).get("ready",false)),"Explicit ready on unchanged loadout works")
	pref.ship_card_badges=["veteran","INVALID"]
	b.online.set_loadout(b.online.local_loadout,true,pref)
	check(await wait_for(func():return not a.online.member(a.online.partner_id).get("ready",true)) and a.online.member(a.online.partner_id).preferences.ship_card_badges==["veteran"],"Badge change dirties readiness; unknown badge discarded")
	b.online_refresh_loadout(false)

	for i in 3:
		check(a.ship_cards.award(0,"a%d"%i,"Scout"),"Host receives earned Scout fixture")
		check(b.ship_cards.award(0,"b%d"%i,"Anvil"),"Guest receives earned Anvil fixture")
	# Browsing local collection in a connected lobby keeps readiness; attaching
	# a genuinely owned local card updates the host and dirties guest readiness.
	b.online_refresh_loadout(true)
	check(await wait_for(func():return a.online.member(a.online.partner_id).get("ready",false)),"Guest explicitly ready before browsing")
	var collection:Button=null
	for btn in b.buttons:
		if btn.has_meta("online_card_collection"):collection=btn
	check(collection!=null,"Local collection entry exists")
	if collection:collection.pressed.emit()
	check(b.state=="ship_cards" and b.cards_ui.seat==0 and b.cards_ui.opened_from_lobby,"Lobby collection only opens owning seat")
	b.cards_ui.choose_set("veteran")
	b.cards_ui.exit()
	check(b.state=="online_lobby" and b.online.local_ready,"Browsing and leaving a collection preserves readiness")
	b.online_menu._open_card_collection()
	b.cards_ui.toggle_card("Anvil")
	check(await wait_for(func():return not a.online.member(a.online.partner_id).get("ready",true) and a.online.member(a.online.partner_id).preferences.ship_cards==["Anvil"]),"Actual local attach is sent to host and dirties readiness")
	b.cards_ui.exit()
	var na:=count(a,"Scout");var nb:=count(b,"Anvil")
	var rec_a:=count(a,"Anvil");var rec_b:=count(b,"Scout")
	check(not ta.begin_offer(a.online.partner_id,"Fake","Anvil") and not ta.begin_offer(a.online.partner_id,"Scout","Scout"),"Reject malformed and same-card offers")
	check(not a.online.send_card_trade(a.online.partner_id,"offer","bad","Scout","Anvil"),"Reject malformed RPC token")
	a.online_menu.open_card_trade()
	var subtitle:Label=null
	for child in a.ui.get_children():
		if child is Label and child.text.contains("No currency required for trades."):subtitle=child
	check(subtitle!=null and subtitle.get_theme_font("font").get_string_size(subtitle.text,HORIZONTAL_ALIGNMENT_LEFT,-1,subtitle.get_theme_font_size("font_size")).x<=1038,"Trade no-currency subtitle fits logical width")
	check(has_label(a,ta.perk("Scout")) and has_label(a,ta.perk("Anvil")),"Proposer compares both catalog perks")
	var journal_button:=button(a,"Private trade journal")
	check(journal_button!=null,"Journal reachable from actual trade screen")
	if journal_button:journal_button.pressed.emit()
	check(await wait_for(func():return has_label(a,"No saved exchanges with this friend.")),"Empty selected-friend journal")
	check(button(a,"Send exact offer")==null,"Journal has no mutation buttons")
	button(a,"Back to exchange").pressed.emit()
	check(await wait_for(func():return button(a,"Send exact offer")!=null),"Journal back returns to exchange")
	var send_button:=button(a,"Send exact offer")
	check(send_button!=null and not send_button.disabled,"Real lobby shows exact send button")
	if send_button==null:quit(1);return
	send_button.pressed.emit()
	check(await wait_for(func():return not tb.offer_for(b.online.partner_id).is_empty()),"Remote sees exact proposal")
	var declined:Dictionary=tb.offer_for(b.online.partner_id)
	check(declined.give=="Scout" and declined.receive=="Anvil","No flipped give/get")
	check(count(a,"Scout")==na-1 and count(b,"Anvil")==nb,"Only proposer reserves before consent")
	b.online_menu.open_card_trade()
	check(has_label(b,tb.perk("Anvil")) and has_label(b,tb.perk("Scout")),"Receiver sees both actual perk comparisons")
	var decline:=button(b,"Decline")
	check(decline!=null,"Recipient has explicit decline")
	if decline:decline.pressed.emit()
	check(await wait_for(func():return a.ship_cards.trade_state(declined.token)=="aborted"),"Decline returns reserved card")
	check(count(a,"Scout")==na and count(b,"Anvil")==nb,"Decline changes no card totals")
	a.online_menu.open_card_trade();button(a,"Send exact offer").pressed.emit()
	check(await wait_for(func():return not tb.offer_for(b.online.partner_id).is_empty()),"Second offer arrives")
	var accepted:Dictionary=tb.offer_for(b.online.partner_id)
	b.online_menu.open_card_trade()
	var accept:=button(b,"Accept exactly this trade")
	check(accept!=null and not accept.disabled,"Exact proposal has explicit accept")
	if accept:accept.pressed.emit()
	check(not tb.answer(b.online.partner_id,true),"Double acceptance rejected")
	check(await wait_for(func():return a.ship_cards.trade_state(accepted.token)=="committed" and b.ship_cards.trade_state(accepted.token)=="committed"),"Both durable journals commit")
	check(count(a,"Scout")==na-1 and count(a,"Anvil")==rec_a+1 and count(b,"Anvil")==nb-1 and count(b,"Scout")==rec_b+1,"Both cards exchanged exactly once")
	b.online.send_card_trade(b.online.partner_id,"prepared",accepted.token,"Scout","Anvil")
	a.online.send_card_trade(a.online.partner_id,"commit",accepted.token,"Scout","Anvil")
	a.online.send_card_trade(a.online.partner_id,"commit",accepted.token,"Needle","Anvil")
	for i in 15:await process_frame
	check(count(a,"Anvil")==rec_a+1 and count(b,"Scout")==rec_b+1,"Duplicate and mismatched replay cannot award again")
	# Simulate a crash exactly after the guest's durable reservation and before
	# sending PREPARED. The prior real proposal is still the transaction identity.
	check(ta.begin_offer(a.online.partner_id,"Scout","Anvil"),"Reconnect fixture sends real offer")
	check(await wait_for(func():return not tb.offer_for(b.online.partner_id).is_empty()),"Reconnect fixture receives offer")
	var pending:Dictionary=tb.offer_for(b.online.partner_id)
	check(b.ship_cards.prepare_trade(0,pending.token,pending.receive,pending.give,pending.peer,false),"Receiver durably accepted before interrupted packet")
	b.online.close()
	check(await wait_for(func():return not a.online.has_partner()),"Socket disconnect detected")
	check(a.ship_cards.trade_state(pending.token)=="prepared" and b.ship_cards.trade_state(pending.token)=="prepared","Disconnect never refunds uncertain prepare")
	a.ship_cards=Cards.new(a.settings_path);b.ship_cards=Cards.new(b.settings_path)
	check(a.ship_cards.trade_state(pending.token)=="prepared" and b.ship_cards.trade_state(pending.token)=="prepared","Cold model reload preserves durable holds")
	check(invite.begins_with("NW23-WS|") and b.online.join_invite(invite),"Guest joins complete WebSocket invite")
	check(await wait_for(func():return a.online.has_partner() and b.online.has_partner() and a.online.is_friend() and b.online.is_friend()),"Reconnect to same authenticated friend")
	ta.sync_lobby(true);tb.sync_lobby(true)
	check(await wait_for(func():return a.ship_cards.trade_state(pending.token)=="committed" and b.ship_cards.trade_state(pending.token)=="committed"),"Reconnect reconciles same trade, both journals committed")
	check(count(a,"Scout")==na-2 and count(a,"Anvil")==rec_a+2 and count(b,"Anvil")==nb-2 and count(b,"Scout")==rec_b+2,"No duplicates or lost cards after interrupted delivery")
	# New second-set collectibles use the exact same durable friend transaction.
	check(a.ship_cards.award(0,"a-veteran","Interceptor"),"Host earns an Interceptor card")
	check(b.ship_cards.award(0,"b-veteran","Bastion"),"Guest earns a Bastion card")
	check(b.ship_cards.equip(0,["Bastion"]),"Guest attaches last Bastion copy")
	b.online_refresh_loadout(false);b.online_refresh_loadout(true)
	check(await wait_for(func():return a.online.member(a.online.partner_id).get("ready",false)),"Guest ready with last attached card")

	a.online_menu.open_card_trade()
	ta.give_index=Cards.KEYS.find("Interceptor")
	ta.receive_index=Cards.KEYS.find("Bastion")
	ta.draw(a.online.partner_id,a.online_menu._trade_back)
	check(button(a,"Send exact offer")!=null and not button(a,"Send exact offer").disabled,"Trade picker reaches new hulls")
	button(a,"Send exact offer").pressed.emit()
	check(await wait_for(func():return not tb.offer_for(b.online.partner_id).is_empty()),"Second-set trade offer reaches peer")
	var veteran:Dictionary=tb.offer_for(b.online.partner_id)
	check(veteran.give=="Interceptor" and veteran.receive=="Bastion","New keys arrive exactly")
	check(tb.answer(b.online.partner_id,true),"Guest accepts second-set offer")
	check(await wait_for(func():return not a.online.member(a.online.partner_id).get("ready",true) and a.online.member(a.online.partner_id).preferences.ship_cards.is_empty()),"Giving last equipped card dirties readiness and removes its published perk")
	check(await wait_for(func():return a.ship_cards.trade_state(veteran.token)=="committed" and b.ship_cards.trade_state(veteran.token)=="committed"),"Second-set cards commit on both devices")
	check(count(a,"Interceptor")==0 and count(a,"Bastion")==1 and count(b,"Interceptor")==1 and count(b,"Bastion")==0,"Second-set cards exchanged exactly once")
	# A journal belonging to another saved friend/seat must not appear.
	check(a.ship_cards.award(0,"unrelated","Needle"),"Host earns other-friend fixture")
	check(a.ship_cards.prepare_trade(0,"other-friend", "Needle","Moth","other-profile",true),"Other friend gets durable local hold")
	check(a.ship_cards.award(0,"cancel-fixture","Needle"),"Host earns cancellation fixture")
	check(ta.begin_offer(a.online.partner_id,"Needle","Moth"),"Proposer reserves new trade")
	check(await wait_for(func():return not tb.offer_for(b.online.partner_id).is_empty()),"Receiver sees cancellation fixture")
	a.online_menu.open_card_trade()
	button(a,"Private trade journal").pressed.emit()
	check(await wait_for(func():return has_label(a,"Reserved / decision pending")),"Prepared journal distinguishes reservation from commit")
	check(button(a,"Cancel uncommitted offer")==null,"No cancellation within read-only journal")
	button(a,"Back to exchange").pressed.emit()
	check(await wait_for(func():return button(a,"Cancel uncommitted offer")!=null),"Proposer can still cancel safely from exchange")
	button(a,"Cancel uncommitted offer").pressed.emit()
	check(await wait_for(func():return tb.offer_for(b.online.partner_id).is_empty()),"Actual cancel clears remote offer")
	var ready_before:bool=a.online.local_ready
	var held_before:=count(a,"Needle")
	a.online_menu.open_card_trade()
	button(a,"Private trade journal").pressed.emit()
	check(await wait_for(func():return has_label(a,"Committed on this device")),"Real journal lists locally committed decision")
	check(has_label(a,"Cancelled / card returned"),"Declined transaction marked returned")
	check(ta.journal_rows(a.online.partner_id).size()==5,"Selected friend counts only its five records")
	check(button(a,"Next")!=null and not button(a,"Next").disabled,"Second journal page available")
	button(a,"Next").pressed.emit()
	check(await wait_for(func():return has_label(a,"Page 2 / 2  -  5 saved exchanges")),"Actual journal pagination works")
	check(not has_label(a,"Needle / Moth"),"Other friend not exposed on second page")
	check(button(a,"Next").disabled,"Last page cannot advance")
	button(a,"Previous").pressed.emit()
	check(await wait_for(func():return has_label(a,"Page 1 / 2  -  5 saved exchanges")),"Previous page works")
	check(ta.journal_rows(123456).is_empty(),"Unauthenticated peer cannot access rows")
	check(not has_label(a,"Trade complete on both devices."),"Journal does not assert remote delivery")
	button(a,"Back to exchange").pressed.emit()
	check(await wait_for(func():return button(a,"Send exact offer")!=null),"Back from populated journal works")
	check(a.online.local_ready==ready_before and count(a,"Needle")==held_before,"Browsing journal changes no readiness or inventory")
	a.online.close();b.online.close()
	print("CARD TRADE: %d checks, %d failures"%[checks,fails])
	quit(1 if fails else 0)
