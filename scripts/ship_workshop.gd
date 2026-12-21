extends RefCounted

const Livery := preload("res://scripts/ship_livery.gd")
const Canvas := preload("res://scripts/ship_workshop_canvas.gd")
const Stamps := preload("res://scripts/ship_stamps.gd")
const COLORS := ["#eff2fe","#182235","#82f1e6","#5b86ff","#8d69ee","#f786b7","#ff685b","#ffce7a","#c1ee80","#39916a"]
var g
var seat := 0
var model := "Scout"
var draft: Dictionary
var saved: Dictionary
var undo_stack: Array[Dictionary]=[]
var redo_stack: Array[Dictionary]=[]
var brush := Color("#82f1e6")
var tool := "Pencil"
var mirror := false
var cursor := Vector2i(-1,-1)
var last_cell := Vector2i(-1,-1)
var action_before: Dictionary={}
var pad_mode := false
var dragging := false
var selected_gear := ""
var shelf := "gear"
var selected_stamp := "Star"
var stamp_rotation := 0
var stamp_size := 1
var scale_btn: Button
var canvas: Node2D
var status: Label
var gear_list: ItemList
var available_gear: Array = []
var undo_btn: Button
var redo_btn: Button
var mode_btn: Button
var mirror_btn: Button
var cursor_btn: Button
var save_btn: Button

func _init(deck): g=deck

func open():
	shelf="gear"
	seat=0
	model=g.local_hull(seat)
	load_selected()

func load_selected():
	draft=Livery.read(g.settings_path,seat,model)
	saved=draft.duplicate(true)
	undo_stack.clear();redo_stack.clear()
	tool="Pencil";cursor=Vector2i(-1,-1);pad_mode=false;dragging=false
	draw()

func switch_design(hull_change: bool):
	if draft!=saved:
		status.text="Save or discard this design before switching."
		return
	if hull_change: model=g.next_rig(model)
	else:
		seat=(seat+1)%4
		model=g.local_hull(seat)
	load_selected()

func exit() -> void:
	if pad_mode:
		pad_mode=false
		update_view("Cursor released.")
		return
	if draft!=saved:
		status.text="Unsaved design. Save it or use Discard changes."
		return
	g.hangar()

