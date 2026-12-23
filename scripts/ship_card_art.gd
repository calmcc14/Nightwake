extends Control
## Self-contained original vector collectible artwork. The collection UI owns text
## and unlock semantics; this Control is purely decorative and never takes focus.
const FOUNDER_HULLS := ["Scout","Anvil","Needle","Moth"]
const VETERAN_HULLS := ["Interceptor","Firefly","Bastion"]
const HULLS := ["Scout","Anvil","Needle","Moth","Interceptor","Firefly","Bastion"]
const VETERAN_ACCENT := Color("#d3e6ff")
const HULL_ACCENTS := {
	"Scout": Color("#83f1e7"),
	"Anvil": Color("#ffca81"),
	"Needle": Color("#c6adff"),
	"Moth": Color("#b9ee86"),
	"Interceptor": Color("#ff91a7"),
	"Firefly": Color("#76caff"),
	"Bastion": Color("#e5b985"),
}
const INK := Color("#10182d")
const MATTE := Color("#1d3048")
const SILVER := Color("#a6b7cd")
const PAPER := Color("#f0f3ff")
const CLOSED := Color("#69788d")
const ART_SIZE := Vector2(120,100)
var hull_name := "Scout":
	set(value):
		hull_name=value
		queue_redraw()
var unlocked := false:
	set(value):
		unlocked=value
		queue_redraw()
var badge := false:
	set(value):
		badge=value
		queue_redraw()
var badge_tier := 1:
	set(value):
		badge_tier=clampi(value,1,2)
		queue_redraw()

func _init():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE
	clip_contents=true

func _notification(what: int):
	if what==NOTIFICATION_RESIZED:
		queue_redraw()

static func hull_geometry(model: String) -> Dictionary:
	# Match original in-game proportions: Scout's swept wings, Anvil's
	# broad plates, Needle's elongated nose and Moth's forward flared wings.
	var nose:=19.0
	var wing:=Vector2(-12,15)
	match model:
		"Anvil": wing=Vector2(-16,14)
		"Needle":
			nose=28.0
			wing=Vector2(-13,11)
		"Moth": wing=Vector2(1,22)
		"Interceptor":
			nose=22.0
			wing=Vector2(-20,15)
		"Firefly":
			nose=17.0
			wing=Vector2(5,25)
		"Bastion":
			nose=24.0
			wing=Vector2(-21,20)
	return {"nose":nose,"wing":wing,"plates":model=="Anvil"}

func badge_hulls() -> Array:
	return VETERAN_HULLS.duplicate() if badge_tier==2 else FOUNDER_HULLS.duplicate()

func art_color() -> Color:
	if not unlocked: return CLOSED
	if badge: return VETERAN_ACCENT if badge_tier==2 else HULL_ACCENTS.Anvil
	return HULL_ACCENTS.get(hull_name,HULL_ACCENTS.Scout)

func art_bounds() -> Rect2:
	var ratio:=maxf(0.0,minf(size.x/ART_SIZE.x,size.y/ART_SIZE.y))
	return Rect2((size-ART_SIZE*ratio)*.5,ART_SIZE*ratio)

func _draw():
	if size.x<=0 or size.y<=0: return
	var accent:=art_color()
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	var bounds:=art_bounds()
	if bounds.size.x<=0: return
	var ratio:=bounds.size.x/ART_SIZE.x
	draw_set_transform(bounds.position,0,Vector2.ONE*ratio)
	draw_rect(Rect2(2,2,116,96),MATTE.darkened(.22))
	draw_rect(Rect2(2,2,116,96),accent,false,1.5)
	draw_rect(Rect2(6,6,108,88),Color(accent,.34),false,1.0)
	# Original etched star field and scan lines. Fixed pattern, no animation.
	for point in [Vector2(20,19),Vector2(31,11),Vector2(53,23),Vector2(90,18),Vector2(103,33),Vector2(14,62),Vector2(37,76),Vector2(91,83)]:
		draw_circle(point,1.2,Color(accent,.5))
	for x in range(12,108,12):
		draw_line(Vector2(x,68),Vector2(x+6,62),Color(accent,.14),1)
	draw_line(Vector2(8,13),Vector2(25,13),accent,2)
	draw_line(Vector2(95,87),Vector2(112,87),accent,2)
	if badge:
		if badge_tier==2: draw_veteran_badge(accent)
		else: draw_badge(accent)
	else:
		draw_arc(Vector2(59,46),35,-PI*.8,PI*.8,24,Color(accent,.40),1.5,true)
		draw_hull(hull_name,Vector2(57,46),1.38,accent,unlocked)
		draw_perk_emblem(hull_name,Vector2(21,82),accent)
	draw_state_icon(Vector2(100,78),accent)
	draw_set_transform(Vector2.ZERO)

