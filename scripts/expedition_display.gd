extends RefCounted
## Static dock controls: these labels never take focus away from either player's shop input.
const SKY := Color("#83f1e7")
const AMBER := Color("#ffca81")
const LIGHT := Color("#f0f3ff")
const DIM := Color("#b4c4d6")

static func text(owner: Control, value: String, rect: Rect2, point_size: int, color: Color, right := false) -> Label:
	var l:=Label.new()
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.focus_mode=Control.FOCUS_NONE
	l.position=rect.position
	l.size=rect.size
	l.text=value
	l.add_theme_color_override("font_color",color)
	var font:=ThemeDB.fallback_font
	var font_size:=point_size
	while font_size>11 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>rect.size.x: font_size-=1
	l.add_theme_font_size_override("font_size",font_size)
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text=true
	if right: l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	owner.add_child(l)
	return l

static func add(g,cards: Array,selected: int,number: int,bounds: Rect2,dock_note: String) -> void:
	if cards.size()!=2: return
	var nav:=Control.new()
	nav.name="ExpeditionChart"
	nav.mouse_filter=Control.MOUSE_FILTER_IGNORE
	nav.position=bounds.position
	nav.size=bounds.size
	g.menu_parent.add_child(nav)
	var w:=bounds.size.x
	var heading: String=g.localized("EXPEDITION CHART  /  WAVE %02d")%number
	text(nav,heading,Rect2(0,0,242,20),15,LIGHT)
	text(nav,dock_note,Rect2(247,0,w-247,20),13,DIM,true)
	var cw: float=(w-10.0)*.5
	for i in 2:
		var a: Dictionary=cards[i]
		var active:=i==selected
		var hue:=SKY if i==0 else AMBER
		var box:=Panel.new()
		box.name="Branch%d"%i
		box.position=Vector2(i*(cw+10),24)
		box.size=Vector2(cw,bounds.size.y-24)
		box.mouse_filter=Control.MOUSE_FILTER_IGNORE
		box.set_meta("selected_route",active)
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("#16343b") if active and i==0 else Color("#352e26") if active else Color("#0d1929")
		style.border_color=hue if active else Color("#455369")
		style.set_border_width_all(1)
		style.border_width_left=4 if active else 1
		style.set_corner_radius_all(3)
		box.add_theme_stylebox_override("panel",style)
		nav.add_child(box)
		var margin:=12.0
		var iw:=cw-margin*2
		var route: String="%s  /  %s"%["A" if i==0 else "B",g.localized(str(a.get("label",""))).to_upper()]
		text(box,route,Rect2(margin,3,iw*.52,17),12,hue)
		text(box,g.localized("PLOTTED" if active else "ALTERNATE"),Rect2(margin+iw*.52,3,iw*.48,17),12,LIGHT if active else DIM,true)
		text(box,g.localized(str(a.get("map",""))),Rect2(margin,21,iw,25),18,LIGHT)
		text(box,g.localized(str(a.get("objective",""))),Rect2(margin,45,iw,18),14,LIGHT)
		var traffic: String=g.localized(str(a.get("risk","")))
		var warning: String=g.localized(str(a.get("hazard","")))
		text(box,traffic+"  /  "+warning if not warning.is_empty() else traffic,Rect2(margin,65,iw,19),13,AMBER)
		text(box,g.localized("PAYOUT: %s")%g.localized(str(a.get("payout",""))),Rect2(margin,85,iw,18),14,hue)
