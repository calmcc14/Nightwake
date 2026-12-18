extends RefCounted
## Elite patterns and the extra behaviors for enemies they bring into the arena.

# Name, radius, base hull, speed, and display color.
const ENEMIES := {
	"bulwark": ["Bulwark",27.0,24.0,88.0,Color("#e6b47e")],
	"thief": ["Crystal Thief",12.0,5.0,147.0,Color("#a6e884")],
	"shepherd": ["Shepherd",25.0,22.0,79.0,Color("#84ddd3")],
	"latch": ["Latch Drone",17.0,17.0,135.0,Color("#d9f192")],
	"mirror": ["Mirror Mite",21.0,20.0,85.0,Color("#9cbbf8")],
	"anchor": ["Anchor Pair",22.0,17.0,94.0,Color("#b3a1ff")],
	"assembler": ["Assembler",12.0,4.0,89.0,Color("#f4cda4")],
	"assembled": ["Assembled Drone",25.0,19.0,95.0,Color("#ffb978")],
	"ambush": ["Ambush Pod",23.0,19.0,0.0,Color("#ec9187")],
	"switchback": ["Switchback",20.0,22.0,118.0,Color("#90dbff")],
	"flagship": ["Flagship Escort",31.0,30.0,79.0,Color("#d6c8ff")],
	"escort": ["Escort",11.0,5.0,130.0,Color("#c4a8ff")],
	"lighthouse": ["The Lighthouse",32.0,34.0,35.0,Color("#ffdf8b")],
	"mirror_panel": ["Reflector",13.0,7.0,0.0,Color("#edca8c")],
	"salvager": ["The Salvager",30.0,33.0,65.0,Color("#b8d8c7")],
	"wreck_panel": ["Wreck Panel",19.0,9.0,0.0,Color("#b4a990")],
	"splitter": ["The Splitter",33.0,25.0,70.0,Color("#f6a6c6")],
	"split_half": ["Splitter Half",20.0,16.0,115.0,Color("#f8b0d0")],
	"furnace": ["The Furnace",33.0,26.0,91.0,Color("#ff9364")],
	"horizon": ["The Horizon",44.0,42.0,83.0,Color("#a9c6df")],
	"false_dock": ["The False Dock",27.0,31.0,68.0,Color("#ffca81")],
	"weak_point": ["Rotating Sentinel",30.0,24.0,77.0,Color("#acb1ff")],
	"black_box": ["Warden Black Box",37.0,160.0,97.0,Color("#e690ff")],
	"courier": ["Payday Courier",17.0,16.0,141.0,Color("#ffdf93")],
	"chicken": ["The Last Chicken",42.0,360.0,0.0,Color("#fff1cc")],
	"training_dummy": ["Practice Target",20.0,18.0,0.0,Color("#a1baa9")]
}
const ELITES := [
	"bulwark","shepherd","latch","mirror","anchor","ambush","switchback","flagship",
	"lighthouse","salvager","splitter","furnace","horizon","false_dock","weak_point"
]
const SUPPORT := ["escort","mirror_panel","wreck_panel","split_half"]

var game

func _init(flight):
	game=flight

func start(kind: String, position := Vector2.INF) -> Dictionary:
	var elite: Dictionary = game.spawn_enemy(kind)
	if position.is_finite(): elite.p=position.clamp(game.ARENA_MIN,game.ARENA_MAX)
	var token: int = game.rng.randi()
	elite.encounter=token
	elite.birth=game.age
	match kind:
		"anchor":
			var partner: Dictionary = game.spawn_enemy("anchor")
			partner.encounter=token
			partner.p=(elite.p+Vector2(150,89)).clamp(game.ARENA_MIN,game.ARENA_MAX)
			partner.birth=game.age
		"flagship","lighthouse","salvager":
			var child_kind: String = {"flagship":"escort","lighthouse":"mirror_panel","salvager":"wreck_panel"}[kind]
			for index in 3:
				add_support(child_kind,elite,index)
		"furnace":
			var center: Vector2 = game.crew_center()
			var vents := PackedVector2Array()
			for offset in [Vector2(-165,-103),Vector2(165,103),Vector2(0,225)]:
				var site: Vector2 = (center+offset).clamp(game.ARENA_MIN+Vector2.ONE*60,game.ARENA_MAX-Vector2.ONE*60)
				vents.append(site)
			elite.vents=vents
		"horizon":
			elite.travel=Vector2.RIGHT if elite.p.x<game.crew_center().x else Vector2.LEFT
		"false_dock":
			elite.open_after=game.age+3.3
			elite.timer=3.5
		"courier":
			elite.jump_at=game.age+4.3
			elite.jumps=0
	return elite

