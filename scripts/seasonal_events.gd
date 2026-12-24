extends RefCounted
## Seasonal editions are a local presentation choice, never part of a shared
## flight seed, checkpoint, protocol or campaign scoring rule.
const TITLES := {"christmas":"Christmas at Nightwake","halloween":"Halloween at Nightwake","easter":"Easter at Nightwake","hanukkah":"Hanukkah at Nightwake","winter":"Christmas & Hanukkah"}
const PALETTES := {
	"christmas":[Color("#5de49b"),Color("#ff596d")],
	"halloween":[Color("#c18aff"),Color("#ffad50")],
	"easter":[Color("#f8a8d9"),Color("#f8ef83"),Color("#a9eca0")],
	"hanukkah":[Color("#7cb9ff"),Color("#ffdf8a"),Color("#f3f7ff")],
	"winter":[Color("#5de49b"),Color("#7cb9ff"),Color("#ff596d"),Color("#ffdf8a")],
}
const EGG_COLORS := [Color("#a9eca0"),Color("#f8a8d9"),Color("#f8ef83")]
const EGG_VALUES := [10,25,50]
const EGG_NAMES := ["Green","Pink","Gold"]

static func easter_day(year: int) -> Dictionary:
	# Gregorian computus, based on the Meeus/Jones/Butcher algorithm.
	var a := year%19
	var b := floori(year/100.0)
	var c := year%100
	var d := floori(b/4.0)
	var e := b%4
	var f := floori((b+8)/25.0)
	var g := floori((b-f+1)/3.0)
	var h := (19*a+b-d-g+15)%30
	var i := floori(c/4.0)
	var k := c%4
	var l := (32+2*e+2*i-h-k)%7
	var m := floori((a+11*h+22*l)/451.0)
	var n := h+l-7*m+114
	return {"year":year,"month":floori(n/31.0),"day":n%31+1}

# Hebrew calendar postponements: calculate Rosh Hashanah and the length
# of Cheshvan. The epoch is anchored to 2026-12-04, first evening
# of Hanukkah 5787 (Hebcal). The result follows local civil dates rather
# than attempting to determine location-specific sundown/nightfall.
static func hebrew_delay(year:int) -> int:
	var months:=floori((235*year-234)/19.0)
	var parts:=12084+13753*months
	var day:=months*29+floori(parts/25920.0)
	if (3*(day+1))%7<3: day+=1
	return day

static func hebrew_new_year(year:int) -> int:
	var day:=hebrew_delay(year)
	if hebrew_delay(year+1)-day==356: return day+2
	if day-hebrew_delay(year-1)==382: return day+1
	return day

static func kislev_evening(hebrew_year:int) -> int:
	var start:=hebrew_new_year(hebrew_year)
	var length:=hebrew_new_year(hebrew_year+1)-start
	var cheshvan:=30 if length%10==5 else 29
	return start+30+cheshvan+23

static func hanukkah_start(year:int) -> float:
	var anchor:=Time.get_unix_time_from_datetime_dict({"year":2026,"month":12,"day":4})
	return anchor+(kislev_evening(year+3761)-kislev_evening(5787))*86400.0

static func is_hanukkah(date:Dictionary) -> bool:
	var year:=int(date.get("year",0))
	if year<1583 or year>9999 or not int(date.get("month",0)) in [11,12,1]: return false
	var now:=Time.get_unix_time_from_datetime_dict(date)
	for civil_year in [year-1,year]:
		var delta:=now-hanukkah_start(civil_year)
		if delta>=0 and delta<9*86400: return true
	return false

static func active(date: Dictionary) -> String:
	var month := int(date.get("month",0))
	var day := int(date.get("day",0))
	# The original April Fools edition always takes precedence.
	if month==4 and day==1: return ""
	var christmas:=month==12 and day>=24 and day<=26
	var hanukkah:=is_hanukkah(date)
	if christmas: return "winter" if hanukkah else "christmas"
	if hanukkah: return "hanukkah"
	if month==10 and day>=30 and day<=31: return "halloween"
	var year := int(date.get("year",0))
	if year>=1583 and year<=9999 and month in [3,4] and day>=1 and day<=31:
		var delta := Time.get_unix_time_from_datetime_dict(date)-Time.get_unix_time_from_datetime_dict(easter_day(year))
		if delta>=-2*86400 and delta<=86400: return "easter"
	return ""

static func selected(date: Dictionary,args: PackedStringArray) -> String:
	var result := active(date)
	for argument in args:
		if argument=="--season=none": return ""
		if argument.begins_with("--season="):
			var requested := argument.trim_prefix("--season=")
			if TITLES.has(requested): return requested
	return result

