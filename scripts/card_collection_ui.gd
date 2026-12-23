extends RefCounted
## Local collection management. Inventory and persistence are owned by ShipCards.
const Art=preload("res://scripts/ship_card_art.gd")
var g
var seat:=0
var note:=""
var set_name:="founder"
var opened_from_lobby:=false
const FILTERS := ["All", "Owned", "Missing", "Duplicates"]
var filter_index:=0

func _init(game): g=game

func open():
	opened_from_lobby=false
	seat=0
	set_name="founder"
	filter_index=0
	note=""
	draw()

func open_lobby():
	if g.online.running or g.online.mode==g.online.OFFLINE:return
	opened_from_lobby=true
	seat=0
	set_name="founder"
	filter_index=0
	note=""
	draw()

func lobby_changed():
	if opened_from_lobby and g.online.mode==g.online.OFFLINE:
		opened_from_lobby=false
		g.hangar()

func exit():
	if opened_from_lobby and g.online.mode!=g.online.OFFLINE and not g.online.running:
		opened_from_lobby=false
		g.online_menu.show()
	else:
		opened_from_lobby=false
		g.hangar()

func choose_set(name:String):
	if g.online.running or name not in ["founder","veteran"]:return
	set_name=name
	note=""
	draw()
	g.focus_menu_control("card_set",name)

func set_keys() -> Array:
	return g.ship_cards.FOUNDER_KEYS if set_name=="founder" else g.ship_cards.VETERAN_KEYS

func cycle_filter():
	if g.online.running:return
	filter_index=(filter_index+1)%FILTERS.size()
	draw()
	g.focus_menu_control("card_filter","cycle")

func visible_keys(data: Dictionary) -> Array:
	var result: Array=[]
	for key in set_keys():
		var quantity:=int(data.counts.get(key,0))
		if filter_index==0 or (filter_index==1 and quantity>0) or (filter_index==2 and quantity==0) or (filter_index==3 and quantity>1):
			result.append(key)
	return result

func owned_keys_count(data: Dictionary) -> int:
	var result:=0
	for key in set_keys():
		if int(data.counts.get(key,0))>0:result+=1
	return result

func badge_data() -> Dictionary:
	return g.ship_cards.BADGE if set_name=="founder" else g.ship_cards.VETERAN_BADGE

func badge_unlocked(data:Dictionary) -> bool:
	return data.badge if set_name=="founder" else data.veteran_badge

func notify_loadout_change():
	if opened_from_lobby and g.online.mode!=g.online.OFFLINE and not g.online.running:
		g.online_refresh_loadout(false)

func switch_seat(delta: int):
	if g.online.running or g.online.mode!=g.online.OFFLINE:return
	seat=posmod(seat+delta,4)
	note=""
	draw()

func snapshot() -> Dictionary:
	return g.ship_cards.snapshot(seat)

func all_owned(data: Dictionary) -> bool:
	return set_keys().all(func(key): return int(data.counts.get(key,0))>0)

