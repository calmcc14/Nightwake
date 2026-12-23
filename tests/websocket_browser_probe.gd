extends Node
const Session=preload("res://scripts/online_session.gd")
const Cards=preload("res://scripts/ship_cards.gd")
const CardTrade=preload("res://scripts/card_trade.gd")
var net=Session.new()
var ship_cards
var trade
var is_web:=false
var deadline:=0
var friend_requested:=false
var token:=""
var profile_path:="user://crossplay-probe-cards.cfg"
func _ready():
	is_web=OS.has_feature("web")
	net.name="Session"
	net.profile_path="user://web-crossplay-probe-profile.cfg"
	add_child(net)
	ship_cards=Cards.new(profile_path)
	if not ship_cards.award(0,"fixture", "Anvil" if is_web else "Scout"):
		fail("Fresh fixture failed")
		return
	trade=CardTrade.new(self,net)
	deadline=Time.get_ticks_msec()+60000
	if is_web:
		var invite:String=JavaScriptBridge.eval("decodeURIComponent(location.hash.slice(1))")
		if not net.join_invite(invite): fail("Browser rejected invite")
	else:
		var args:=OS.get_cmdline_user_args()
		var port:=int(args[0]) if not args.is_empty() else 39188
		if not net.host_websocket("127.0.0.1",port): fail("Host could not listen")
		print("PROBE_INVITE "+net.websocket_invite())
func online_refresh_loadout(_ready:bool):
	# Probe owns no equipped modifiers; trade's actual ledger and session RPC
	# still run unchanged. Full native flight/receipt tests exercise loadouts.
	pass
func _process(_dt):
	if Time.get_ticks_msec()>deadline: fail("Handshake/card trade timed out")
	if not net.has_partner(): return
	var id:int=net.partner_id
	if is_web:
		if net.friend_request=="incoming": net.answer_friend(true)
		if not net.is_friend(): return
		if token.is_empty():
			var offer:Dictionary=trade.offer_for(id)
			if offer.is_empty(): return
			if offer.give!="Scout" or offer.receive!="Anvil" or not trade.answer(id,true):
				fail("Browser did not accept exact authenticated offer")
				return
			token=offer.token
	else:
		if not friend_requested:
			friend_requested=true
			net.request_friend()
		if not net.is_friend(): return
		if token.is_empty():
			if not trade.begin_offer(id,"Scout","Anvil"):
				fail("Native host could not offer its Scout")
				return
			var pending:Array=trade.pending(id)
			if pending.size()!=1: fail("Invalid durable reservation");return
			token=pending[0].token
	if ship_cards.trade_state(token)=="committed":
		var persisted=Cards.new(profile_path)
		var counts:Dictionary=persisted.snapshot(0).counts
		if persisted.trade_state(token)!="committed" or counts.get("Scout",0)!=(1 if is_web else 0) or counts.get("Anvil",0)!=(0 if is_web else 1):
			fail("Wrong persisted card counts")
			return
		print("PROBE_BROWSER_OK" if is_web else "PROBE_HOST_OK")
		set_process(false)
func fail(message:String):
	push_error(message)
	set_process(false)
	get_tree().quit(1)
