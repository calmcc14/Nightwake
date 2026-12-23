extends RefCounted
## Wave objectives beyond the four core flight contracts.

const SCHEDULE := [
	"ore","crystals","relay","chain","tug","lock","clean","jettison","signal","bounty",
	"evac","antenna","double","last_call","tug","lock","evac","signal","bounty"
]
# Optional replacement contracts; the ordinary campaign order is unchanged.
const DISPATCH_WAVES := [2, 5, 8, 11, 15, 17, 19]
const DISPATCH := ["", "circuit", "survey", "capacitors"]
const SCAN_SECONDS := 1.25
const TITLES := {
	"circuit":"Slipstream Circuit", "survey":"Deep Survey", "capacitors":"Capacitor Burst",
	"tug":"Tug Escort","lock":"Pick the Lock","clean":"Clean Flight",
	"jettison":"Jettison Job","signal":"Signal Hunt","bounty":"Bounty Mark",
	"evac":"Evac Window","antenna":"Keep It Intact","last_call":"Last Call","split_relays":"Split Relays"
}
const DETAILS := {
	"circuit":"Fly through the numbered gates in order", "survey":"Hold in each scan field until it fills",
	"capacitors":"Start a dash inside each capacitor ring",
	"tug":"Escort the salvage tug","lock":"Hit relay nodes in order","clean":"Finish without hull damage",
	"jettison":"Deliver the volatile cargo","signal":"Follow the radio tone","bounty":"Finish the mark with %s",
	"evac":"Recover drifting escape pods","antenna":"Keep the antenna intact",
	"last_call":"Survive 10 extra seconds","split_relays":"Charge both relays together"
}
const GOALS := {
	"circuit":4, "survey":3, "capacitors":3,
	"tug":1,"lock":3,"clean":1,"jettison":1,"signal":1,"bounty":1,
	"evac":3,"antenna":1,"last_call":1,"split_relays":4.0
}

var game

func _init(flight):
	game=flight

func configure(kind: String, center: Vector2):
	var objective: Dictionary = game.contract
	objective.objects=[]
	match kind:
		"circuit", "survey", "capacitors":
			var n := 4 if kind=="circuit" else 3
			# Anchor the whole constellation inside the arena even with a pilot at its edge.
			var bounds: Rect2 = game.BATTLEFIELD.grow(-245)
			var anchor := center.clamp(bounds.position,bounds.end)
			var orientation: float = game.rng.randf_range(0.0,TAU)
			for i in n:
				var site := nearby(anchor,Vector2.from_angle(orientation+TAU*i/n)*167.0)
				var marker := object_at("slipgate" if kind=="circuit" else "capacitor" if kind=="capacitors" else "scanner",site,38 if kind=="circuit" else 58)
				marker.order=i+1
				marker.charge=0.0
				objective.objects.append(marker)
		"tug":
			var route := path(center,195.0)
			var tug := object_at("tug",route[0],18.0,8.0)
			tug.destination=route[1]
			objective.objects.append(tug)
		"lock":
			for index in 3:
				var bearing: float = .81+index*TAU/3.0
				var site := nearby(center,Vector2.from_angle(bearing)*190)
				var node := object_at("node",site,17.0,1.0)
				node.order=index+1
				objective.objects.append(node)
		"jettison":
			var route := path(center,171.0)
			objective.objects.append(object_at("cargo",route[0],15.0))
			objective.objects.append(object_at("drop",route[1],38.0))
			objective.carrier=-1
		"signal":
			var bearing: float = game.rng.randf_range(0,TAU)
			var site := nearby(center,Vector2.from_angle(bearing)*268)
			objective.objects.append(object_at("cache",site,17.0))
			objective.signal_at=game.age
		"bounty":
			var enemy: Dictionary = game.spawn_enemy("raider")
			enemy.p=nearby(center,Vector2(211,-147))
			enemy.hp=12.0*maxi(1,game.squad)
			enemy.maxhp=enemy.hp
			enemy.bounty=true
			var offered: Array = ["Rail"]
			for pilot in game.pilots:
				if pilot.hardpoint in ["Arc coil","Pulse emitter","Lance beam","Shard fan"] and pilot.hardpoint not in offered:
					offered.append(pilot.hardpoint)
			objective.weapon=offered[game.rng.randi_range(0,offered.size()-1)]
		"evac":
			var drift := 1.0 if center.y<game.ARENA_SIZE.y*.5 else -1.0
			var bounds: Rect2 = game.BATTLEFIELD.grow(-199.0)
			var formation := Vector2(clampf(center.x,bounds.position.x,bounds.end.x),center.y)
			for index in 3:
				var site := nearby(formation,Vector2(145.0*(index-1),drift*172))
				var pod := object_at("pod",site,15.0)
				pod.velocity=Vector2((index-1)*23.0,drift*54.0)
				objective.objects.append(pod)
		"antenna":
			objective.objects.append(object_at("antenna",nearby(center,Vector2(105,-65)),20.0,9.0))
		"split_relays":
			objective.objects.append(object_at("relay",nearby(center,Vector2(-148,86)),50.0))
			objective.objects.append(object_at("relay",nearby(center,Vector2(148,-86)),50.0))