static func title(season: String) -> String:
	return TITLES.get(season,"")

static func accent(season: String) -> Color:
	return PALETTES.get(season,[Color("#83f1e7")])[0]

static func egg_kind(index: int) -> int:
	return 2 if index%7==5 else 1 if index%3==2 else 0

static func egg(canvas: CanvasItem,point: Vector2,kind:int,scale_factor:=1.0) -> void:
	var tint:Color=EGG_COLORS[kind]
	var shape:=PackedVector2Array()
	for n in 33:
		var angle:=n*TAU/32
		var width:=1.0+.16*sin(angle)
		shape.append(point+Vector2(cos(angle)*12*width,sin(angle)*16)*scale_factor)
	canvas.draw_colored_polygon(shape,Color("#14152c"))
	var middle:=PackedVector2Array()
	for q in shape: middle.append(point+(q-point)*.83)
	canvas.draw_colored_polygon(middle,tint)
	canvas.draw_polyline(shape,Color("#fff5dd"),1.2*scale_factor,true)
	var stripe:=Color("#32405a")
	for row in range(kind+1):
		var p:=point+Vector2(0,(row-kind*.5)*5)*scale_factor
		canvas.draw_line(p-Vector2(6,0)*scale_factor,p+Vector2(6,0)*scale_factor,stripe,1.8*scale_factor,true)

static func tree(canvas:CanvasItem,p:Vector2) -> void:
	canvas.draw_rect(Rect2(p+Vector2(-5,-15),Vector2(10,18)),Color("#735248"))
	for n in 3:
		var y:float=-n*18
		var spread:float=34-n*8
		canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(-spread,y-6),p+Vector2(0,y-45),p+Vector2(spread,y-6)]),Color("#247852").lightened(n*.08))
	for n in 9:
		var q:=p+Vector2(sin(n*8.1)*(21-(n/3)*5),-17-n*4)
		canvas.draw_circle(q,2.4,PALETTES.christmas[n%2])
	canvas.draw_circle(p+Vector2(0,-82),4.0,Color("#ffe792"))

static func pumpkin(canvas:CanvasItem,p:Vector2) -> void:
	for x in [-10,10,0]: canvas.draw_circle(p+Vector2(x,0),13,Color("#bf6526") if x!=0 else Color("#f6a34e"))
	canvas.draw_line(p+Vector2(0,-12),p+Vector2(3,-21),Color("#84b36c"),5,true)
	for x in [-7,7]:
		canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(x-4,0),p+Vector2(x,-7),p+Vector2(x+4,0)]),Color("#321741"))
	canvas.draw_polyline(PackedVector2Array([p+Vector2(-9,5),p+Vector2(-3,9),p+Vector2(4,7),p+Vector2(10,4)]),Color("#321741"),3,true)

static func menorah(canvas:CanvasItem,p:Vector2) -> void:
	var blue:=Color("#94bfff")
	var gold:=Color("#ffdf8a")
	canvas.draw_line(p,p+Vector2(0,-81),gold,4,true)
	canvas.draw_line(p+Vector2(-24,0),p+Vector2(24,0),gold,5,true)
	for i in range(-4,5):
		var dx:=i*15.0
		var candle_y:float=-62 if i!=0 else -82
		if i!=0:
			canvas.draw_polyline(PackedVector2Array([p+Vector2(0,-17),p+Vector2(dx,-30),p+Vector2(dx,candle_y+22)]),gold,3,true)
		var candle:=p+Vector2(dx,candle_y)
		canvas.draw_rect(Rect2(candle+Vector2(-3,0),Vector2(6,22)),blue)
		canvas.draw_rect(Rect2(candle+Vector2(-3,0),Vector2(6,4)),Color("#f3f7ff"))
		canvas.draw_circle(candle+Vector2(0,-7),8,Color(gold,.18))
		canvas.draw_colored_polygon(PackedVector2Array([candle+Vector2(0,-16),candle+Vector2(-4,-5),candle+Vector2(0,-2),candle+Vector2(4,-5)]),gold)

static func dreidel(canvas:CanvasItem,p:Vector2,opacity:=1.0) -> void:
	var blue:=Color(Color("#7cb9ff"),opacity)
	var pale:=Color(Color("#f3f7ff"),opacity)
	canvas.draw_line(p+Vector2(0,-14),p+Vector2(0,-23),blue,4,true)
	canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(-12,-15),p+Vector2(12,-15),p+Vector2(12,7),p+Vector2(0,19),p+Vector2(-12,7)]),blue)
	canvas.draw_line(p+Vector2(-6,-6),p+Vector2(6,-6),pale,2,true)
	canvas.draw_line(p+Vector2(6,-6),p+Vector2(6,5),pale,2,true)
	canvas.draw_line(p+Vector2(-6,-1),p+Vector2(-6,5),pale,2,true)

