extends RefCounted
## Local tablet couch controls. A screen-space stick keeps its original finger and seat
## when cameras split: no widget captures, warps or reassigns a moving finger.
const ACTIONS := [["cannon","Fire"],["brake","Brake"],["recall","Beacon"],["ping","Ping"]]
const INK := Color("#0b1320")
const WHITE := Color("#f1f6f5")
const ACCENTS := [Color("#81e6f4"),Color("#ffcb69"),Color("#c6adff"),Color("#b9ee86")]
const PL := {"Pause": "Pauza", "Dash": "Unik", "Fire": "Strza\u0142", "Brake": "Hamulec", "Beacon": "Znacznik", "Ping": "Sygna\u0142", "Tools": "Akcje", "Close": "Zamknij", "SOS": "SOS", "Equip cannon": "Brak armaty", "Need scrap": "Brak z\u0142omu"}

static func unit(g) -> float:
	# On small landscape windows grow the controls instead of scaling them
	# down along with the arena. Capped so open trays never cross a seat edge.
	var scale := g.get_window().get_final_transform().get_scale().abs().y as float
	return clampf(44.0/(maxf(scale,.01)*52.0),1.0,1.5)

static func rows(g) -> Array:
	# Single device online == one local seat, regardless of the server's crew size.
	if g.online.running or g.squad==1: return g.TOUCH_FLIGHT_BUTTONS
	var places: Array = []
	var u:=unit(g)
	# Keep the shared pause clear of action drawers in all 2/3/4-seat arrangements.
	places.append(["pause","Pause",Rect2(Vector2(590,g.combat_screen().position.y+6),Vector2(96,52)*u),-1])
	for i in mini(g.squad,4):
		var bounds: Rect2 = g.coop_pane_bounds(i,g.squad)
		# P3's three-seat camera spans the upper width. Anchor next to P3's
		# upper-left steering quadrant in BOTH camera states, never under P4.
		if g.squad==3 and i==2: bounds.size.x *= .5
		var origin := bounds.end - Vector2(198,64)*u
		var show_tray: bool = g.wingman_trays.get(i,false)
		var down: bool = i<g.pilots.size() and g.pilots[i].hp<=0
		if down:
			places.append(["ping","SOS",Rect2(origin+Vector2(90,0)*u,Vector2(98,52)*u),i])
			continue
		places.append(["tray","Close" if show_tray else "Tools",Rect2(origin,Vector2(82,52)*u),i])
		places.append(["dash","Dash",Rect2(origin+Vector2(90,0)*u,Vector2(98,52)*u),i])
		if show_tray:
			for k in ACTIONS.size():
				var step := Vector2(float(k%2)*96,-114+float(k/2)*56)
				var label: String = ACTIONS[k][1]
				if k==0 and i<g.pilots.size():
					if g.pilots[i].get("hardpoint","")!="Scrap Cannon": label="Equip cannon"
					elif g.pilots[i].get("wallet",0)<1: label="Need scrap"
				places.append([ACTIONS[k][0],label,Rect2(origin+step*u,Vector2(92,52)*u),i])
	return places

static func handle(g, event: InputEventScreenTouch) -> bool:
	if not event.pressed or event.canceled: return false
	for stick in g.touch_sticks.values():
		if stick.finger==event.index: return false
	var point: Vector2 = g.make_input_local(event).position
	for row in rows(g):
		if not (row[2] as Rect2).has_point(point): continue
		var seat: int = int(row[3]) if row.size()>3 else 0
		match row[0]:
			"pause": g.pause_run()
			"tray":
				g.wingman_trays[seat]=not g.wingman_trays.get(seat,false)
				g.ui.queue_redraw()
			"dash":
				if g.online.running: g.online_dash()
				else: g.dash(seat)
			_:
				if row[1] in ["Equip cannon","Need scrap"]: return true
				g.request_flight_action(seat,row[0])
				if not g.online.running and g.squad>1:
					g.wingman_trays.erase(seat)
					g.ui.queue_redraw()
		return true
	return false

# The UI CanvasItem redraws independently of the arena. Invalidate only on
# meaningful changes; a stationary touchscreen is still informed of a downed seat.
static func refresh(g) -> void:
	var key := 0
	if g.state=="flight":
		key=(roundi(unit(g)*100)<<16)+1+int(g.squad)*2+int(g.online.running)*16+int(g.hud_layout)*32+int(g.polish_nightmare)*128
		for i in mini(4,g.pilots.size()):
			if g.pilots[i].hp<=0:
				key+=1<<(8+i)
				g.wingman_trays.erase(i)
			if g.wingman_trays.get(i,false) and g.pilots[i].get("wallet",0)>0: key+=1<<(12+i)
	if key!=int(g.ui.get_meta("wingman_layout",-1)):
		g.ui.set_meta("wingman_layout",key)
		g.ui.queue_redraw()

static func draw_controls(g, canvas: CanvasItem) -> void:
	var font := ThemeDB.fallback_font
	for row in rows(g):
		var box: Rect2 = row[2]
		var seat: int = int(row[3]) if row.size()>3 else (g.online_pilot if g.online.running and g.online_pilot>=0 else 0)
		var action: String = row[0]
		var tint: Color = WHITE if action=="pause" else ACCENTS[clampi(seat,0,3)]
		if row[1] in ["Equip cannon","Need scrap"]: tint=tint.lerp(Color("#acb5bc"),.8)
		canvas.draw_rect(box,Color(INK,.92))
		canvas.draw_rect(box,tint,false,1.5)
		if row.size()>3 and seat>=0: canvas.draw_rect(Rect2(box.position,Vector2(3,box.size.y)),tint)
		var label: String = PL.get(row[1],row[1]) if g.polish_nightmare else row[1]
		if action=="dash" and row.size()>3: label="P%d %s"%[seat+1,label]
		if action=="ping" and row[1]=="SOS": label="P%d SOS"%(seat+1)
		var pt := 17 if row.size()>3 else 18
		while pt>12 and font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>box.size.x-10: pt-=1
		canvas.draw_string(font,box.position+Vector2(0,box.size.y*.5+5),label,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,pt,tint)
