extends RefCounted
## Local collection management. Inventory and persistence are owned by ShipCards.
const Art=preload("res://scripts/ship_card_art.gd")
var g
var seat:=0
var note:=""
const KEYS=["Scout","Anvil","Needle","Moth"]

func _init(game): g=game

func open():
	seat=0
	note=""
	draw()

func exit():
	g.hangar()

func switch_seat(delta: int):
	if g.online.running or g.online.mode!=g.online.OFFLINE:return
	seat=posmod(seat+delta,4)
	note=""
	draw()

func snapshot() -> Dictionary:
	return g.ship_cards.snapshot(seat)

func all_owned(data: Dictionary) -> bool:
	return KEYS.all(func(key): return int(data.counts.get(key,0))>0)

func decorate(texture_hull: String, point: Vector2, dimensions: Vector2, owned: bool, badge:=false):
	var art:=Art.new()
	art.hull_name=texture_hull
	art.unlocked=owned
	art.badge=badge
	art.position=point
	art.size=dimensions
	g.menu_parent.add_child(art)

func btn(label: String, at: Vector2, width: float, action: Callable, primary:=false) -> Button:
	var control: Button=g.button(label,at,width,action,primary)
	control.alignment=HORIZONTAL_ALIGNMENT_CENTER
	control.add_theme_font_size_override("font_size",16)
	return control

func draw(focus_key: String=""):
	if g.online.running:return
	if g.online.mode!=g.online.OFFLINE:seat=0
	g.state="ship_cards"
	g.clear_ui()
	var data:=snapshot()
	g.caption("CARD COLLECTION",Vector2(49,30),38,g.WHITE,false)
	g.caption("Earn cards in eligible local flights or spend daily mission credits.",Vector2(51,78),17,g.MUTED,false)
	var prev:=btn("<",Vector2(798,34),43,switch_seat.bind(-1))
	prev.tooltip_text="Previous local pilot"
	var next:=btn(">",Vector2(1051,34),43,switch_seat.bind(1))
	next.tooltip_text="Next local pilot"
	prev.disabled=g.online.mode!=g.online.OFFLINE
	next.disabled=prev.disabled
	var who: Label=g.caption("PILOT %02d"%(seat+1),Vector2(846,44),18,g.ICE,false)
	who.size.x=202
	who.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	g.caption("EQUIPPED CARDS  /  Up to three distinct perks in eligible local flights",Vector2(50,112),17,g.ICE,false)
	var credits: Label=g.caption("Mission credits: %d"%data.credits,Vector2(810,110),17,g.GOLD,false)
	credits.size.x=279
	credits.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for i in 3:
		var x:=50+i*347
		var key: String=data.equipped[i] if i<data.equipped.size() else ""
		g.menu_card(Rect2(x,143,335,55),g.ICE)
		g.caption("Slot %d  /  %s"%[i+1,key if not key.is_empty() else "Empty"],Vector2(x+14,158),19,g.WHITE,false)
	for i in KEYS.size():
		var key: String=KEYS[i]
		var x:=50+i*263
		var qty:=int(data.counts.get(key,0))
		var attached: bool=key in data.equipped
		g.menu_card(Rect2(x,214,252,229),g.ICE if attached else g.MUTED)
		decorate(key,Vector2(x+65,224),Vector2(122,105),qty>0)
		g.caption(key,Vector2(x+12,334),20,g.WHITE,false)
		var count: Label=g.caption("Owned: %d"%qty,Vector2(x+12,340),15,g.ICE,false)
		count.position=Vector2(x+12,362)
		g.caption(str(g.ship_cards.CATALOG[key].description),Vector2(x+12,384),15,g.MUTED,false)
		var label:="Detach" if attached else ("Attach" if qty>0 else "Not owned")
		var action:=btn(label,Vector2(x+12,408),110,toggle_card.bind(key),attached)
		var buy:=btn("Buy (%d)"%g.ship_cards.CARD_PRICE,Vector2(x+128,408),112,purchase.bind(key))
		buy.size.y=29
		buy.disabled=data.credits<g.ship_cards.CARD_PRICE
		buy.tooltip_text="Spend %d earned mission credits for one %s card. No real money."%[g.ship_cards.CARD_PRICE,key]
		buy.set_meta("card_buy",key)
		for choice in [action,buy]:
			choice.add_theme_font_size_override("font_size",14)
			for state in ["normal","hover","pressed","focus","disabled"]:
				var style:=choice.get_theme_stylebox(state).duplicate() as StyleBoxFlat
				style.content_margin_left=6
				style.content_margin_right=6
				choice.add_theme_stylebox_override(state,style)
		action.size.y=29
		action.disabled=not attached and (qty<=0 or data.equipped.size()>=3)
		action.set_meta("ship_card",key)
		if qty<=0:action.tooltip_text="Win an eligible local flight with this default ship to earn the card."
		elif not attached and data.equipped.size()>=3:action.tooltip_text="Detach one of your three cards first."
	var unlocked: bool=data.badge
	g.menu_card(Rect2(50,456,1041,95),g.GOLD if unlocked else g.MUTED)
	decorate("Scout",Vector2(61,461),Vector2(90,82),unlocked,true)
	g.caption("Founder's Badge  /  "+("UNLOCKED" if unlocked else "Collect all four"),Vector2(163,467),19,g.GOLD if unlocked else g.WHITE,false)
	g.caption(str(g.ship_cards.BADGE.description)+" permanently in eligible local flights.",Vector2(163,496),16,g.MUTED,false)
	g.caption("Exchange consumes one owned card of each hull.",Vector2(163,521),15,g.MUTED,false)
	var exchange:=btn("Badge unlocked" if unlocked else "Exchange full set",Vector2(804,483),270,confirm_exchange,not unlocked)
	exchange.disabled=unlocked or not all_owned(data)
	if not unlocked and not all_owned(data):exchange.tooltip_text="Own at least one of each default hull card."
	var trade:=btn("Trade with a friend",Vector2(50,564),305,open_trade)
	trade.disabled=seat!=0 or OS.has_feature("web")
	trade.tooltip_text="Trading is in an idle online lobby, between the host and connected guest. Use Pilot 01."
	btn("Daily missions",Vector2(366,564),275,open_missions)
	btn("Back to hangar",Vector2(850,564),240,exit)
	g.caption(note if not note.is_empty() else ("Card save unavailable. Existing records are protected." if g.ship_cards.read_only else "Only earned mission credits buy cards. No real-money purchases."),Vector2(50,610),16,g.ICE,false)
	g.setup_spatial_menu()
	if not focus_key.is_empty():g.focus_menu_control("ship_card",focus_key)