func draw_hull(model: String, center: Vector2, scale_factor: float, accent: Color, reveal: bool):
	var geometry:=hull_geometry(model)
	var nose:float=geometry.nose
	var wing:Vector2=geometry.wing
	var fill:=SILVER if reveal else INK.lightened(.11)
	var shadow:=MATTE if reveal else INK
	var highlight:=PAPER if reveal else CLOSED.darkened(.12)
	for side in [-1,1]:
		var tip:=Vector2(wing.x,side*wing.y)
		polygon(center,scale_factor,[Vector2(9,side*3),tip+Vector2(3,0),tip-Vector2(3,0),Vector2(-13,side*6)],shadow,accent)
		polygon(center,scale_factor,[Vector2(9,side*3),tip+Vector2(2,0),tip.lerp(Vector2(-13,side*6),.50)],fill,accent)
		if geometry.plates:
			polygon(center,scale_factor,[Vector2(-14,side*9-2),Vector2(10,side*9-2),Vector2(10,side*9+2),Vector2(-14,side*9+2)],shadow,accent)
		elif model=="Interceptor":
			draw_line(center+tip*scale_factor,center+Vector2(12,side*6)*scale_factor,accent,1.5,true)
	polygon(center,scale_factor,[Vector2(nose,0),Vector2(3,-6),Vector2(-11,-5),Vector2(-14,0),Vector2(-11,5),Vector2(3,6)],fill,accent)
	polygon(center,scale_factor,[Vector2(nose,0),Vector2(3,-6),Vector2(-11,-5),Vector2(-7,0)],highlight,accent)
	polygon(center,scale_factor,[Vector2(12,0),Vector2(2,-3.5),Vector2(-6,0),Vector2(2,3.5)],shadow,accent)
	if reveal: draw_line(center+Vector2(-19,0)*scale_factor,center+Vector2(-14,0)*scale_factor,accent,2,true)

func polygon(center:Vector2,scale_factor:float,vertices:Array,fill:Color,edge:Color):
	var points:=PackedVector2Array()
	for v in vertices: points.append(center+Vector2(v)*scale_factor)
	draw_colored_polygon(points,fill)
	points.append(points[0])
	draw_polyline(points,edge,1.0,true)

