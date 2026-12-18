extends RefCounted
## Legacy on-disk layout: one Godot store_var(Array) with the four latest clips.
## The .previous sibling is the last verified primary; .pending never counts as a save.
const LIMIT := 4

static func valid_clip(c) -> bool:
	if not c is Dictionary: return false
	if not (c.get("name") is String and c.get("map") is String and c.get("frames") is Array): return false
	if typeof(c.get("start")) not in [TYPE_INT,TYPE_FLOAT] or typeof(c.get("duration")) not in [TYPE_INT,TYPE_FLOAT]: return false
	if c.frames.is_empty() or not is_finite(float(c.start)) or not is_finite(float(c.duration)) or c.duration<0: return false
	var previous := -INF
	for f in c.frames:
		if not f is Dictionary or not f.get("center") is Vector2: return false
		if typeof(f.get("time")) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(f.time)) or f.time<previous: return false
		previous=f.time
		for k in ["ships","enemies","bullets","rails"]:
			if not f.get(k) is Array:return false
		for ship in f.ships:
			if not ship is Array or ship.size()<5 or not ship[0] is Vector2:return false
		for enemy in f.enemies:
			if not enemy is Array or enemy.size()<4 or not enemy[0] is Vector2:return false
		for list in [f.bullets,f.rails]:
			for b in list:
				if not b is Array or b.size()<3 or not b[0] is Vector2 or not b[1] is Vector2:return false
	return true

static func read_one(path: String):
	if not FileAccess.file_exists(path): return null
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()<8: return null
	# store_var prefixes the encoded Variant with a 32-bit payload length.
	# Reject incomplete writes before invoking the decoder.
	if f.get_32()!=f.get_length()-4:return null
	f.seek(0)
	var value=f.get_var(false)
	if f.get_error()!=OK or not value is Array: return null
	if value.size()>LIMIT:return null
	for c in value:
		if not valid_clip(c): return null
	return value

static func load_clips(path: String) -> Array:
	var value=read_one(path)
	if value==null:value=read_one(path+".previous")
	return value if value is Array else []

static func write_verified(path: String, clips: Array) -> bool:
	if clips.is_empty() or clips.size()>LIMIT:return false
	var pending:=path+".pending"
	var prior:=path+".previous"
	var f:=FileAccess.open(pending,FileAccess.WRITE)
	if f==null:return false
	f.store_var(clips);f.flush()
	var ok:=f.get_error()==OK
	f.close()
	if not ok:return false
	var verified=read_one(pending)
	if verified==null or verified!=clips:return false
	var rotated:=false
	if FileAccess.file_exists(path):
		if read_one(path)!=null:
			if FileAccess.file_exists(prior) and DirAccess.remove_absolute(prior)!=OK:return false
			if DirAccess.rename_absolute(path,prior)!=OK:return false
			rotated=true
		else:
			# Keep the last good backup and retain unreadable bytes separately.
			var damaged:=path+".damaged"
			while FileAccess.file_exists(damaged): damaged+=".old"
			if DirAccess.rename_absolute(path,damaged)!=OK:return false
	if DirAccess.rename_absolute(pending,path)==OK:return true
	if rotated and not FileAccess.file_exists(path):DirAccess.rename_absolute(prior,path)
	return false
