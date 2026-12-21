extends SceneTree
const Deck:=preload("res://FlightDeck.tscn")
const Livery:=preload("res://scripts/ship_livery.gd")
const Paint:=preload("res://scripts/ship_paint_tools.gd")
var g
var v: SubViewport
var checks:=0
var failures:=0
func _initialize(): run.call_deferred()
func expect(ok:bool,txt:String):
	checks+=1
	if not ok:failures+=1;push_error(txt)
func button(label:String) -> Button:
	for b in g.buttons:
		if b.text==label:return b
	return null
func push_mouse(pos:Vector2, down:bool):
	var e:=InputEventMouseButton.new()
	e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	v.push_input(e,true)
func drag_mouse(pos:Vector2,held:bool):
	var e:=InputEventMouseMotion.new()
	e.position=pos;e.global_position=pos
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	v.push_input(e,true)
func point(cell:Vector2i) -> Vector2:
	return Vector2(49,137)+(Vector2(cell)+Vector2(.5,.5))*12
func run():
	var d:=Deck.instantiate()
	g=d.get_node("GameViewport/FlightGame")
	g.settings_path="user://paint-regression-%d.cfg"%OS.get_process_id()
	g.online.profile_path=g.settings_path+".online"
	root.add_child(d);v=d.game_viewport
	g.set_process(false);g.set_physics_process(false);g.sound=false;g.music=false
	await process_frame
	var workshop:=button("Ship Workshop")
	var settings:=button("Settings")
	var quit_btn:=button("Quit Game")
	expect(workshop!=null and settings!=null and workshop.position.y<settings.position.y,"Ship Workshop sits directly above Settings")
	expect(quit_btn!=null and quit_btn.position.y>button("Pilot archive").position.y,"Quit Game is the bottom-most button")
	if workshop==null:quit(1);return
	workshop.pressed.emit()
	await process_frame
	var w=g.workshop
	expect(w.color_readout.text=="Paint: Mint  /  #82F1E6","The initial color has a persistent name and hex value")
	w.choose_color(Color("#182235"))
	w.pick_tool("Pencil")
	expect(w.color_readout.text=="Paint: Midnight  /  #182235","Dark paint remains identifiable after the status message changes")
	w.color_picker.color_changed.emit(Color("#73519f"))
	expect(w.color_readout.text=="Paint: Custom  /  #73519F","A custom color updates the readout without requiring color vision")
	w.choose_color(Color("#82f1e6"))
	var a:=Vector2i(12,16)
	var b:=Vector2i(21,16)
	push_mouse(point(a),true)
	drag_mouse(point(b),true)
	push_mouse(point(b),false)
	for cell in Paint.line(a,b):
		expect(w.draft.pixels.has(Livery.cell_index(cell)),"Rapid pen drag is continuous")
	expect(w.undo_stack.size()==1,"A drag is one undo step")
	w.undo();expect(w.draft.pixels.is_empty(),"Undo clears the complete stroke")
	var outside:=Vector2(450,288)
	push_mouse(outside,true)
	drag_mouse(point(a),true)
	push_mouse(point(a),false)
	expect(w.draft.pixels.is_empty(),"A gesture started outside the canvas never paints")
	push_mouse(point(a),true)
	drag_mouse(outside,true)
	drag_mouse(point(b),true)
	push_mouse(point(b),false)
	expect(w.draft.pixels.size()==1 and not w.draft.pixels.has(Livery.cell_index(b)),"Leaving the board ends the drag even if it re-enters held")
	w.undo()
	push_mouse(point(Vector2i(0,0)),true)
	drag_mouse(point(b),true)
	push_mouse(point(b),false)
	expect(w.draft.pixels.is_empty(),"Dragging from empty grid into the hull does not paint")
	var before:Dictionary=w.draft.duplicate(true)
	button("Grid  /  On").pressed.emit()
	expect(not w.show_grid and not Livery.grid_visible(g.settings_path),"Grid switch persists independently")
	expect(w.draft==before,"Grid switch never modifies paint")
	w.pick_tool("Round brush")
	push_mouse(point(a),true);push_mouse(point(a),false)
	var round_count:int=w.draft.pixels.size()
	expect(round_count>1,"Round brush has a multi-pixel nib")
	w.undo()
	w.pick_tool("Chisel pen")
	push_mouse(point(a),true);push_mouse(point(a),false)
	expect(w.draft.pixels.size()>1 and w.draft.pixels.size()<round_count,"Chisel pen has a different nib")
	w.pick_tool("Eyedropper")
	var original:Color=w.brush
	w.brush=Color.RED
	push_mouse(point(a),true);push_mouse(point(a),false)
	expect(w.brush==original and w.tool=="Pencil","Eyedropper samples without overwriting paint")
	w.undo()
	w.pick_tool("Line")
	push_mouse(point(a),true);drag_mouse(point(b),true)
	expect(w.draft.pixels.is_empty() and w.shape_points().size()>1,"Line drag previews without committing")
	push_mouse(point(b),false)
	expect(w.draft.pixels.size()==Paint.line(a,b).size(),"Line commits upon release")
	w.undo()
	w.pick_tool("Rectangle")
	var c:=Vector2i(18,17)
	push_mouse(point(a),true);drag_mouse(point(c),true);push_mouse(point(c),false)
	expect(w.draft.pixels.size()>4 and not w.draft.pixels.has(Livery.cell_index(Vector2i(15,15))),"Rectangle draws an outline")
	w.undo()
	var lo:=Vector2i(11,14)
	var hi:=Vector2i(24,19)
	var outline:=Paint.shape("Ellipse",lo,hi)
	expect(outline==Paint.shape("Ellipse",hi,lo) and not Vector2i(17,16) in outline,"Ellipse is an outline independent of drag direction")
	expect(outline.all(func(p): return Vector2i(lo.x+hi.x-p.x,p.y) in outline and Vector2i(p.x,lo.y+hi.y-p.y) in outline),"Even-sized outline reflects on both axes")
	expect(Paint.shape("Ellipse",a,b)==Paint.line(a,b) and Paint.shape("Ellipse",a,a)==[a],"Flat ellipse becomes a line and clicks become one pixel")
	button("Ellipse").pressed.emit()
	w.toggle_mirror()
	push_mouse(point(lo),true);drag_mouse(point(hi),true)
	var shown: Array[Vector2i]=w.shape_points()
	expect(not shown.is_empty() and w.draft.pixels.is_empty(),"Ellipse displays a preview before altering pixels")
	push_mouse(point(hi),false)
	var preview_indices:=shown.map(func(p): return Livery.cell_index(p))
	expect(w.draft.pixels.keys().all(func(i): return i in preview_indices) and preview_indices.all(func(i):return w.draft.pixels.has(i)),"Ellipse commits exactly the clipped, mirrored preview")
	expect(shown.all(func(p): return Livery.on_hull(p,"Scout") and Vector2i(p.x,31-p.y) in shown),"Mirrored preview is symmetric and stays on the hull")
	w.undo()
	expect(w.draft.pixels.is_empty(),"A mirrored ellipse is one undo step")
	w.toggle_mirror()
	push_mouse(point(lo),true);drag_mouse(outside,true);push_mouse(outside,false)
	expect(w.draft.pixels.is_empty(),"A shape dragged out of the canvas is canceled")
	w.pick_tool("Pencil")
	var t:=InputEventScreenTouch.new()
	t.index=0;t.pressed=true;t.position=Vector2(198,335)
	v.push_input(t,true)
	var second:=InputEventScreenTouch.new()
	second.index=1;second.pressed=true;second.position=outside
	v.push_input(second,true)
	var move:=InputEventScreenDrag.new()
	move.index=0;move.position=point(b)
	v.push_input(move,true)
	t.pressed=false;v.push_input(t,true)
	expect(not w.draft.pixels.has(Livery.cell_index(b)),"Touching another control cancels any active touch stroke")
	w.save()
	w.exit()
	button("Ship Workshop").pressed.emit()
	expect(not w.show_grid,"Saved grid setting reloads when workshop reopens")
	d.queue_free()
	await process_frame
	print("SHIP PAINT: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
