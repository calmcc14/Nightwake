extends SceneTree

const Deck=preload("res://FlightDeck.tscn")
var g
var checks:=0
var failures:=0

func _initialize(): call_deferred("run")

func check(ok: bool, detail: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(detail)

func offer(key: String) -> Button:
	return dock_control("buy",key)

func dock_control(action: String, key: String) -> Button:
	for b in g.buttons:
		if b.get_meta("dock_action",[])==[0,action,key]: return b
	return Button.new()

func has_note(fragment: String) -> bool:
	return g.ui.get_children().any(func(n): return n is Label and fragment in n.text)

func run():
	var deck=Deck.instantiate()
	g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://shop-compare-test.cfg"
	root.add_child(deck)
	await process_frame
	g.set_physics_process(false)
	g.set_process(false)
	g.sound=false
	g.music=false
	g.launch(1)
	g.start_exchange()
	var q: Dictionary=g.pilots[0]
	g.dock[0].stock=["Ballast plate","Glass lens","Emberling"]
	q.wallet=100
	q.cargo["Ballast plate"]=1
	q.pet="Mender"
	q.unlocked_pets=["Mender","Emberling"]
	g.show_shop()
	check(has_note("1 owned / stacks to 2"),"Duplicate's safe stack comparison is visible without hover")
	check("1 owned / stacks to 2" in offer("Ballast plate").tooltip_text,"Duplicate tooltip repeats the owned amount")
	check("owned / stacks" not in offer("Glass lens").tooltip_text,"New equipment is not mislabeled")
	check(has_note("Replaces Mender"),"Pet replacement visible without hover")
	check("Replaces Mender" in offer("Emberling").tooltip_text,"Pet comparison in detail tooltip")
	var lock := dock_control("lock","Ballast plate")
	check(lock.text=="Reserve","Unheld stock offers a plain Reserve action")
	lock.pressed.emit()
	check("Ballast plate" in q.locked_items and dock_control("lock","Ballast plate").text=="Release","Reservation action changes the button to Release")
	check(has_note("Reserved") and "stay after rerolling" in offer("Ballast plate").tooltip_text,"The held state is visible without hover and its rule is explained")
	dock_control("reroll","").pressed.emit()
	check("Ballast plate" in g.dock[0].stock and dock_control("lock","Ballast plate").text=="Release","Reservation survives an actual reroll")
	dock_control("lock","Ballast plate").pressed.emit()
	check("Ballast plate" not in q.locked_items and dock_control("lock","Ballast plate").text=="Reserve","Release makes the offer rerollable again")
	g.dock[0].stock=["Ballast plate","Glass lens","Emberling"]
	q.wallet=100
	g.show_shop()
	var price: int=g.price_for("Ballast plate")
	check(has_note("%d scrap left after buying"%(100-price)), "Affordable gear shows the remaining balance without hover")
	var lens_price: int=g.price_for("Glass lens")
	check("%d scrap left after buying"%(100-lens_price) in offer("Glass lens").tooltip_text,"Each tooltip previews its own purchase balance")
	var pet_price: int=g.price_for("Emberling")
	check("%d scrap left after buying"%(100-pet_price) in offer("Emberling").tooltip_text,"Pet purchases preview their balance too")
	offer("Ballast plate").pressed.emit()
	check(q.wallet==100-price and q.cargo["Ballast plate"]==2,"Existing buy action still buys correct priced gear")
	q.wallet=lens_price
	g.show_shop()
	check(not offer("Glass lens").disabled and "0 scrap left after buying" in offer("Glass lens").tooltip_text,"Exact funds display zero and still allow purchase")
	q.wallet=0
	g.show_shop()
	check("Need %d more scrap"%lens_price in offer("Glass lens").tooltip_text and "left after buying" not in offer("Glass lens").tooltip_text,"Unaffordable offers show the exact shortfall instead of a negative balance")
	check(has_note("Need ") and offer("Glass lens").disabled,"Unaffordable offer still shows shortfall and cannot be bought")
	g.FlightSave.remove(g.settings_path,false)
	deck.queue_free()
	await process_frame
	print("Exchange comparators: %d/%d checks passed."%[checks-failures,checks])
	quit(1 if failures else 0)