func toggle_card(key: String):
	var data:=snapshot()
	var equipped: Array=data.equipped.duplicate()
	if key in equipped:equipped.erase(key)
	elif data.counts.get(key,0)>0 and equipped.size()<3:equipped.append(key)
	else:return
	if g.ship_cards.equip(seat,equipped):note="Card loadout saved."
	else:note="Could not save. Card loadout unchanged."
	draw(key)

func purchase(key: String):
	var before:=snapshot()
	if before.credits<g.ship_cards.CARD_PRICE:return
	if g.ship_cards.buy(seat,key):note="Bought one %s card for %d mission credits."%[key,g.ship_cards.CARD_PRICE]
	else:note="Could not buy card. Credits and inventory unchanged."
	draw()

func open_missions():
	g.daily_missions.show(seat)

func confirm_exchange():
	var data:=snapshot()
	if data.badge or not all_owned(data):return
	g.state="ship_cards_confirm"
	g.clear_ui()
	g.caption("EXCHANGE COMPLETE SET?",Vector2(54,58),38,g.GOLD,false)
	g.caption("One Scout, Anvil, Needle and Moth card will be consumed.",Vector2(56,125),21,g.WHITE,false)
	g.caption("The permanent Founder's Badge cannot be traded or earned repeatedly.",Vector2(56,163),20,g.MUTED,false)
	g.caption("Attached cards that reach zero owned will be removed from their slots.",Vector2(56,208),18,g.MUTED,false)
	btn("Keep my cards",Vector2(56,304),340,draw)
	btn("Exchange 4 cards",Vector2(418,304),340,exchange_set,true)
	g.cancel_confirmation=draw
	g.setup_spatial_menu()

func exchange_set():
	if g.ship_cards.redeem(seat):note="Founder's Badge unlocked permanently."
	else:note="Could not exchange set. Cards unchanged."
	draw()

func open_trade():
	if seat!=0 or OS.has_feature("web") or g.online.running:return
	if g.online.has_partner():
		g.online_menu.open_card_trade()
	else:
		g.open_online()