static func draw_background(canvas:CanvasItem,season:String,size:Vector2,clock:float,menu:bool) -> void:
	if not PALETTES.has(season): return
	var colors:Array=PALETTES[season]
	# Draw behind ships/enemies/HUD; never recolor pickups, danger or pilot IDs.
	canvas.draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)]),PackedColorArray([Color(colors[0],.12),Color(colors[1],.105),Color(colors[1],.105),Color(colors[0],.12)]))
	canvas.draw_rect(Rect2(0,0,size.x,4),Color(colors[0],.7))
	canvas.draw_rect(Rect2(0,size.y-5,size.x,5),Color(colors[1],.7))
	if season in ["christmas","winter"]:
		for n in 55:
			var x:=fposmod(n*91.31+sin(clock*.7+n)*9,size.x)
			var y:=fposmod(n*57.27+clock*(12+n%5*3),size.y)
			canvas.draw_circle(Vector2(x,y),1.0+n%3*.65,Color(Color("#ecfaff"),.64))
			if n%11==0:
				canvas.draw_line(Vector2(x-3,y),Vector2(x+3,y),Color(Color("#ecfaff"),.58),1,true)
				canvas.draw_line(Vector2(x,y-3),Vector2(x,y+3),Color(Color("#ecfaff"),.58),1,true)
		if menu:
			for n in 16:
				var x:=size.x*(.52+n*.03)
				var y:=19.0+sin(n*.66)*8
				canvas.draw_line(Vector2(x-18,y),Vector2(x+18,y),Color("#248059"),2,true)
				canvas.draw_circle(Vector2(x,y+4),4,PALETTES.christmas[n%2])
			tree(canvas,Vector2(size.x*.91,400))
			tree(canvas,Vector2(size.x*.595,410))
	if season in ["hanukkah","winter"]:
		var colors_h:Array=PALETTES.hanukkah
		for n in 12:
			var p:=Vector2(size.x*(.56+n*.035) if menu else fposmod(n*97.0,size.x),65+sin(n*.8)*10)
			canvas.draw_circle(p,2.5,Color(colors_h[n%3],.75))
		if menu:
			menorah(canvas,Vector2(size.x*.77,289 if season=="winter" else 322))
			for x in [.62,.91,.96]: dreidel(canvas,Vector2(size.x*x,335 if season=="winter" else 337))
		else:
			for n in 4: dreidel(canvas,Vector2(size.x*(.12+n*.245),size.y-36),.24)
	elif season=="halloween":
		for n in (8 if menu else 5):
			var p:=Vector2(size.x*(.54+n*.055) if menu else fposmod(n*193.0+130,size.x),(35 if menu else 100)+sin(n*1.2)*17)
			var wing:=PackedVector2Array([p+Vector2(-19,-5),p+Vector2(-9,-12),p+Vector2(-5,0),p,p+Vector2(5,0),p+Vector2(9,-12),p+Vector2(19,-5),p+Vector2(10,9),p,p+Vector2(-10,9)])
			canvas.draw_colored_polygon(wing,Color(colors[0],.5))
		if menu:
			for n in 4: pumpkin(canvas,Vector2(size.x*(.66+n*.085),308+sin(n*1.8)*11))
	elif season=="easter":
		for n in int(size.x/12)+1:
			var base:=Vector2(n*12.0,size.y-5)
			var length:=6.0+float(n%5)*2.0
			canvas.draw_line(base,base+Vector2(-4,-length),Color(colors[2],.55),2,true)
			canvas.draw_line(base,base+Vector2(3,-length*.75),Color(colors[2],.4),1.4,true)
		if not menu:
			for n in 20:
				var p:=Vector2(fposmod(n*113.9,size.x),75+fposmod(n*97.54,maxf(1,size.y-100)))
				for k in 3: canvas.draw_line(p+Vector2(k*3,0),p+Vector2(k*3+(k-1)*4,-5-k*2),Color(colors[2],.20),1.4,true)
		if menu:
			for n in 5:
				var p:=Vector2(size.x*(.63+n*.08),305+sin(n*2.1)*6)
				egg(canvas,p,n%3,1.15)
				for k in 7:
					var q:=p+Vector2(-18+k*6,19)
					canvas.draw_line(q,q+Vector2(sin(k)*5,-9-float(k%3)*3),colors[2],2,true)
