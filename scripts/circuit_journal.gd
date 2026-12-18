extends RefCounted
## Split times measure played simulation seconds. Pauses/upgrade screens never add time.
const Modes=preload("res://scripts/flight_modes.gd")

static func split(g):
	if g.circuit_step<0 or g.circuit_step>=4 or g.circuit_splits.size()>g.circuit_step: return
	# Pre-4.7 checkpoints lack timings: unknown is never a zero-second record.
	while g.circuit_splits.size()<g.circuit_step: g.circuit_splits.append(-1.0)
	var seconds: float=g.age-g.circuit_fight_start if g.circuit_fight_start>=0 and g.age>=g.circuit_fight_start else -1.0
	g.circuit_splits.append(seconds)
	if g.circuit_step==3: g.boss_clear_seconds=seconds
	g.circuit_fight_start=-1.0

static func clean_arena(g):
	for field in ["threats","rounds","missiles","rift_mines","return_blades","environment_warnings","weapon_traces","pilot_pings"]:
		g.get(field).clear()
	for q in g.pilots:
		q.erase("decoy")
		q.erase("sling")

static func summarize(g, won: bool, bests: Dictionary) -> Dictionary:
	var splits: Array=g.circuit_splits.duplicate()
	var known: bool=won and splits.size()==4 and splits.all(func(t): return (t is int or t is float) and is_finite(float(t)) and float(t)>=0)
	var seconds := -1.0
	var key: String="%d/%d/%d/%d/%s"%[g.run_circuit,g.run_danger,g.squad,g.run_remix,g.run_map]
	var previous: float=float(bests.get(key,-1.0))
	if known:
		seconds=0.0
		for duration in splits: seconds+=float(duration)
	var record: bool=known and (previous<0.0 or seconds<previous)
	if record: bests[key]=seconds
	return {"circuit":g.run_circuit,"circuit_splits":splits,"circuit_total":seconds,"circuit_best":float(bests.get(key,-1.0)),"circuit_record":record}

static func format_seconds(seconds: float) -> String:
	if seconds<0.0: return "--"
	var ms:=roundi(seconds*1000)
	return "%d:%02d.%03d"%[int(ms/60000),int(ms/1000)%60,ms%1000]

static func metrics(data: Dictionary, index: int) -> Array:
	var line: Array=Modes.circuit_lineup(index)
	var splits: Array=data.get("circuit_splits",[])
	var out: Array=[]
	for i in line.size():
		out.append([Modes.CIRCUIT_BOSS_NAMES[line[i]].to_upper(),format_seconds(float(splits[i]) if i<splits.size() else -1.0)])
	out.append(["TOTAL TIME",format_seconds(data.get("circuit_total",-1.0))])
	out.append(["NEW BEST" if data.get("circuit_record",false) else "CIRCUIT BEST",format_seconds(data.get("circuit_best",-1.0))])
	return out