func path(center: Vector2, span: float) -> Array[Vector2]:
	var tangent := Vector2.RIGHT if center.x<game.ARENA_SIZE.x*.5 else Vector2.LEFT
	var start := nearby(center,-tangent*span+Vector2(0,90))
	var finish := nearby(start,tangent*span*2.0-Vector2(0,35))
	return [start,finish]

func nearby(center: Vector2, offset: Vector2) -> Vector2:
	return game.safe_flight_site(center,offset,54.0)

func object_at(kind: String, p: Vector2, radius: float, hp := 0.0) -> Dictionary:
	return {"objective":kind,"p":p,"r":radius,"hp":hp,"used":false}

func tick(dt: float):
	var objective: Dictionary = game.contract
	if objective.is_empty() or objective.get("failed",false) or objective.progress>=objective.goal: return
	match objective.kind:
		"circuit":
			var gate: Dictionary = objective.objects[int(objective.progress)]
			if game.pilots.any(func(pilot): return pilot.hp>0 and inside(pilot,gate)):
				gate.used=true
				game.update_contract("circuit",1)
				game.cue("gem",-17,.84+.13*gate.order)
		"survey":
			for site in objective.objects:
				if site.used: continue
				# Stored locally per site: leaving retains partial scans, piling pilots onto
				# a single site doesn't speed it up, but wings can split up to survey.
				if game.pilots.any(func(pilot): return pilot.hp>0 and inside(pilot,site)):
					site.charge=minf(SCAN_SECONDS,site.charge+dt)
					if site.charge>=SCAN_SECONDS:
						site.used=true
						game.update_contract("survey",1)
						game.cue("gem",-17,1.02+.15*objective.progress)
		"tug":
			var tug: Dictionary = objective.objects[0]
			tug.p=tug.p.move_toward(tug.destination,31.0*dt)
			if tug.p==tug.destination:
				tug.used=true
				game.update_contract("tug",1)
		"jettison":
			var cargo: Dictionary = objective.objects[0]
			var drop: Dictionary = objective.objects[1]
			var driver: int = objective.carrier
			if driver<0:
				for index in game.pilots.size():
					var pilot: Dictionary = game.pilots[index]
					if pilot.hp>0 and pilot.p.distance_squared_to(cargo.p)<29.0*29.0:
						objective.carrier=index
						game.cue("gem",-14,.78)
						break
			else:
				var pilot: Dictionary = game.pilots[driver]
				cargo.p=pilot.p-Vector2.from_angle(pilot.a)*21
				if pilot.hp<=0:
					objective.carrier=-1
				elif pilot.p.distance_squared_to(drop.p)<drop.r*drop.r:
					cargo.used=true
					game.update_contract("jettison",1)
		"signal":
			var cache: Dictionary = objective.objects[0]
			var pilot=game.nearest(cache.p,game.pilots)
			if pilot==null: return
			var distance: float = pilot.p.distance_to(cache.p)
			if distance<29:
				cache.used=true
				game.update_contract("signal",1)
			elif game.age>=objective.signal_at:
				objective.signal_at=game.age+lerpf(.21,1.04,clampf(distance/300.0,0,1))
				game.cue("select",-21,lerpf(1.68,.71,clampf(distance/350.0,0,1)))
		"evac":
			var safe_zone: Rect2 = game.BATTLEFIELD
			for pod in objective.objects:
				if pod.used: continue
				pod.p+=pod.velocity*dt
				pod.p.x=clampf(pod.p.x,safe_zone.position.x+pod.r,safe_zone.end.x-pod.r)
				if pod.p.y<safe_zone.position.y or pod.p.y>safe_zone.end.y:
					pod.used=true
					objective.failed=true
				else:
					var pilot=game.nearest(pod.p,game.pilots)
					if pilot!=null and pod.p.distance_squared_to(pilot.p)<30.0*30.0:
						pod.used=true
						game.update_contract("evac",1)
		"split_relays":
			var left: Dictionary = objective.objects[0]
			var right: Dictionary = objective.objects[1]
			for lead in game.pilots:
				if lead.hp<=0 or not inside(lead,left): continue
				if game.pilots.any(func(wing): return wing.hp>0 and not is_same(wing,lead) and inside(wing,right)):
					game.update_contract("split_relays",dt)
					break