func add_support(kind: String, parent: Dictionary, index: int) -> Dictionary:
	var child: Dictionary = game.spawn_enemy(kind)
	child.encounter=parent.encounter
	child.orbit_index=index
	child.p=parent.p+Vector2.from_angle(index*TAU/3.0)*78
	return child

func find_partner(enemy: Dictionary, kind: String) -> Dictionary:
	for possible in game.swarm:
		if possible.hp>0 and possible.kind==kind and possible.get("encounter",-1)==enemy.get("encounter",-2) and not is_same(possible,enemy):
			return possible
	return {}

func target_guard(target: Dictionary, origin: Vector2) -> float:
	var kind: String = target.get("kind","")
	if kind=="furnace": return 1.0 if target.get("hot",0.0)>0 else .19
	if kind=="false_dock" and game.age<target.get("open_after",0.0): return .12
	if kind=="weak_point":
		if not origin.is_finite(): return .56
		var point := weak_point(target,game.age)
		var local: Vector2 = origin-Vector2(target.p)
		return 1.6 if local.normalized().dot(Vector2(target.p).direction_to(point))>.72 else .20
	if not origin.is_finite(): return 1.0
	if kind=="bulwark" and Vector2(target.p).direction_to(origin).dot(Vector2.from_angle(target.face))>.35:
		return .25
	for guard in game.swarm:
		if guard.kind!="bulwark" or guard.hp<=0 or is_same(guard,target): continue
		var offset: Vector2 = target.p-guard.p
		var front := Vector2.from_angle(guard.face)
		if offset.length_squared()<125.0*125.0 and offset.normalized().dot(front)<-.48 and Vector2(guard.p).direction_to(origin).dot(front)>.42:
			return .35
	return 1.0

static func weak_point(enemy: Dictionary, age: float) -> Vector2:
	return Vector2(enemy.p)+Vector2.from_angle(age*1.35+enemy.get("birth",0.0))*float(enemy.r)*.82

