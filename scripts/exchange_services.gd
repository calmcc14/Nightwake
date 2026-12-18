extends RefCounted
## Shop actions that use the normal per-pilot Exchange and online dock authority.

const RECOVERY_COST := 4
const DEPOSIT := 3
const LOAN := 6
const PLEDGE := 3
const STASH_GOAL := 6
const PAGE_SIZE := 4

var game

func _init(flight):
	game=flight

func gift_recipient(pilot: int) -> int:
	if game.squad==2: return 1-pilot
	return game.dock[pilot].get("gift_recipient",-1)

func gift_choices(pilot: int, recipient := -1) -> Array:
	if recipient<0: recipient=gift_recipient(pilot)
	if recipient<0 or recipient>=game.squad or recipient==pilot: return []
	var receiver: Dictionary = game.pilots[recipient]
	var shelf: Array = game.dock[recipient].stock
	if game.dock[recipient].ready: return []
	if shelf.size()>=game.DOCK_OFFER_LIMIT and shelf.all(func(key):return key in receiver.locked_items): return []
	return game.dock[pilot].stock.filter(func(key): return game.GOODS.has(key) and game.equipment_available(key,recipient) and receiver.cargo.get(key,0)<2 and key not in shelf)

func choices(pilot: int, service: String) -> Array:
	match service:
		"gift": return gift_choices(pilot)
		"trade": return game.pilots[pilot].cargo.keys()
		"order": return game.Catalog.SETS.map(func(family): return family[0])
		"wish":
			var shelf: Array = game.dock[pilot].stock.filter(func(key): return game.GOODS.has(key))
			var all: Array = game.GOODS.keys().filter(func(key):return key not in shelf)
			all.sort()
			return shelf+all
	return []

func update(pilot: int, action: String, item: String):
	if game.state!="shop": return
	var entry: Dictionary = game.dock[pilot]
	var q: Dictionary = game.pilots[pilot]
	var section: String = entry.get("service","")
	var changed := true
	match action:
		"service":
			if item.begins_with("rescue:"):
				var target_text := item.trim_prefix("rescue:")
				if not target_text.is_valid_int(): return
				var slot := target_text.to_int()
				if entry.ready or q.hp<=0 or q.wallet<RECOVERY_COST or slot<0 or slot>=game.squad or slot==pilot: return
				var wing: Dictionary = game.pilots[slot]
				if wing.hp>0: return
				q.wallet-=RECOVERY_COST
				wing.hp=minf(2.0,wing.maxhp)
				wing.revive=0.0
				wing.shield=maxf(2.0,wing.shield)
				wing.p=game.safe_flight_site(q.p,Vector2.from_angle(q.a+PI)*42.0,14.0)
				game.dock[slot].note="Dock crew recovered your ship"
				entry.note="Pilot %d recovered / %d scrap spent"%[slot+1,RECOVERY_COST]
				game.cue("revive")
				game.show_shop()
				return
			if item.begins_with("gift:") and item.substr(5).is_valid_int():
				var recipient := item.substr(5).to_int()
				if recipient<0 or gift_choices(pilot,recipient).is_empty(): return
				entry.gift_recipient=recipient
				item="gift"
			elif item not in ["","menu","gift","gift_targets","trade","order","wish"]: return
			entry.service=item
			entry.service_page=0
		"page":
			var pages := maxi(1,ceili(float(choices(pilot,section).size())/PAGE_SIZE))
			entry.service_page=posmod(entry.get("service_page",0)+(1 if item=="next" else -1),pages)
		"pledge":
			if game.squad<2 or q.wallet<PLEDGE or entry.get("pledged",false): return
			entry.pledged=true
			q.wallet-=PLEDGE
			game.crew_stash+=PLEDGE
			entry.note="Contributed %d scrap to the crew" % PLEDGE
			if game.crew_stash>=STASH_GOAL:
				game.crew_stash-=STASH_GOAL
				for i in game.squad:
					var wing: Dictionary = game.pilots[i]
					wing.recovery*=.96
					var repair: float = game.repair_strength(wing,1.0)
					if wing.hp>0: wing.hp=minf(wing.maxhp,wing.hp+repair)
					game.dock[i].note="Crew upgrade installed / +%s repair and faster dash recharge" % String.num(repair,2)
		"loan":
			if q.get("scrap_debt",0)>0: return
			q.scrap_debt=LOAN
			q.wallet+=LOAN
			entry.note="Borrowed %d scrap / Repay up to 2 each wave" % LOAN
		"gift":
			if item not in gift_choices(pilot): return
			var recipient := gift_recipient(pilot)
			var receiver: Dictionary = game.pilots[recipient]
			var other: Dictionary = game.dock[recipient]
			if other.stock.size()>=game.DOCK_OFFER_LIMIT:
				for index in range(other.stock.size()-1,-1,-1):
					if other.stock[index] not in receiver.locked_items:
						other.stock.remove_at(index)
						break
			other.stock.append(item)
			entry.stock.erase(item)
			q.locked_items.erase(item)
			entry.note="Offer sent: "+item
			other.note="Offer from your wingmate: "+item
		"trade":
			if not q.cargo.has(item): return
			game.trade_in(item,pilot)
		"order":
			if not game.has_future_exchange() or q.wallet<DEPOSIT or not q.get("gear_order","").is_empty() or item not in choices(pilot,"order"): return
			if game.Catalog.MASTERY_HULLS.has(item) and game.Catalog.MASTERY_HULLS[item] not in q.get("blueprints",[]): return
			q.wallet-=DEPOSIT
			q.gear_order=item
			q.order_dock=game.planned_round()+1
			entry.note="Ordered %s for the next dock" % item
		"wish":
			if not game.GOODS.has(item): return
			var wish: Array = q.get("wishlist",[])
			if item in wish: wish.erase(item)
			else: wish.append(item)
			q.wishlist=wish
			game.remember_wishlist(pilot,wish)
			entry.note="Wishlist updated"
		_:
			changed=false
	if changed:
		game.cue("select",-16)
		game.show_shop()

