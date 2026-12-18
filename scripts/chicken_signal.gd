extends RefCounted
## Split-screen-safe drawing. Gameplay supplies all timings, positions and hit radii.
const PORTRAIT := preload("res://assets/chicken_signal.svg")
const SHELL := Color("#fff0cf")
const YOLK := Color("#ffb65f")
const COMB := Color("#ff777b")
const MINE := Color("#a9f797")
const CORE := Color("#182536")
const COLD := Color("#86e3d4")

static func band(phase: int) -> Color:
	return COLD if phase==0 else YOLK if phase<5 else COMB if phase<9 else SHELL

static func body(g: Node2D, e: Dictionary, p: Vector2) -> void:
	var phase := int(e.get("phase",0))
	var radius := float(e.r)
	var clock := float(e.get("clock",0.0))
	var spin := 0.0 if g.reduced_motion else float(e.get("face",0.0))
	g.draw_world_transform(p,spin)
	# The painted hull (not its transparent image bounds) matches the body's hit circle.
	var reach := radius*1.37
	g.draw_texture_rect(PORTRAIT,Rect2(Vector2(-reach,-reach),Vector2.ONE*reach*2.0),false)
	g.draw_world_transform(p)
	var color := band(phase)
	if phase>=5:
		# Second act: segmented orbital armor. Final act adds radial teeth.
		for k in 6:
			var a: float=k*TAU/6.0+(-PI*.5 if g.reduced_motion else clock*.19)
			g.draw_arc(Vector2.ZERO,radius+7,a,a+.53,12,Color(color,.78),2.0,true)
			if phase>=9:
				var axis := Vector2.from_angle(a+.25)
				g.draw_line(axis*(radius+10),axis*(radius+15),color,2.0,true)
	if phase==13:
		var first := clampf(float(e.get("phase_left",0.0)),0.0,2.0)
		for k in 12:
			var axis:=Vector2.from_angle(k*TAU/12.0)
			var drift := radius+16.0 if g.reduced_motion else radius+18.0+first*8.0
			g.draw_line(axis*drift,axis*(drift+6.0),SHELL,2.3,true)
	if e.get("flash",0.0)>0 and not g.reduced_motion:
		g.draw_arc(Vector2.ZERO,radius+2,0,TAU,44,Color(SHELL,.75),2,true)
	g.draw_world_transform()

static func egg(g: Node2D,p: Vector2,r: float,tint: Color,cracked: bool) -> void:
	var points:=PackedVector2Array()
	for k in 16:
		var a := TAU*k/16.0
		points.append(p+Vector2(cos(a)*(.84+.12*sin(a)),sin(a))*r)
	g.draw_colored_polygon(points,tint)
	points.append(points[0])
	g.draw_polyline(points,CORE,1.6,true)
	if cracked:
		g.draw_polyline(PackedVector2Array([p+Vector2(-.62,-.1)*r,p+Vector2(-.17,.18)*r,p+Vector2(.07,-.22)*r,p+Vector2(.6,.04)*r]),CORE,1.4,true)
	else:
		g.draw_circle(p+Vector2(-.22,-.34)*r,maxf(1.0,r*.14),Color.WHITE)