func draw():
	g.state="ship_workshop"
	g.clear_ui()
	g.caption("SHIP WORKSHOP",Vector2(47,38),38,g.WHITE,false)
	g.caption("PAINT BAY   /   Pixels and hardpoints only. Flight stats stay the same.",Vector2(49,86),16,g.MUTED,false)
	var wrap := Control.new()
	wrap.position=Vector2(49,137);wrap.size=Vector2(384,384);wrap.clip_contents=true
	wrap.mouse_filter=Control.MOUSE_FILTER_STOP
	g.menu_parent.add_child(wrap)
	canvas=Canvas.new()
	canvas.workshop=self
	canvas.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	wrap.add_child(canvas)
	wrap.gui_input.connect(board_input)
	g.caption("Click or drag to paint   /   Right click erases",Vector2(49,531),14,g.MUTED,false)
	cursor_btn=g.button("Keyboard / controller cursor",Vector2(49,558),384,toggle_cursor)
	var gear_area := Vector2(734,137)
	g.button("Gear mounts",gear_area,174,show_shelf.bind("gear"),shelf=="gear")
	g.button("Stamps",gear_area+Vector2(184,0),176,show_shelf.bind("stamps"),shelf=="stamps")
	var search := LineEdit.new()
	search.position=gear_area+Vector2(0,56);search.size=Vector2(360,35)
	search.placeholder_text="Find a stamp…" if shelf=="stamps" else "Find an item…";search.max_length=64
	g.menu_parent.add_child(search)
	gear_list=ItemList.new()
	gear_list.position=gear_area+Vector2(0,100);gear_list.size=Vector2(360,203)
	gear_list.add_theme_font_size_override("font_size",16)
	g.menu_parent.add_child(gear_list)
	available_gear=g.GOODS.keys().filter(func(k): return not g.Collection.category(k,g.GOODS).is_empty())
	available_gear.sort()
	search.text_changed.connect(populate_gear)
	if shelf=="stamps":
		gear_list.item_selected.connect(select_stamp)
		gear_list.item_activated.connect(select_stamp)
		g.button("Rotate 90°",gear_area+Vector2(0,310),171,rotate_stamp)
		scale_btn=g.button("Stamp size  /  %dx"%stamp_size,gear_area+Vector2(181,310),179,resize_stamp)
		var earned: Array=Stamps.SHELF.keys().filter(func(stamp): return stamp_unlocked(stamp))
		g.caption("%d / %d collected  ·  Select a stamp, then click the hull."%[earned.size(),Stamps.SHELF.size()],gear_area+Vector2(0,351),14,g.MUTED,false)
	else:
		gear_list.item_selected.connect(select_gear)
		gear_list.item_activated.connect(select_gear)
		g.button("Reset selected mount",gear_area+Vector2(0,310),360,reset_mount)
		g.caption("Previews don't buy or equip items.",gear_area+Vector2(0,351),14,g.MUTED,false)
	populate_gear("")
	g.button("Pilot %02d  /  Switch pilot"%(seat+1),Vector2(464,137),239,switch_design.bind(false))
	g.button("Hull  /  %s"%model,Vector2(464,180),239,switch_design.bind(true))
	mode_btn=g.button("Tool  /  Pencil",Vector2(464,223),239,next_tool)
	mirror_btn=g.button("Mirror  /  Off",Vector2(464,266),239,toggle_mirror)
	for i in COLORS.size():
		var color := Color(COLORS[i])
		var b: Button=g.button(" ",Vector2(464+(i%5)*48,312+int(float(i)/5)*38),44,choose_color.bind(color))
		b.size.y=33;b.tooltip_text="Paint "+COLORS[i]
		b.add_theme_stylebox_override("normal",g.box(color,color.darkened(.26)))
		b.add_theme_stylebox_override("hover",g.box(color,Color.WHITE))
		b.add_theme_stylebox_override("pressed",g.box(color.darkened(.15),Color.WHITE))
	var picker := ColorPickerButton.new()
	picker.text="Custom color"
	picker.edit_alpha=false;picker.color=brush
	picker.position=Vector2(464,391);picker.size=Vector2(239,35)
	g.menu_parent.add_child(picker)
	picker.color_changed.connect(choose_color)
	undo_btn=g.button("Undo",Vector2(464,438),118,undo)
	redo_btn=g.button("Redo",Vector2(585,438),118,redo)
	g.button("Clear paint",Vector2(464,481),239,clear_paint)
	save_btn=g.button("Save design",Vector2(464,558),197,save,true)
	g.button("Discard changes",Vector2(670,558),207,discard)
	g.button("Back to hangar",Vector2(886,558),208,exit)
	status=g.caption("",Vector2(49,609),15,g.ICE,false)
	var focus_extras: Array[Control]=[search,gear_list]
	g.setup_spatial_menu(focus_extras)
	update_view("Paint and stamps stay inside the hull.")

func show_shelf(key: String):
	if dragging: end_stroke()
	shelf=key
	tool="Stamp" if key=="stamps" else "Mount"
	pad_mode=false
	draw()
	update_view("Choose a stamp and a paint color." if key=="stamps" else "Choose which item to move.")

func stamp_unlocked(name: String) -> bool:
	return Stamps.unlocked(name,g.archive.profile.achievements)

func stamp_points() -> Array[Vector2i]:
	if tool!="Stamp" or not stamp_unlocked(selected_stamp) or cursor.x<0 or cursor.y<0 or cursor.x>=32 or cursor.y>=32:
		return []
	return Stamps.points(selected_stamp,cursor,stamp_rotation,stamp_size,mirror,model)

func select_stamp(index: int):
	var name: String=gear_list.get_item_metadata(index)
	var need := Stamps.requirement(name)
	selected_stamp=name
	tool="Stamp"
	if not stamp_unlocked(name):
		var row: Array=g.archive.achievement_row(need)
		update_view("Locked: "+need+(" · "+row[3] if not row.is_empty() else ""))
		return
	update_view(name+" ready. Place it on the hull.")

func rotate_stamp():
	stamp_rotation=(stamp_rotation+1)%4
	update_view("Stamp rotation: %d°."%(stamp_rotation*90))

func resize_stamp():
	stamp_size=2 if stamp_size==1 else 1
	scale_btn.text="Stamp size  /  %dx"%stamp_size
	update_view("Stamp size: %dx."%stamp_size)

