extends RefCounted
## Pixel masks stay bounded and independent of the flight simulation.
const SHAPES := ["Line","Rectangle"]
const FREEHAND := ["Pencil","Round brush","Chisel pen","Eraser"]

static func line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i]=[]
	var span:=maxi(absi(b.x-a.x),absi(b.y-a.y))
	if span==0:return [a]
	for i in range(span+1):
		result.append(Vector2i(Vector2(a).lerp(Vector2(b),float(i)/span).round()))
	return result

static func shape(tool: String, a:Vector2i, b:Vector2i) -> Array[Vector2i]:
	if tool=="Line": return line(a,b)
	var pixels: Array[Vector2i]=[]
	var r:=Rect2i(a,b-a).abs()
	for x in range(r.position.x,r.end.x+1):
		pixels.append(Vector2i(x,r.position.y))
		if r.position.y!=r.end.y:pixels.append(Vector2i(x,r.end.y))
	for y in range(r.position.y+1,r.end.y):
		pixels.append(Vector2i(r.position.x,y))
		if r.position.x!=r.end.x:pixels.append(Vector2i(r.end.x,y))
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