func move(e: Dictionary, target: Dictionary, ray: Vector2, distance: float, dt: float, reinforcements: Array) -> bool:
	var pace: float = game.age-e.get("birth",0.0)
	match e.kind:
		"thief":
			move_thief(e,ray,dt)
		"bulwark":
			e.p+=ray*e.speed*dt
		"shepherd":
			e.p+=(ray*clampf((distance-210)/85,-.9,1)+ray.orthogonal()*.72)*e.speed*dt
		"latch":
			var pilot: int = e.get("attached_to",-1)
			if pilot>=0 and game.pilots[pilot].hp>0:
				var owner: Dictionary = game.pilots[pilot]
				e.p=owner.p-Vector2.from_angle(owner.a)*15
			else:
				e.erase("attached_to")
				e.p+=ray*e.speed*dt
		"mirror","assembled","black_box","split_half":
			e.p+=(ray*clampf((distance-125)/72,-.45,1)+ray.orthogonal()*sin(pace*3)*.72)*e.speed*dt
		"anchor":
			var partner := find_partner(e,"anchor")
			e.p+=(ray*clampf((distance-140)/59,-.65,1)+ray.orthogonal()*cos(pace*1.4)*.7)*e.speed*dt
			if not partner.is_empty():
				var separation: Vector2 = partner.p-e.p
				e.p+=separation.normalized()*clampf((separation.length()-158)*dt,-65.0*dt,65.0*dt)
				for pilot in game.pilots:
					if game.projectile_contact(e.p,partner.p,pilot.p,8.0)>=0: game.damage(pilot,.65,"Anchor tether","≋")
		"assembler":
			move_assembler(e,ray,dt,reinforcements)
		"ambush","training_dummy":
			pass
		"switchback":
			var side := 1.0 if posmod(floori(pace/1.45),2)==0 else -1.0
			e.p+=(ray*.78+ray.orthogonal()*side*.90)*e.speed*dt
			e.turn_soon=fposmod(pace,1.45)>.93
		"flagship","salvager","lighthouse","splitter","weak_point":
			e.p+=(ray*clampf((distance-160)/110,-.4,1)+ray.orthogonal()*.46)*e.speed*dt
			if e.kind=="lighthouse": sweep_light(e,dt)
		"escort","mirror_panel","wreck_panel":
			var leader: String = {"escort":"flagship","mirror_panel":"lighthouse","wreck_panel":"salvager"}[e.kind]
			var parent := find_partner(e,leader)
			if parent.is_empty():
				if e.kind=="escort": e.p+=ray*e.speed*dt
				else:
					e.hp=0.0
					e.escaped=true
			else:
				var radius := 82.0 if e.kind=="escort" else 63.0
				e.p=parent.p+Vector2.from_angle(game.age*(1.3 if e.kind=="escort" else .72)+e.orbit_index*TAU/3.0)*radius
		"furnace":
			e.p+=ray*e.speed*dt
			e.hot=maxf(0.0,e.get("hot",0.0)-dt)
			for vent in e.get("vents",PackedVector2Array()):
				if e.p.distance_squared_to(vent)<71.0*71.0: e.hot=2.6
				if fposmod(pace,4.0)>=2.9:
					for pilot in game.pilots:
						if pilot.p.distance_squared_to(vent)<53.0*53.0: game.damage(pilot,.8,"Furnace vent","≈")
		"horizon":
			e.p+=e.get("travel",Vector2.RIGHT)*e.speed*dt
			if e.p.x<game.ARENA_MIN.x+60 or e.p.x>game.ARENA_MAX.x-60: e.travel=-e.get("travel",Vector2.RIGHT)
			e.p.y=move_toward(e.p.y,target.p.y-115.0,42.0*dt)
		"false_dock":
			if game.age>=e.get("open_after",0.0): e.p+=(ray*.76+ray.orthogonal()*.44)*e.speed*dt
		"courier":
			e.p-=ray*e.speed*dt
			if game.age>=e.get("jump_at",INF): jump_courier(e,ray)
		_:
			return false
	return true

func move_thief(e: Dictionary, ray: Vector2, dt: float):
	if e.get("stolen",0)>0:
		e.p-=ray*e.speed*dt
		if game.age>=e.escape_at or not Rect2(game.ARENA_MIN,game.ARENA_MAX-game.ARENA_MIN).has_point(e.p):
			e.hp=0.0
			e.escaped=true
		return
	var closest := {}
	var best := INF
	for pickup in game.salvage:
		if pickup.used or pickup.get("scrap",false) or pickup.get("repair",false) or pickup.get("key",false): continue
		var distance: float=e.p.distance_squared_to(pickup.p)
		if distance<best:
			best=distance
			closest=pickup
	if closest.is_empty():
		e.p+=ray.orthogonal()*e.speed*dt
	else:
		e.p=e.p.move_toward(closest.p,e.speed*dt)
		if best<20.0*20.0:
			closest.used=true
			e.stolen=1
			e.escape_at=game.age+9.0

func move_assembler(e: Dictionary, ray: Vector2, dt: float, reinforcements: Array):
	var neighbors: Array = []
	for other in game.swarm:
		if other.kind=="assembler" and other.hp>0 and not is_same(e,other) and e.p.distance_squared_to(other.p)<190.0*190.0:
			neighbors.append(other)
	if neighbors.size()<2:
		e.p+=ray*e.speed*dt
		return
	var center: Vector2 = (e.p+neighbors[0].p+neighbors[1].p)/3.0
	e.p=e.p.move_toward(center,e.speed*dt)
	if e.p.distance_squared_to(neighbors[0].p)<45.0*45.0 and e.p.distance_squared_to(neighbors[1].p)<45.0*45.0:
		for drone in [e,neighbors[0],neighbors[1]]:
			drone.hp=0.0
			drone.escaped=true
		reinforcements.append({"kind":"assembled","p":center})