static func hazards(g: Node2D, e: Dictionary, offset: Vector2) -> void:
	for h in e.get("hazards",[]):
		var p: Vector2=h.p+offset
		var kind: String=h.kind
		var t:=float(h.get("t",0.0))
		var warn:=maxf(.001,float(h.get("warn",0.0)))
		var active:=t>=float(h.get("warn",0.0))
		var r:=maxf(1.0,float(h.get("r",7.0)))
		match kind:
			"egg","fuse","mine":
				var mine:=kind=="mine"
				if h.get("armed",false):
					var blast:=maxf(1.0,float(h.get("blast",r)))
					var progress:=clampf(t/warn,0.0,1.0)
					var edge:=MINE if mine else YOLK
					g.draw_circle(p,blast,Color(edge,.36 if active else .10))
					g.draw_arc(p,blast,0,TAU,48,Color(edge,.74),1.8,true)
					if progress>.001: g.draw_arc(p,blast,-PI*.5,-PI*.5+progress*TAU,48,SHELL,3,true)
				if mine:
					for i in 4:
						var axis:=Vector2.from_angle((i+.5)*PI*.5)
						g.draw_line(p+axis*r*.65,p+axis*(r+3),MINE,2.3,true)
				egg(g,p,r,MINE if mine else YOLK if kind=="fuse" else SHELL,kind!="egg")
			"scratch","beam":
				var along:=Vector2.from_angle(float(h.get("dir",0.0)))
				var end:=p+along*float(h.get("length",220.0))
				var half:=maxf(1.0,float(h.get("width",7.0)))
				var flank:=along.orthogonal()*half
				var color:=SHELL if kind=="beam" else COMB
				g.draw_line(p,end,Color(color,.32 if active else .10),half*2,true)
				for side in [-1,1]:
					if active: g.draw_line(p+flank*side,end+flank*side,color,1.8,true)
					else: g.draw_dashed_line(p+flank*side,end+flank*side,color,1.6,10)
				if active:
					g.draw_line(p,end,color,2.6,true)
				else:
					# A chevron points down the lane even in grayscale or with audio muted.
					var tip:=p+along*minf(p.distance_to(end)*.5,29)
					g.draw_polyline(PackedVector2Array([tip-along*6+along.orthogonal()*4,tip,tip-along*6-along.orthogonal()*4]),color,1.8,true)
			"ring":
				var half:=maxf(1.0,float(h.get("width",6.0)))
				var gap:=clampf(float(h.get("gap",0.0)),0.0,PI-.001)
				var mid:=float(h.get("dir",0.0))
				var start:=mid+gap
				var end:=mid+TAU-gap
				g.draw_arc(p,r,start,end,64,Color(YOLK,.28 if active else .12),half*2,true)
				g.draw_arc(p,r+half,start,end,64,YOLK,2,true)
				if r>half+1: g.draw_arc(p,r-half,start,end,64,SHELL,1.5,true)
				# Leave the collision-safe wedge open; ticks mark its two edges.
				if gap>0:
					for angle in [start,end]:
						var axis:=Vector2.from_angle(angle)
						g.draw_line(p+axis*(r-half-3),p+axis*(r+half+3),COLD,2,true)

static func hud(g: Node2D,e: Dictionary) -> void:
	var phase := clampi(int(e.get("phase",0)),0,13)
	var color := band(phase)
	var ratio := clampf(float(e.hp)/maxf(1.0,float(e.maxhp)),0.0,1.0)
	var y := 548.0 if g.hud_layout==2 else 58.0
	var box := Rect2(366,y,420,42)
	g.draw_rect(box,Color(CORE,.95))
	g.draw_rect(Rect2(box.position,Vector2(3,42)),color)
	var title: String=g.localized("THE LAST CHICKEN")
	var phase_text: String=g.localized("FINAL CROW") if phase==13 else g.localized("PHASE %d / 12")%phase
	if phase==0:
		phase_text=g.localized("FIRST CONTACT" if e.get("accepted",false) else "HOST CAN INVESTIGATE" if g.online_pilot>0 else "PING TO INVESTIGATE")
	g.label_at(box.position+Vector2(12,16),title,12,SHELL)
	g.draw_string(ThemeDB.fallback_font,box.position+Vector2(140,16),phase_text,HORIZONTAL_ALIGNMENT_RIGHT,266,12,color)
	var bar := Rect2(box.position+Vector2(12,23),Vector2(394,10))
	g.draw_meter(bar,ratio,color)
	for j in range(1,12):
		var x:=bar.position.x+bar.size.x*j/12.0
		g.draw_line(Vector2(x,bar.position.y),Vector2(x,bar.end.y),CORE,2)