func draw(pilot: int, x: float, width: float, inactive: bool):
	var entry: Dictionary = game.dock[pilot]
	var q: Dictionary = game.pilots[pilot]
	var section: String = entry.get("service","")
	if section=="menu":
		var rows := [
			["Borrow %d scrap" % LOAN if q.get("scrap_debt",0)==0 else "Loan balance: %d" % q.scrap_debt,"loan","",q.get("scrap_debt",0)>0],
			["Trade in equipment","service","trade",q.cargo.is_empty()],
			["Custom order · %d scrap" % DEPOSIT,"service","order",not game.has_future_exchange() or q.wallet<DEPOSIT or not q.get("gear_order","").is_empty()],
			["Equipment wishlist","service","wish",false]
		]
		if game.squad>1:
			rows.append(["Crew stash · %d / %d" % [game.crew_stash,STASH_GOAL],"pledge","",q.wallet<PLEDGE or entry.get("pledged",false)])
			rows.append(["Gift a shop offer","service","gift" if game.squad==2 else "gift_targets",
				not range(game.squad).any(func(slot): return not gift_choices(pilot,slot).is_empty())])
		var recovery_slot := -1
		if q.hp>0:
			for slot in game.squad:
				if game.pilots[slot].hp<=0:
					recovery_slot=slot
					break
		if recovery_slot>=0:
			rows.append(["Recover P%d / %d scrap"%[recovery_slot+1,RECOVERY_COST],"service","rescue:%d"%recovery_slot,q.wallet<RECOVERY_COST])
		if entry.has("delivery"):
			var price: int = game.price_for(entry.delivery,pilot)
			rows.append(["%d scrap · %s" % [price,entry.delivery],"buy",entry.delivery,q.wallet<price])
		for index in rows.size():
			var cell: Array = rows[index]
			var half := (width-43.0)*.5
			var position := Vector2(x+16+(index%2)*(half+11.0),263+floorf(index*.5)*58)
			var control: Button = game.dock_button(cell[0],position,half,cell[1],pilot,cell[2])
			control.disabled=inactive or cell[3]
			control.add_theme_font_size_override("font_size",15)
		var info := "Loans repay 2 scrap per survived wave."
		if game.squad>1: info+=game.localized(" A crew pledge costs 3 scrap and upgrades every ship when the stash reaches 6.")
		game.wrapped_caption(info,Vector2(x+17,494 if rows.size()>6 else 448),width-34,14,game.MUTED)
	elif section=="gift_targets":
		var row := 0
		for slot in game.squad:
			if slot==pilot: continue
			var label: String = game.localized("Send offer to Pilot %d")%(slot+1)
			var target: Button = game.dock_button(label,Vector2(x+16,263+row*54),width-32,"service",pilot,"gift:%d"%slot)
			target.disabled=inactive or gift_choices(pilot,slot).is_empty()
			row+=1
		game.dock_button("All services",Vector2(x+16,537),width-32,"service",pilot,"menu").disabled=inactive
	else:
		var options := choices(pilot,section)
		var pages := maxi(1,ceili(float(options.size())/PAGE_SIZE))
		var page := clampi(entry.get("service_page",0),0,pages-1)
		for index in options.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE).size():
			var item: String = options[page*PAGE_SIZE+index]
			var label := item
			match section:
				"trade": label="%s  /  +%d scrap" % [item,maxi(1,int(game.GOODS[item][0]*.55))]
				"wish": label=("[★] " if item in q.get("wishlist",[]) else "[  ] ")+item
			var control: Button = game.dock_button(label,Vector2(x+16,263+index*54),width-32,section,pilot,item)
			control.disabled=inactive
			if section=="order" and game.Catalog.MASTERY_HULLS.has(item):
				control.disabled=control.disabled or game.Catalog.MASTERY_HULLS[item] not in q.get("blueprints",[])
		if pages>1:
			var prev: Button = game.dock_button("Previous",Vector2(x+16,487),112,"page",pilot,"prev")
			var next: Button = game.dock_button("Next",Vector2(x+width-128,487),112,"page",pilot,"next")
			prev.disabled=inactive
			next.disabled=inactive
			game.caption("%d / %d" % [page+1,pages],Vector2(x+width*.5-24,495),15,game.MUTED)
		var back: Button = game.dock_button("All services",Vector2(x+16,537),width-32,"service",pilot,"menu")
		back.disabled=inactive