func populate_gear(filter: String):
	gear_list.clear()
	if shelf=="stamps":
		for name in Stamps.SHELF:
			if not filter.is_empty() and not name.to_lower().contains(filter.to_lower()): continue
			var earned := stamp_unlocked(name)
			var need := Stamps.requirement(name)
			var n := gear_list.add_item(name if earned else name+"  ·  LOCKED",Stamps.icon(name,earned))
			gear_list.set_item_metadata(n,name)
			gear_list.set_item_custom_fg_color(n,g.WHITE if earned else g.MUTED)
			gear_list.set_item_tooltip(n,"Ready to place." if earned else "Unlock: "+need)
			if name==selected_stamp: gear_list.select(n)
		return
	for key in available_gear:
		if not filter.is_empty() and not key.to_lower().contains(filter.to_lower()): continue
		var n := gear_list.add_item(key)
		gear_list.set_item_metadata(n,key)
		if key==selected_gear: gear_list.select(n)

func select_gear(index: int):
	selected_gear=gear_list.get_item_metadata(index)
	tool="Mount"
	update_view("Place "+selected_gear+" on the canvas.")

func fittings() -> Array:
	var cargo := {}
	for key in draft.mounts: cargo[key]=1
	if not selected_gear.is_empty(): cargo[selected_gear]=1
	return g.Collection.fittings(cargo,g.GOODS,draft.mounts)

func update_view(message := ""):
	if canvas!=null: canvas.queue_redraw()
	if not is_instance_valid(status): return
	if not message.is_empty(): status.text=message
	mode_btn.text="Tool  /  "+tool
	mirror_btn.text="Mirror  /  "+("On" if mirror else "Off")
	undo_btn.disabled=undo_stack.is_empty()
	redo_btn.disabled=redo_stack.is_empty()
	save_btn.disabled=draft==saved
	cursor_btn.text="Cursor active  /  Esc or B releases" if pad_mode else "Keyboard / controller cursor"

func next_tool():
	var options := ["Pencil","Eraser","Fill","Stamp","Mount"]
	tool=options[(options.find(tool)+1)%options.size()]
	if tool=="Stamp" and shelf!="stamps": show_shelf("stamps")
	elif tool=="Mount" and shelf!="gear": show_shelf("gear")
	update_view("Choose an item first." if tool=="Mount" and selected_gear.is_empty() else tool+" selected.")

func choose_color(color: Color):
	brush=color
	brush.a=1.0
	if tool in ["Eraser","Mount"]: tool="Pencil"
	update_view("Paint color  #"+brush.to_html(false).to_upper())

func toggle_mirror():
	mirror=not mirror
	update_view("Paint mirror "+("on." if mirror else "off."))

func toggle_cursor():
	pad_mode=not pad_mode
	if pad_mode and cursor.x<0: cursor=Vector2i(16,16)
	update_view("Move with arrows or D-pad. Space / A applies the tool." if pad_mode else "Cursor released.")

func cursor_input(event: InputEvent) -> bool:
	if not pad_mode: return false
	var offset := Vector2i.ZERO
	var apply := false
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT: offset.x=-1
			KEY_RIGHT: offset.x=1
			KEY_UP: offset.y=-1
			KEY_DOWN: offset.y=1
			KEY_SPACE,KEY_ENTER: apply=true
			KEY_ESCAPE: toggle_cursor();return true
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT: offset.x=-1
			JOY_BUTTON_DPAD_RIGHT: offset.x=1
			JOY_BUTTON_DPAD_UP: offset.y=-1
			JOY_BUTTON_DPAD_DOWN: offset.y=1
			JOY_BUTTON_A: apply=true
			JOY_BUTTON_B: toggle_cursor();return true
	if offset!=Vector2i.ZERO:
		cursor=(cursor+offset).clamp(Vector2i.ZERO,Vector2i(31,31))
		update_view()
		return true
	if apply:
		var before:=draft.duplicate(true)
		use_at(cursor)
		record(before)
		return true
	return false

func reset_mount():
	if selected_gear.is_empty(): return
	var before := draft.duplicate(true)
	draft.mounts.erase(selected_gear)
	record(before)
	update_view("Selected item returned to its default position.")

func clear_paint():
	var before := draft.duplicate(true)
	draft.pixels.clear()
	record(before)

func discard():
	var before:=draft.duplicate(true)
	draft=saved.duplicate(true)
	record(before)
	update_view("Returned to the saved design.")

