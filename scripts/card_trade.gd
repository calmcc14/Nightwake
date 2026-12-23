extends RefCounted
## Two participants own their own collections. Proposer is the sole decision
## maker: both durable reservations precede its durable commit. The receiver
## never refunds on disconnect, timeout or ambiguous delivery. Reconnect to the
## same authenticated friend replays the journal decision idempotently.
signal changed
var game
var session
var incoming: Dictionary={}
var synced: Dictionary={}
var status := ""
var give_index:=0
var receive_index:=1
var selected_peer:=0
const CARDS := preload("res://scripts/ship_cards.gd").KEYS

func _init(flight,online):
	game=flight
	session=online
	session.card_trade_received.connect(on_message)
	session.changed.connect(sync_lobby,CONNECT_DEFERRED)

func model():
	return game.get("ship_cards")

func sync_equipped():
	if model()==null or session.running:return
	var seat:Dictionary=model().snapshot(0)
	var badges:Array=[]
	if seat.get("badge",false):badges.append("founder")
	if seat.get("veteran_badge",false):badges.append("veteran")
	var after:Dictionary=session.sanitize_card_preferences({"ship_cards":seat.equipped,"ship_card_badges":badges})
	if session.card_loadout_changed(session.local_preferences,after):game.online_refresh_loadout(false)

func valid_peer(id:int)->bool:
	return id>0 and not session.running and session.is_friend(id) and session.member(id).get("profile","")!=session.profile_id

func send(id:int,kind:String,token:String,give:String,receive:String):
	session.send_card_trade(id,kind,token,give,receive)

func peer_profile(id:int)->String:
	return session.member(id).get("profile","")

func matches(row:Dictionary,peer:String,give:String,receive:String,proposer:bool)->bool:
	return not row.is_empty() and row.get("seat",-1)==0 and row.get("peer_profile","")==peer and row.get("proposer",false)==proposer and row.get("give","")== (give if proposer else receive) and row.get("receive","")== (receive if proposer else give)

func record_message(id:int,row:Dictionary):
	var proposer:bool=row.proposer
	var kind:String
	match String(row.state):
		"prepared":kind="offer" if proposer else "prepared"
		"committed":kind="commit" if proposer else "done"
		"aborted":kind="abort" if proposer else "decline"
		_:return
	send(id,kind,row.token,row.give if proposer else row.receive,row.receive if proposer else row.give)

func sync_lobby(force:=false):
	if session.running or session.mode==session.OFFLINE or model()==null:
		synced.clear()
		incoming.clear()
		return
	var current:Dictionary={}
	var peers:Array=session.guests.keys() if session.mode==session.HOST else [session.SERVER]
	for id in peers:
		if not valid_peer(id):continue
		var profile:=peer_profile(id)
		current[id]=profile
		if force or synced.get(id,"")!=profile:
			for row in model().records_for_peer(0,profile):record_message(id,row)
	synced=current
	for token in incoming.keys():
		if not valid_peer(incoming[token].id) or peer_profile(incoming[token].id)!=incoming[token].peer:incoming.erase(token)

func pending(id:int)->Array:
	if not valid_peer(id) or model()==null:return []
	return model().records_for_peer(0,peer_profile(id)).filter(func(row):return row.state=="prepared")

func offer_for(id:int)->Dictionary:
	for row in incoming.values():
		if row.id==id and valid_peer(id) and row.peer==peer_profile(id):return row
	return {}

func begin_offer(id:int,give:String,receive:String)->bool:
	if not valid_peer(id) or model()==null or give not in CARDS or receive not in CARDS or give==receive or not pending(id).is_empty() or not offer_for(id).is_empty():return false
	var token:String=session._new_key()
	if not model().prepare_trade(0,token,give,receive,peer_profile(id),true):
		status="Could not reserve the offered card."
		changed.emit()
		return false
	sync_equipped()
	status="Waiting for your friend to accept."
	send(id,"offer",token,give,receive)
	changed.emit()
	return true

func answer(id:int,accept:bool)->bool:
	var row:=offer_for(id)
	if row.is_empty():return false
	incoming.erase(row.token)
	if accept and model().prepare_trade(0,row.token,row.receive,row.give,row.peer,false):
		sync_equipped()
		status="Accepted. Waiting for the proposer to finish."
		send(id,"prepared",row.token,row.give,row.receive)
	else:
		status="Offer declined." if not accept else "Could not reserve the requested card."
		send(id,"decline",row.token,row.give,row.receive)
	changed.emit()
	return true

func cancel(id:int,token:String)->bool:
	if not valid_peer(id):return false
	var row:Dictionary=model().trade_record(token)
	if row.is_empty() or not row.proposer or row.peer_profile!=peer_profile(id) or row.state!="prepared":return false
	if not model().abort_trade(token):return false
	sync_equipped()
	record_message(id,model().trade_record(token))
	status="Your offer was cancelled."
	changed.emit()
	return true