func jump_courier(e: Dictionary, ray: Vector2):
	e.jumps+=1
	e.jump_at=game.age+4.3
	game.weapon_traces.append({"p":e.p,"radius":44.0,"life":.30,"color":game.GOLD})
	if e.jumps>=3:
		e.hp=0.0
		e.escaped=true
	else:
		e.p=(e.p-ray.rotated(.72 if e.jumps==1 else -.72)*185.0).clamp(game.ARENA_MIN+Vector2.ONE*30,game.ARENA_MAX-Vector2.ONE*30)

func sweep_light(e: Dictionary, dt: float):
	if e.get("sweep",0.0)<=0: return
	e.sweep-=dt
	e.sweep_angle+=dt*1.8
	var mirrors := 0
	for child in game.swarm:
		if child.kind=="mirror_panel" and child.hp>0 and child.get("encounter",-1)==e.encounter: mirrors+=1
	var active := mirrors>0 and fposmod(e.sweep_angle,TAU)<TAU*mirrors/3.0
	e.sweep_active=active
	if active:
		var finish: Vector2 = e.p+Vector2.from_angle(e.sweep_angle)*570.0
		for pilot in game.pilots:
			if game.projectile_contact(e.p,finish,pilot.p,13.0)>=0: game.damage(pilot,1.0,"Lighthouse beam","━")

func volley(e: Dictionary) -> bool:
	match e.kind:
		"bulwark","latch","switchback":
			fan(e,1,.19,208,true)
		"shepherd":
			var target=game.nearest(e.p,game.pilots)
			if target!=null:
				var point: Vector2 = target.p+Vector2.from_angle(target.a)*110
				for drone in game.swarm:
					if drone.kind in ["drone","assembler","raider"] and drone.p.distance_squared_to(e.p)<360.0*360.0:
						drone.magnet={"p":point,"left":1.55,"force":180.0}
			fan(e,1,.38,164,false)
		"mirror":
			var count := clampi(e.get("echo_spread",1),1,12)
			for shot in count:
				game.bolt(e,e.aim+(shot-(count-1)*.5)*.11,210+e.get("echo_pierce",0)*15,true)
		"anchor","escort":
			game.bolt(e,e.aim,177,false)
		"ambush":
			for i in 4:
				var spawned: Dictionary = game.spawn_enemy("drone")
				spawned.p=e.p+Vector2.from_angle(i*TAU/4.0+e.pattern*.52)*32
			fan(e,2,.22,155,false)
			e.timer=4.7
		"assembled":
			fan(e,2,.21,225,true)
		"flagship","salvager":
			fan(e,3,.17,182,e.kind=="flagship")
		"lighthouse":
			e.sweep=2.2
			e.sweep_angle=e.aim-1.2
			e.timer=3.5
		"splitter":
			fan(e,2,.28,198,true)
		"split_half":
			if e.get("fury","")=="ring":
				for spoke in 12: game.bolt(e,spoke*TAU/12.0,162,true)
			else:
				fan(e,3 if e.get("fury","")=="fan" else 1,.24,236,true)
		"furnace":
			if e.get("hot",0.0)>0:
				for spoke in 14: game.bolt(e,spoke*TAU/14.0+e.aim,148,true)
			else: fan(e,2,.28,212,true)
		"horizon":
			for side in [-1,1]:
				for shot in 5: game.bolt(e,side*PI*.5+(shot-2)*.28,228,true)
		"false_dock":
			for spoke in 12: game.bolt(e,spoke*TAU/12.0+e.aim,172,spoke%2==0)
		"weak_point":
			var angle: float = game.age*1.35+e.get("birth",0.0)
			for i in 4: game.bolt(e,angle+i*TAU/4.0,197,i%2==0)
		"black_box":
			fan(e,4,.17,249,true)
			for i in 10: game.bolt(e,e.aim+i*TAU/10.0,147,false)
		"thief","courier","assembler","mirror_panel","wreck_panel","training_dummy":
			pass
		_:
			return false
	e.timer=maxf(e.timer,1.55)
	return true

func fan(e: Dictionary, sides: int, spacing: float, speed: float, gold: bool):
	for index in range(-sides,sides+1):
		game.bolt(e,e.aim+index*spacing,speed,gold)
