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

# Split references belong to the exact same course record, never to unrelated fastest fights.
static func valid_splits(splits, total: float) -> bool:
	if not splits is Array or splits.size()!=4 or total<0.0 or not is_finite(total): return false
	var sum:=0.0
	for t in splits:
		if not (t is int or t is float) or not is_finite(float(t)) or float(t)<0.0: return false
		sum+=float(t)
	return absf(sum-total)<0.001

static func summarize(g, won: bool, bests: Dictionary, best_splits: Dictionary={}) -> Dictionary:
	var splits: Array=g.circuit_splits.duplicate()
	var known: bool=won and splits.size()==4 and splits.all(func(t): return (t is int or t is float) and is_finite(float(t)) and float(t)>=0)
	var seconds := -1.0
	var key: String="%d/%d/%d/%d/%s"%[g.run_circuit,g.run_danger,g.squad,g.run_remix,g.run_map]
	var previous_value=bests.get(key,-1.0)
	var previous: float=float(previous_value) if previous_value is int or previous_value is float else -1.0
	if not is_finite(previous): previous=-1.0
	var reference: Array=[]
	var candidate=best_splits.get(key)
	if valid_splits(candidate,previous): reference=candidate.duplicate()
	if known:
		seconds=0.0
		for duration in splits: seconds+=float(duration)
	var record: bool=known and (previous<0.0 or seconds<previous)
	if record:
		bests[key]=seconds
		best_splits[key]=splits.duplicate()
	elif known and reference.is_empty() and absf(seconds-previous)<0.000001:
		# A measured exact tie can restore a missing legacy reference without changing its best.
		best_splits[key]=splits.duplicate()
	return {"circuit":g.run_circuit,"circuit_splits":splits,"circuit_total":seconds,"circuit_best":seconds if record else previous,"circuit_record":record,
		"circuit_previous_best":previous,"circuit_previous_splits":reference}

static func comparison(data: Dictionary, index: int) -> String:
	var splits=data.get("circuit_splits",[])
	var reference=data.get("circuit_previous_splits",[])
	var previous: float=data.get("circuit_previous_best",-1.0)
	var value: float=-1.0
	var target: float=-1.0
	if index>=0 and index<4:
		if not valid_splits(reference,previous) or not splits is Array or index>=splits.size(): return ""
		if not (splits[index] is int or splits[index] is float): return ""
		value=float(splits[index])
		target=float(reference[index])
	elif index==4:
		value=float(data.get("circuit_total",-1.0))
		target=previous
	if value<0 or target<0 or not is_finite(value) or not is_finite(target): return ""
	var ms:=roundi((value-target)*1000.0)
	if ms==0: return "TIED PREV PB"
	return "%s%s vs PB"%["+" if ms>0 else "-",format_seconds(absf(float(ms))/1000.0)]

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