func on_message(id:int,kind:String,token:String,give:String,receive:String):
	if not valid_peer(id) or model()==null or not session._valid_card_trade(kind,token,give,receive):return
	var peer:=peer_profile(id)
	var row:Dictionary=model().trade_record(token)
	if kind=="offer":
		if not row.is_empty():
			if matches(row,peer,give,receive,false):record_message(id,row)
			return
		if incoming.has(token):
			if incoming[token].peer!=peer or incoming[token].give!=give or incoming[token].receive!=receive:return
			incoming[token].id=id
			return
		if not pending(id).is_empty() or not offer_for(id).is_empty():
			send(id,"decline",token,give,receive)
			return
		incoming[token]={"id":id,"peer":peer,"token":token,"give":give,"receive":receive}
		status="New offer from a friend."
		changed.emit()
		return
	if kind=="abort":
		# Only the authenticated proposer can authorize this receiver-side refund.
		if matches(row,peer,give,receive,false) and row.state=="prepared":
			if model().abort_trade(token):status="Your friend cancelled the offer."
		if incoming.has(token) and incoming[token].peer==peer and incoming[token].give==give and incoming[token].receive==receive:
			incoming.erase(token)
		changed.emit()
		return
	if kind=="commit":
		if not matches(row,peer,give,receive,false):return
		if row.state=="prepared" and model().commit_trade(token):status="Trade complete."
		if model().trade_state(token)=="committed":send(id,"done",token,give,receive)
		changed.emit()
		return
	if not matches(row,peer,give,receive,true):return
	match kind:
		"prepared":
			if row.state=="prepared" and model().commit_trade(token):status="Committed. Confirming friend's receipt."
			var decided:Dictionary=model().trade_record(token)
			if decided.state!="prepared":record_message(id,decided)
		"decline":
			if row.state=="prepared" and model().abort_trade(token):status="Your friend declined. Card returned."
			var decided:Dictionary=model().trade_record(token)
			if decided.state=="committed":record_message(id,decided)
		"done":
			if row.state=="committed":status="Trade complete on both devices."
	changed.emit()

func cycle_card(is_give:bool):
	if is_give:give_index=posmod(give_index+1,CARDS.size())
	else:receive_index=posmod(receive_index+1,CARDS.size())
	changed.emit()

func draw(id:int,back:Callable):
	selected_peer=id
	game.state="online_lobby"
	game.draw_menu_background(.94)
	game.caption("Ship Cards trade",Vector2(55,38),44)
	game.caption("One-for-one exchanges with authenticated friends. No currency required for trades.",Vector2(57,109),17,game.MUTED)
	game.menu_card(Rect2(55,149,1040,380),game.ICE)
	var ready:=valid_peer(id) and model()!=null
	if not ready:
		game.caption("Connect to the same saved friend to resume.",Vector2(76,193),23,game.GOLD)
	else:
		game.wrapped_caption("Trading with "+session.member(id).name,Vector2(78,171),980,21,game.ICE)
		var queued:=offer_for(id)
		var awaiting:=pending(id)
		if not queued.is_empty():
			game.caption("You give: "+queued.receive,Vector2(78,241),28,game.WHITE)
			game.caption("You receive: "+queued.give,Vector2(78,281),28,game.GOLD)
			var have:int=model().snapshot(0).counts.get(queued.receive,0)
			game.caption("You own %d of the requested card."%have,Vector2(78,328),17,game.MUTED)
			game.button("Accept exactly this trade",Vector2(78,378),365,answer.bind(id,true),true).disabled=have<=0 or model().read_only
			game.button("Decline",Vector2(467,378),230,answer.bind(id,false))
		elif not awaiting.is_empty():
			var row:Dictionary=awaiting[0]
			game.caption("Reserved: "+row.give,Vector2(78,230),26,game.WHITE)
			game.caption("Will receive: "+row.receive,Vector2(78,274),26,game.GOLD)
			game.wrapped_caption("Waiting for the other device. Reconnect to this same friend to recover. Reserved cards stay safe; the receiver cannot refund until the proposer sends a decision.",Vector2(78,320),960,17,game.MUTED)
			game.button("Check/retry with friend",Vector2(78,418),365,sync_lobby.bind(true))
			if row.proposer:game.button("Cancel uncommitted offer",Vector2(471,418),400,cancel.bind(id,row.token))
		else:
			var give:String=CARDS[give_index]
			var receive:String=CARDS[receive_index]
			var have:int=model().snapshot(0).counts.get(give,0)
			game.button("You give: %s (%d owned)"%[give,have],Vector2(78,241),474,cycle_card.bind(true))
			game.button("You receive: "+receive,Vector2(570,241),504,cycle_card.bind(false))
			game.wrapped_caption("Choosing Send reserves one card. Your friend must explicitly accept the exact offer; if they decline, your card is returned. A last equipped copy will be unequipped.",Vector2(78,303),975,17,game.MUTED)
			game.button("Send exact offer",Vector2(78,398),360,begin_offer.bind(id,give,receive),true).disabled=have<=0 or give==receive or model().read_only
			game.button("Reconcile prior trades",Vector2(467,398),360,sync_lobby.bind(true))
	game.wrapped_caption(status,Vector2(78,484),980,15,game.GOLD)
	game.button("Back to lobby",Vector2(56,565),270,back)
	game.setup_spatial_menu()