func save():
	if Livery.save_design(g.settings_path,seat,model,draft):
		saved=draft.duplicate(true)
		update_view("Design saved for Pilot %02d / %s."%[seat+1,model])
	else: update_view("Couldn't save. Your draft is still here.")

func record(before: Dictionary):
	if before!=draft:
		undo_stack.append(before)
		if undo_stack.size()>40: undo_stack.pop_front()
		redo_stack.clear()
	update_view()

func undo():
	if undo_stack.is_empty(): return
	redo_stack.append(draft.duplicate(true))
	draft=undo_stack.pop_back()
	update_view("Undid last change.")

func redo():
	if redo_stack.is_empty(): return
	undo_stack.append(draft.duplicate(true))
	draft=redo_stack.pop_back()
	update_view("Redid last change.")

func board_input(event: InputEvent):
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if event.pressed: start_stroke(event.position,event.button_index==MOUSE_BUTTON_RIGHT)
		else: end_stroke()
	elif event is InputEventMouseMotion:
		var cell := Vector2i((event.position/12.0).floor())
		if dragging and event.button_mask==0: end_stroke()
		if dragging and tool in ["Pencil","Eraser","Mount"]:
			stroke_to(cell,bool(event.button_mask&MOUSE_BUTTON_MASK_RIGHT))
		else:
			cursor=cell
			update_view()
	elif event is InputEventScreenTouch:
		if event.pressed: start_stroke(event.position,false)
		else: end_stroke()
	elif event is InputEventScreenDrag and dragging and tool in ["Pencil","Eraser","Mount"]:
		stroke_to(Vector2i((event.position/12.0).floor()),false)

func start_stroke(position: Vector2, erase: bool):
	if dragging: return
	action_before=draft.duplicate(true)
	dragging=true
	last_cell=Vector2i((position/12.0).floor())
	cursor=last_cell
	use_at(last_cell,erase)
	update_view()

func stroke_to(cell: Vector2i, erase: bool):
	var steps := mini(64,maxi(absi(cell.x-last_cell.x),absi(cell.y-last_cell.y)))
	if tool=="Mount" and not erase: use_at(cell)
	else:
		for i in range(1,steps+1):
			use_at(Vector2i(Vector2(last_cell).lerp(Vector2(cell),float(i)/steps).round()),erase)
	last_cell=cell;cursor=cell
	update_view()

func end_stroke():
	if not dragging: return
	dragging=false
	record(action_before)
	action_before={}

func use_at(cell: Vector2i, quick_erase := false):
	if tool=="Stamp" and not quick_erase:
		if stamp_unlocked(selected_stamp) and cell.x>=0 and cell.y>=0 and cell.x<32 and cell.y<32:
			for q in Stamps.points(selected_stamp,cell,stamp_rotation,stamp_size,mirror,model):
				draft.pixels[Livery.cell_index(q)]=brush
		return
	if tool=="Mount" and not quick_erase:
		if not selected_gear.is_empty() and cell.x>=0 and cell.y>=0 and cell.x<32 and cell.y<32:
			draft.mounts[selected_gear]=Livery.cell_point(cell).clamp(Vector2(-30,-27),Vector2(30,27))
		return
	if tool=="Fill" and not quick_erase:
		var reflected := Vector2i(cell.x,31-cell.y)
		flood(cell)
		if mirror: flood(reflected)
		return
	var cells := [cell,Vector2i(cell.x,31-cell.y)] if mirror else [cell]
	for q in cells:
		if not Livery.on_hull(q,model): continue
		var i := Livery.cell_index(q)
		if quick_erase or tool=="Eraser": draft.pixels.erase(i)
		else: draft.pixels[i]=brush

func flood(start: Vector2i):
	if not Livery.on_hull(start,model): return
	var target: Color=draft.pixels.get(Livery.cell_index(start),Color.TRANSPARENT)
	if target==brush: return
	var todo: Array[Vector2i]=[start]
	while not todo.is_empty():
		var p: Vector2i=todo.pop_back()
		if not Livery.on_hull(p,model): continue
		var i := Livery.cell_index(p)
		if draft.pixels.get(i,Color.TRANSPARENT)!=target: continue
		draft.pixels[i]=brush
		todo.append_array([p+Vector2i.LEFT,p+Vector2i.RIGHT,p+Vector2i.UP,p+Vector2i.DOWN])