func draw_perk_emblem(model:String,center:Vector2,accent:Color):
	# Decorative class motif; the actual perk text is owned by the collection UI.
	draw_circle(center,10,INK)
	draw_arc(center,10,0,TAU,24,accent,1,true)
	match model:
		"Anvil":
			polygon(center,1.0,[Vector2(-5,-5),Vector2(5,-5),Vector2(5,1),Vector2(0,6),Vector2(-5,1)],MATTE,accent)
		"Needle":
			draw_line(center-Vector2(6,0),center+Vector2(5,0),accent,2,true)
			draw_line(center+Vector2(5,0),center+Vector2(1,-4),accent,2,true)
			draw_line(center+Vector2(5,0),center+Vector2(1,4),accent,2,true)
		"Moth":
			polygon(center,1.0,[Vector2(0,-4),Vector2(-6,-6),Vector2(-4,3),Vector2(0,0),Vector2(4,3),Vector2(6,-6)],MATTE,accent)
		"Interceptor":
			for y in [-3,3]:
				draw_line(center+Vector2(-5,y),center+Vector2(4,y),accent,1.5,true)
				draw_polyline(PackedVector2Array([center+Vector2(1,y-3),center+Vector2(5,y),center+Vector2(1,y+3)]),accent,1.5,true)
		"Firefly":
			draw_arc(center,5.0,-PI*.75,PI*.75,18,accent,2,true)
			draw_line(center+Vector2(-4,-4),center+Vector2(-1,-6),accent,1.5,true)
			draw_line(center+Vector2(-4,-4),center+Vector2(-6,-1),accent,1.5,true)
		"Bastion":
			polygon(center,1.0,[Vector2(-6,-4),Vector2(6,-4),Vector2(5,2),Vector2(0,6),Vector2(-5,2)],MATTE,accent)
			draw_line(center+Vector2(-3,0),center+Vector2(3,0),accent,2,true)
			draw_line(center+Vector2(0,-3),center+Vector2(0,3),accent,2,true)
		_:
			for x in [-3,2]:
				draw_polyline(PackedVector2Array([center+Vector2(x-2,-4),center+Vector2(x+2,0),center+Vector2(x-2,4)]),accent,1.5,true)

func draw_state_icon(center:Vector2,accent:Color):
	draw_circle(center,10,INK)
	draw_arc(center,10,0,TAU,24,accent,1.5,true)
	if unlocked:
		draw_polyline(PackedVector2Array([center+Vector2(-5,0),center+Vector2(-1,4),center+Vector2(5,-4)]),accent,2.5,true)
	else:
		draw_arc(center+Vector2(0,-2),3.5,PI,TAU,12,accent,1.8,true)
		draw_rect(Rect2(center+Vector2(-5,-2),Vector2(10,8)),accent,false,1.5)

func draw_badge(accent:Color):
	var center:=Vector2(60,48)
	var points:=PackedVector2Array()
	for i in 12:
		var radius:=36.0 if i%2==0 else 31.0
		points.append(center+Vector2.from_angle(-PI/2.0+i*TAU/12.0)*radius)
	draw_colored_polygon(points,INK)
	points.append(points[0])
	draw_polyline(points,accent,2,true)
	draw_arc(center,26,0,TAU,48,Color(accent,.6),1,true)
	for i in FOUNDER_HULLS.size():
		var pos:=center+Vector2(-13+26*(i%2),-12+24*floori(i/2.0))
		var tint:Color=HULL_ACCENTS[FOUNDER_HULLS[i]] if unlocked else CLOSED
		draw_hull(FOUNDER_HULLS[i],pos,.40,tint,unlocked)
	# The crest's central diamond is readable even when the badge is very small.
	polygon(center,1.0,[Vector2(0,-5),Vector2(5,0),Vector2(0,5),Vector2(-5,0)],accent,INK)

# A three-ship silver shield crest, deliberately distinct from the
# four-ship golden Founder medallion even in the locked neutral state.
func draw_veteran_badge(accent:Color):
	var center:=Vector2(60,46)
	polygon(center,1.0,[Vector2(-30,-28),Vector2(30,-28),Vector2(36,-16),Vector2(28,15),Vector2(0,36),Vector2(-28,15),Vector2(-36,-16)],INK,accent)
	polygon(center,1.0,[Vector2(-25,-23),Vector2(25,-23),Vector2(30,-13),Vector2(23,12),Vector2(0,29),Vector2(-23,12),Vector2(-30,-13)],MATTE,Color(accent,.55))
	var positions:=[Vector2(0,-11),Vector2(-14,9),Vector2(13,9)]
	for i in VETERAN_HULLS.size():
		var model:String=VETERAN_HULLS[i]
		var tint:Color=HULL_ACCENTS[model] if unlocked else CLOSED
		draw_hull(model,center+positions[i],.50,tint,unlocked)
	# A pair of engraved chevrons makes tier two recognizable in monochrome.
	for y in [20,24]:
		draw_polyline(PackedVector2Array([center+Vector2(-6,y-3),center+Vector2(0,y),center+Vector2(6,y-3)]),accent,1.7,true)