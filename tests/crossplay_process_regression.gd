extends SceneTree
## This fixture uses two independent Godot processes and real ENet packets.
## It can run on separate OSes using a private invite copied between consoles.
const Deck = preload("res://FlightGame.tscn")
const Cards = preload("res://scripts/ship_cards.gd")
var failed := false
var game
var host := false
var run_id := ""

func _initialize():
	run.call_deferred()

func require(condition:bool, message:String)->bool:
	if not condition:
		failed=true
		push_error(message)
		quit(1)
	else:
		print("OK: "+message)
	return condition

func wait_for(condition:Callable, seconds:=60.0)->bool:
	var deadline:=Time.get_ticks_msec()+int(seconds*1000)
	while not condition.call() and Time.get_ticks_msec()<deadline:
		await process_frame
	return condition.call()

func count(key:String)->int:
	return game.ship_cards.snapshot(0).counts[key]

func run():
	var args:=OS.get_cmdline_user_args()
	if not require(args.size()==3 and args[0] in ["host","guest"],"Args: host <reachable IP> <port> OR guest <invite> <unused>"):return
	host=args[0]=="host"
	run_id=Crypto.new().generate_random_bytes(8).hex_encode()
	var role="host" if host else "guest"
	var own="Scout" if host else "Anvil"
	var other="Anvil" if host else "Scout"
	var branch=Node.new()
	branch.name="CrossPlayFixture"
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(),branch.get_path())
	game=Deck.instantiate()
	game.name="FlightGame"
	game.polish_nightmare=false
	game.settings_path="user://compat-fixture-"+run_id+".cfg"
	game.online.profile_path=game.settings_path+".online"
	branch.add_child(game)
	game.sound=false
	game.music=false
	game.open_online()
	game.online_menu.display_name=OS.get_name()+" "+role
	print("PLATFORM "+OS.get_name()+" / "+Engine.get_version_info().string+" / "+game.online.PROTOCOL)
	if not require(game.online.profile_id.length()==32 and game.online.profile_id.is_valid_hex_number(false),"Platform-independent profile ID"):return
	if not require(game.ship_cards.award(0,run_id,own),"Earned fixture card"):return
	if host:
		game.online_menu.host_address=args[1]
		game.online_menu.host_port=args[2]
		game.online_menu._host()
		if not require(game.state=="online_lobby","Native ENet host ready"):return
		print("INVITE "+game.online.invite_code())
	else:
		game.online_menu.invite=args[1]
		game.online_menu._join()
	if not require(await wait_for(func():return game.online.has_partner(),300),"Independent peer connects"):return
	if host:
		game.online.request_friend()
	else:
		if not require(await wait_for(func():return game.online.friend_request=="incoming"),"Remote friend request received"):return
		game.online.answer_friend(true)
	if not require(await wait_for(func():return game.online.is_friend()),"Authenticated friend relationship"):return
	var trade=game.online_menu.trade
	if host:
		if not require(trade.begin_offer(game.online.partner_id,own,other),"Exact offer reserved"):return
	else:
		if not require(await wait_for(func():return not trade.offer_for(game.online.partner_id).is_empty()),"Exact remote offer arrives"):return
		var offer:Dictionary=trade.offer_for(game.online.partner_id)
		if not require(offer.give==other and offer.receive==own,"Card keys retain exact identity across processes"):return
		if not require(trade.answer(game.online.partner_id,true),"Recipient confirms offer"):return
	if not require(await wait_for(func():return count(own)==0 and count(other)==1),"One-for-one trade committed"):return
	var restored=Cards.new(game.settings_path)
	if not require(restored.snapshot(0).counts[other]==1 and restored.snapshot(0).counts[own]==0,"Card ledger survives disk reload"):return
	for seat in range(1,4):
		if not require(restored.snapshot(seat).counts.values().all(func(n):return n==0),"Other seat inventory remains private and unchanged"):return
	if not require(game.ship_cards.equip(0,[other]),"Attach newly traded card"):return
	game.online_refresh_loadout(true)
	if host:
		if not require(await wait_for(game.online_can_launch),"Both independent pilots ready"):return
		game.launch(2)
		game.set_physics_process(false)
		var peer_slot:int=game.online.pilot_slot(game.online.partner_id)
		if not require(peer_slot>0 and game.pilots[peer_slot].get("ship_cards_equipped",[])==[own],"Host applies friend's traded card"):return
		await create_timer(1.0).timeout
		game.score=1530
		game.boss_arrived=true
		game.swarm.clear()
		game.finish(true)
		if not require(await wait_for(func():return not game.online.has_partner(),30),"Guest receives and verifies results before disconnect"):return
	else:
		if not require(await wait_for(func():return game.state=="flight"),"Guest starts coordinated co-op flight"):return
		if not require(await wait_for(func():return game.state=="results"),"Authoritative co-op results arrive"):return
		if not require(int(game.score)==1530,"Exact authoritative shared score survives wire serialization"):return
		game.online.close()
	game.online.close()
	print("CROSSPLAY PROCESS PASS "+role+" "+OS.get_name())
	quit(0)
