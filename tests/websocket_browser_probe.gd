extends Node
## Actual exported Web client and native host use the full FlightGame scene.
## Combat completion is deliberately a deterministic host fixture.
const Deck=preload("res://FlightGame.tscn")
const Cards=preload("res://scripts/ship_cards.gd")
var game
var net
var is_web:=false
var failed:=false

func _ready():
	run.call_deferred()

func require(ok:bool,message:String)->bool:
	if not ok:
		failed=true
		push_error(message)
		get_tree().quit(1)
	else:
		print("PROBE_CHECK "+message)
	return ok

func wait_for(condition:Callable, seconds:=60.0)->bool:
	var deadline:=Time.get_ticks_msec()+int(seconds*1000)
	while not condition.call() and Time.get_ticks_msec()<deadline:
		await get_tree().process_frame
	return condition.call()

func count(key:String)->int:
	return game.ship_cards.snapshot(0).counts.get(key,0)

func run():
	is_web=OS.has_feature("web")
	game=Deck.instantiate()
	game.name="FlightGame"
	game.polish_nightmare=false
	game.settings_path="user://web-crossplay-flight.cfg"
	game.online.profile_path=game.settings_path+".online"
	add_child(game)
	net=game.online
	game.sound=false
	game.music=false
	game.open_online()
	var own:="Anvil" if is_web else "Scout"
	var other:="Scout" if is_web else "Anvil"
	if not require(game.ship_cards.award(0,"fixture",own),"Fresh fixture card"):return
	game.rig=own
	if is_web:
		var invite:String=JavaScriptBridge.eval("decodeURIComponent(location.hash.slice(1))")
		if not require(net.join_invite(invite),"Browser accepts invite"):return
	else:
		var args:=OS.get_cmdline_user_args()
		var port:=int(args[0]) if not args.is_empty() else 39188
		if not require(net.host_websocket("127.0.0.1",port),"Native private host"):return
		print("PROBE_INVITE "+net.websocket_invite())
	if not require(await wait_for(net.has_partner),"Real peer joins: "+net.note):return
	if is_web:
		if not require(await wait_for(func():return net.friend_request=="incoming"),"Authenticated friend request"):return
		net.answer_friend(true)
	else:
		net.request_friend()
	if not require(await wait_for(func():return net.is_friend()),"Authenticated friendship"):return
	var trade=game.online_menu.trade
	if is_web:
		if not require(await wait_for(func():return not trade.offer_for(net.partner_id).is_empty()),"Exact trade offer received"):return
		var offer:Dictionary=trade.offer_for(net.partner_id)
		if not require(offer.give==other and offer.receive==own and trade.answer(net.partner_id,true),"Browser accepts trade"):return
	else:
		if not require(trade.begin_offer(net.partner_id,own,other),"Native offers trade"):return
	if not require(await wait_for(func():return count(own)==0 and count(other)==1),"Trade committed"):return
	var persisted=Cards.new(game.settings_path)
	if not require(persisted.snapshot(0).counts[other]==1 and persisted.snapshot(0).counts[own]==0,"Traded cards persisted"):return
	if not require(game.ship_cards.equip(0,[other]),"Equip received card"):return
	game.online_refresh_loadout(true)
	var frames:=[0]
	net.frame_received.connect(func(_rev,_data):frames[0]+=1)
	if not is_web:
		if not require(await wait_for(game.online_can_launch),"Two peers ready"):return
		game.launch(2)
		var slot:int=net.pilot_slot(net.partner_id)
		if not require(slot>0 and game.pilots[slot].get("ship_cards_equipped",[])==[own],"Native applies browser's traded card"):return
		var initial:Vector2=game.pilots[slot].p
		if not require(await wait_for(func():return net.has_fresh_controls(slot) and net.controls(slot).get("move",Vector2.ZERO).x>0.8),"Host sees browser movement RPC"):return
		if not require(await wait_for(func():return game.pilots[slot].p.x>initial.x+25),"Host simulates guest movement"):return
		# Give the browser time to receive the moved ship's frame.
		await get_tree().create_timer(1.5).timeout
		game.score=1530
		for i in game.pilots.size():game.pilots[i].collection_stats={"crystals":40+i}
		game.boss_arrived=true
		game.swarm.clear()
		game.finish(true)
		if not require(count(own)==1,"Native earns flown hull"):return
		if not require(await wait_for(func():return not net.has_partner()),"Browser verifies results then disconnects"):return
	else:
		if not require(await wait_for(func():return game.state=="flight" and frames[0]>0),"Browser applies real authoritative frame"):return
		var slot:int=game.online_pilot
		var initial:Vector2=game.pilots[slot].p
		# Use the same RPC used by normal input polling; disable the redundant
		# local polling loop so headless browser focus cannot overwrite the sample.
		game.set_physics_process(false)
		var end:=Time.get_ticks_msec()+10000
		while game.state=="flight" and game.pilots[slot].p.x<=initial.x+25 and Time.get_ticks_msec()<end:
			net.send_input(game.flight_network.revision,Vector2.RIGHT,Vector2.RIGHT,false,false)
			await get_tree().create_timer(0.05).timeout
		if not require(game.pilots[slot].p.x>initial.x+25 and frames[0]>1,"Browser sees host-simulated motion in subsequent frames"):return
		if not require(await wait_for(func():return game.state=="results"),"Browser receives authoritative completion"):return
		if not require(int(game.score)==1530 and count(own)==1 and count(other)==1,"Exact score and own-hull card received"):return
		var day:String=game.flight_network._guest_card_run.day
		var latest:Dictionary=game.daily_missions.last_completed(0,day)
		if not require(latest.get("score",-1)==1530 and latest.get("crystals",-1)==40+slot and latest.get("won",false),"Browser's own receipt metrics persisted"):return
		var reopened=Cards.new(game.settings_path)
		if not require(reopened.snapshot(0).counts[own]==1 and reopened.snapshot(0).counts[other]==1,"Browser reward survived ledger reload"):return
		for i in range(1,4):
			if not require(reopened.snapshot(i).counts.values().all(func(n):return n==0),"Other local seats untouched"):return
		net.close()
	print("PROBE_BROWSER_OK" if is_web else "PROBE_HOST_OK")