# Invoked only after the authoritative dash passes its cooldown/liveness gates.
func on_dash(pilot: Dictionary):
	var objective: Dictionary = game.contract
	if game.state!="flight" or objective.get("kind")!="capacitors" or objective.get("failed",false) or objective.progress>=objective.goal: return
	for site in objective.objects:
		if not site.used and inside(pilot,site):
			site.used=true
			game.update_contract("capacitors",1)
			game.cue("gem",-17,1.0+.15*objective.progress)
			break

func inside(pilot: Dictionary, site: Dictionary) -> bool:
	return pilot.p.distance_squared_to(site.p)<=site.r*site.r

func hit(target: Dictionary, power: float):
	var objective: Dictionary = game.contract
	if objective.get("failed",false) or target.used: return
	match target.objective:
		"node":
			if target.order==int(objective.progress)+1:
				target.used=true
				game.update_contract("lock",1)
				game.cue("gem",-18,.8+target.order*.18)
			else:
				for node in objective.objects: node.used=false
				objective.progress=0.0
				game.cue("warning",-20)
		"tug","antenna":
			target.hp=maxf(0.0,target.hp-power)
			if target.hp<=0:
				target.used=true
				objective.failed=true
				game.cue("warning",-15)

static func draw_dispatch_marker(view, site: Dictionary, offset: Vector2):
	var p: Vector2 = site.p+offset
	var r: float = site.r
	var scan: bool = site.objective=="scanner"
	var capacitor: bool = site.objective=="capacitor"
	var active: bool = scan or capacitor or site.order==int(view.contract.progress)+1
	var tint: Color = view.ICE if scan else view.GOLD
	if not active: tint=Color(tint,.43)
	view.draw_circle(p,r,Color(tint,.11 if active else .04))
	for i in 4:
		var a: float = i*PI/2.0+PI*.25
		view.draw_arc(p,r,a-.38,a+.38,12,tint,3 if active else 1.5,true)
	if capacitor:
		view.draw_polyline(PackedVector2Array([p+Vector2(5,-15),p+Vector2(-8,0),p+Vector2(6,0),p+Vector2(-5,15)]),tint,3,true)
		view.label_at(p+Vector2(-15,25),"DASH",11,tint)
	elif scan:
		view.draw_line(p-Vector2(8,0),p+Vector2(8,0),tint,2)
		view.draw_line(p-Vector2(0,8),p+Vector2(0,8),tint,2)
		if site.charge>0:
			view.draw_arc(p,r-6,-PI*.5,-PI*.5+TAU*site.charge/SCAN_SECONDS,42,tint,3,true)
		view.label_at(p+Vector2(-15,25),"SCAN",11,tint)
	else:
		view.draw_string(ThemeDB.fallback_font,p+Vector2(-16,7),str(site.order),HORIZONTAL_ALIGNMENT_CENTER,32,20,tint)
		if active and site.order<view.contract.goal:
			var direction: Vector2 = Vector2(site.p).direction_to(view.contract.objects[site.order].p)
			var tip := p+direction*(r+10.0)
			view.draw_line(tip-direction.rotated(.55)*11,tip,tint,2)
			view.draw_line(tip-direction.rotated(-.55)*11,tip,tint,2)