func decorate(texture_hull: String, point: Vector2, dimensions: Vector2, owned: bool, badge:=false, badge_tier:=1):
	var art:=Art.new()
	art.hull_name=texture_hull
	art.unlocked=owned
	art.badge=badge
	art.badge_tier=badge_tier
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
	if opened_from_lobby or g.online.mode!=g.online.OFFLINE:seat=0
	g.state="ship_cards"
	g.clear_ui()
	var data:=snapshot()
	g.caption("CARD COLLECTION",Vector2(49,30),38,g.WHITE,false)
	g.caption("Earn cards in eligible flights or spend daily mission credits.",Vector2(51,78),17,g.MUTED,false)
	var prev:=btn("<",Vector2(798,34),43,switch_seat.bind(-1))
	prev.tooltip_text="Previous local pilot"
	var next:=btn(">",Vector2(1051,34),43,switch_seat.bind(1))
	next.tooltip_text="Next local pilot"
	prev.disabled=opened_from_lobby or g.online.mode!=g.online.OFFLINE
	next.disabled=prev.disabled
	var who: Label=g.caption("PILOT %02d"%(seat+1),Vector2(846,44),18,g.ICE,false)
	who.size.x=202
	who.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var founder:=btn("Founder set (4)",Vector2(50,104),170,choose_set.bind("founder"),set_name=="founder")
	var veteran:=btn("Veteran set (3)",Vector2(226,104),170,choose_set.bind("veteran"),set_name=="veteran")
	founder.size.y=34;veteran.size.y=34
	founder.set_meta("card_set","founder");veteran.set_meta("card_set","veteran")
	var filter:=btn("Filter: "+FILTERS[filter_index],Vector2(410,104),203,cycle_filter)
	filter.size.y=34
	filter.set_meta("card_filter","cycle")
	filter.tooltip_text="Cycle All, Owned, Missing, and Duplicates. Duplicates are cards with at least two copies."
	g.caption("%d / %d collected"%[owned_keys_count(data),set_keys().size()],Vector2(625,112),16,g.ICE,false)
	var credits: Label=g.caption("Mission credits: %d"%data.credits,Vector2(810,110),17,g.GOLD,false)
	credits.size.x=279
	credits.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for i in 3:
		var x:=50+i*347
		var key: String=data.equipped[i] if i<data.equipped.size() else ""
		g.menu_card(Rect2(x,143,335,55),g.ICE)
		g.caption("Slot %d  /  %s"%[i+1,key if not key.is_empty() else "Empty"],Vector2(x+14,158),19,g.WHITE,false)
	var shown:=visible_keys(data)
	if shown.is_empty():
		g.menu_card(Rect2(50,214,1041,229),g.MUTED)
		g.caption("No cards match this filter.",Vector2(70,260),24,g.WHITE,false)
		g.caption("Cycle the filter to see other cards in this set.",Vector2(70,298),17,g.MUTED,false)
	for i in shown.size():
		var key: String=shown[i]
		var x: int=50+int((1041-(shown.size()*263-11))/2.0)+i*263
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
		if qty<=0:action.tooltip_text="Win an eligible flight with this ship to earn the card."
		elif not attached and data.equipped.size()>=3:action.tooltip_text="Detach one of your three cards first."
	var unlocked:=badge_unlocked(data)
	var info:=badge_data()
	g.menu_card(Rect2(50,456,1041,95),g.GOLD if unlocked else g.MUTED)
	decorate("Scout",Vector2(61,461),Vector2(90,82),unlocked,true,1 if set_name=="founder" else 2)
	g.caption(str(info.name)+"  /  "+("UNLOCKED" if unlocked else "%d/%d collected"%[owned_keys_count(data),set_keys().size()]),Vector2(163,467),19,g.GOLD if unlocked else g.WHITE,false)
	g.caption(str(info.description)+" permanently in eligible flights.",Vector2(163,496),16,g.MUTED,false)
	g.caption("Exchange consumes one of each card in this set.",Vector2(163,521),15,g.MUTED,false)
	var exchange:=btn("Badge unlocked" if unlocked else "Exchange full set",Vector2(804,483),270,confirm_exchange,not unlocked)
	exchange.disabled=unlocked or not all_owned(data)
	if not unlocked and not all_owned(data):exchange.tooltip_text="Own at least one of each card in this set."
	var trade:=btn("Trade with a friend",Vector2(50,564),305,open_trade)
	trade.disabled=seat!=0 or (OS.has_feature("web") and not g.online.has_method("join_websocket"))
	trade.tooltip_text="Trading is in an idle online lobby, between the host and connected guest. Use Pilot 01."
	var daily:=btn("Daily missions",Vector2(366,564),275,open_missions)
	daily.disabled=opened_from_lobby or g.online.mode!=g.online.OFFLINE
	if daily.disabled:daily.tooltip_text="Daily missions are available from the local hangar."
	btn("Back to lobby" if opened_from_lobby else "Back to hangar",Vector2(850,564),240,exit)
	g.caption(note if not note.is_empty() else ("Card save unavailable. Existing records are protected." if g.ship_cards.read_only else "Only earned mission credits buy cards. No real-money purchases."),Vector2(50,610),16,g.ICE,false)
	g.setup_spatial_menu()
	if not focus_key.is_empty():g.focus_menu_control("ship_card",focus_key)

func toggle_card(key: String):
	if g.online.running:return
	var data:=snapshot()
	var equipped: Array=data.equipped.duplicate()
	if key in equipped:equipped.erase(key)
	elif data.counts.get(key,0)>0 and equipped.size()<3:equipped.append(key)
	else:return
	if g.ship_cards.equip(seat,equipped):
		note="Card loadout saved."
		notify_loadout_change()
	else:note="Could not save. Card loadout unchanged."
	draw(key)

func purchase(key: String):
	if g.online.running:return
	var before:=snapshot()
	if before.credits<g.ship_cards.CARD_PRICE:return
	if g.ship_cards.buy(seat,key):note="Bought one %s card for %d mission credits."%[key,g.ship_cards.CARD_PRICE]
	else:note="Could not buy card. Credits and inventory unchanged."
	draw()

func open_missions():
	g.daily_missions.show(seat)

func confirm_exchange():
	if g.online.running:return
	var data:=snapshot()
	if badge_unlocked(data) or not all_owned(data):return
	g.state="ship_cards_confirm"
	g.clear_ui()
	g.caption("EXCHANGE COMPLETE SET?",Vector2(54,58),38,g.GOLD,false)
	g.caption("One of each: "+", ".join(set_keys())+".",Vector2(56,125),21,g.WHITE,false)
	g.caption("The permanent "+str(badge_data().name)+" cannot be traded or earned repeatedly.",Vector2(56,163),20,g.MUTED,false)
	g.caption("Attached cards that reach zero owned will be removed from their slots.",Vector2(56,208),18,g.MUTED,false)
	btn("Keep my cards",Vector2(56,304),340,draw)
	btn("Exchange %d cards"%set_keys().size(),Vector2(418,304),340,exchange_set,true)
	g.cancel_confirmation=draw
	g.setup_spatial_menu()

func exchange_set():
	if g.online.running:return
	if g.ship_cards.redeem(seat,set_name):
		note=str(badge_data().name)+" unlocked permanently."
		notify_loadout_change()
	else:note="Could not exchange set. Cards unchanged."
	draw()

func open_trade():
	if seat!=0 or (OS.has_feature("web") and not g.online.has_method("join_websocket")) or g.online.running:return
	if g.online.has_partner():
		g.online_menu.open_card_trade()
	else:
		g.open_online()
