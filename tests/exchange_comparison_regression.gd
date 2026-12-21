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
	for b in g.buttons:
		if b.get_meta("dock_action",[])==[0,"buy",key]: return b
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
	var price: int=g.price_for("Ballast plate")
	offer("Ballast plate").pressed.emit()
	check(q.wallet==100-price and q.cargo["Ballast plate"]==2,"Existing buy action still buys correct priced gear")
	q.wallet=0
	g.show_shop()
	check(has_note("Need ") and offer("Glass lens").disabled,"Unaffordable offer still shows shortfall and cannot be bought")
	g.FlightSave.remove(g.settings_path,false)
	deck.queue_free()
	await process_frame
	print("Exchange comparators: %d/%d checks passed."%[checks-failures,checks])
	quit(1 if failures else 0)
