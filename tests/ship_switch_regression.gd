extends SceneTree

const Deck := preload("res://FlightDeck.tscn")
const Livery := preload("res://scripts/ship_livery.gd")
var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func expect(ok: bool, message: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func open_deck(path: String) -> Node:
	var deck := Deck.instantiate()
	var game = deck.get_node("GameViewport/FlightGame")
	game.settings_path=path
	game.online.profile_path=path+".online"
	root.add_child(deck)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound=false
	game.music=false
	return deck

func run():
	var path := "user://ship-switch-test-%d.cfg"%OS.get_process_id()
	var deck := open_deck(path)
	var g = deck.get_node("GameViewport/FlightGame")
	await process_frame
	for control in g.buttons:
		if control.text=="Ship Workshop":
			control.pressed.emit()
			break
	expect(g.state=="ship_workshop","Workshop is reachable from the hangar")
	var w = g.workshop
	var first: String=w.model
	var second: String=w.available_ships()[1]
	expect(first!=second and not w.available_ships().has("Interceptor"),"Only eligible ships can be browsed")
	var cell:=Vector2i(16,16)
	var center: int=Livery.cell_index(cell)
	w.choose_color(Color.AQUA)
	w.start_stroke((Vector2(cell)+Vector2(.5,.5))*12,false)
	w.end_stroke()
	w.next_ship_btn.pressed.emit()
	expect(w.model==first and w.draft.pixels.get(center)==Color.AQUA,"Navigation cannot discard unsaved art")
	w.save()
	w.next_ship_btn.pressed.emit()
	expect(w.model==second and g.local_hull(0)==first,"Next previews another ship without equipping")
	expect(w.draft.pixels.is_empty() and w.undo_stack.is_empty(),"New hull has independent art and undo history")
	w.previous_ship_btn.pressed.emit()
	expect(w.model==first and w.draft.pixels.get(center)==Color.AQUA,"Previous restores the first hull design")
	w.next_ship_btn.pressed.emit()
	w.choose_color(Color.ORANGE)
	w.start_stroke((Vector2(cell)+Vector2(.5,.5))*12,false)
	w.end_stroke()
	var gear: String=w.available_gear[0]
	w.populate_gear(gear)
	w.select_gear(0)
	w.start_stroke(Vector2(72,220),false)
	w.end_stroke()
	w.save()
	var second_design: Dictionary=w.draft.duplicate(true)
	expect(second_design.pixels.get(center)==Color.ORANGE and second_design.mounts.has(gear),"Second hull saves its own paint and mount")
	var before: Array=[g.local_hull(1),g.tracks[0],g.hardpoints[0]]
	var original_path: String=g.settings_path
	g.settings_path=path+"/absent/settings.cfg"
	w.equip_btn.pressed.emit()
	expect(g.local_hull(0)==first and w.status.text.begins_with("Couldn't"),"A failed save does not equip the preview")
	g.settings_path=original_path
	w.equip_btn.pressed.emit()
	expect(g.local_hull(0)==second and w.equip_btn.text.begins_with("Equipped"),"Equip control changes the active hull for this pilot")
	expect(before==[g.local_hull(1),g.tracks[0],g.hardpoints[0]],"Other pilot and current weapons are unchanged")
	deck.queue_free()
	await process_frame
	deck=open_deck(path)
	g=deck.get_node("GameViewport/FlightGame")
	await process_frame
	expect(g.local_hull(0)==second,"Equipped ship survives a restart")
	expect(Livery.read(path,0,first).pixels.get(center)==Color.AQUA,"First paint survives the restart too")
	g.launch(1)
	expect(g.pilots.size()==1 and g.pilots[0].rig==second and g.pilots[0].workshop==second_design,"A real local flight spawns the equipped decorated ship")
	print("%d ship switching checks; %d failures"%[checks,failures])
	deck.queue_free()
	await process_frame
	quit(1 if failures else 0)
