extends RefCounted
## Pixel masks stay bounded and independent of the flight simulation.
const SHAPES := ["Line","Rectangle","Ellipse"]
const FREEHAND := ["Pencil","Round brush","Chisel pen","Eraser"]

static func line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i]=[]
	var span:=maxi(absi(b.x-a.x),absi(b.y-a.y))
	if span==0:return [a]
	for i in range(span+1):
		result.append(Vector2i(Vector2(a).lerp(Vector2(b),float(i)/span).round()))
	return result

static func shape(tool: String, a:Vector2i, b:Vector2i, filled := false) -> Array[Vector2i]:
	if tool=="Line": return line(a,b)
	if filled and tool in ["Rectangle","Ellipse"]:
		return fill_outline(shape(tool,a,b))
	if tool=="Ellipse": return ellipse(a,b)
	var pixels: Array[Vector2i]=[]
	var r:=Rect2i(a,b-a).abs()
	for x in range(r.position.x,r.end.x+1):
		pixels.append(Vector2i(x,r.position.y))
		if r.position.y!=r.end.y:pixels.append(Vector2i(x,r.end.y))
	for y in range(r.position.y+1,r.end.y):
		pixels.append(Vector2i(r.position.x,y))
		if r.position.x!=r.end.x:pixels.append(Vector2i(r.end.x,y))
	return pixels

# Filling the raster outline keeps the exact same silhouette on small shapes.
static func fill_outline(outline: Array[Vector2i]) -> Array[Vector2i]:
	var rows: Dictionary={}
	for point in outline:
		var extent: Vector2i=rows.get(point.y,Vector2i(point.x,point.x))
		rows[point.y]=Vector2i(mini(extent.x,point.x),maxi(extent.y,point.x))
	var pixels: Array[Vector2i]=[]
	for y in rows:
		var extent: Vector2i=rows[y]
		for x in range(extent.x,extent.y+1): pixels.append(Vector2i(x,y))
	return pixels

# Sample both axes to retain shallow and steep sides without duplicate pixels.
static func ellipse(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var r:=Rect2i(a,b-a).abs()
	if r.size.x==0 or r.size.y==0: return line(r.position,r.end)
	var points: Dictionary={}
	for y in range(r.size.y+1):
		var t:=2.0*y/r.size.y-1.0
		var inset:=roundi(r.size.x*.5*(1.0-sqrt(maxf(0.0,1.0-t*t))))
		points[r.position+Vector2i(inset,y)]=true
		points[r.position+Vector2i(r.size.x-inset,y)]=true
	for x in range(r.size.x+1):
		var t:=2.0*x/r.size.x-1.0
		var inset:=roundi(r.size.y*.5*(1.0-sqrt(maxf(0.0,1.0-t*t))))
		points[r.position+Vector2i(x,inset)]=true
		points[r.position+Vector2i(x,r.size.y-inset)]=true
	var pixels: Array[Vector2i]=[]
	pixels.assign(points.keys())
	return pixels

static func nib(tool: String, radius: int) -> Array[Vector2i]:
	var out: Array[Vector2i]=[]
	var r:=clampi(radius,0,2)
	for x in range(-r,r+1):
		for y in range(-r,r+1):
			if tool=="Chisel pen":
				if absi(x+y)<= int(r/2):out.append(Vector2i(x,y))
			elif x*x+y*y<=r*r+r/2:
				out.append(Vector2i(x,y))
	return out
