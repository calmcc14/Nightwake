extends SceneTree
## Cold device profiles; no input from or writes to a real game account.
const Deck=preload("res://FlightDeck.tscn")
const Save=preload("res://scripts/flight_save.gd")
var checks:=0
var failures:=0
func _initialize(): go.call_deferred()
func ck(ok:bool,msg:String):
	checks+=1
	if not ok:failures+=1;push_error(msg)
func open_game(cfg:String):
	var d=Deck.instantiate();var g=d.get_node("GameViewport/FlightGame")
	g.settings_path=cfg;g.online.profile_path=cfg+".network"
	root.add_child(d);g.set_physics_process(false);g.sound=false;g.music=false
	return g
func close_game(g):g.get_parent().get_parent().free()
func set_kit(g,seat:int,kit:Array):
	g.set_local_hull(seat,kit[0]);g.tracks[seat]=kit[1];g.hardpoints[seat]=kit[2]
func kit(g,seat:int)->Array:return [g.local_hull(seat),g.tracks[seat],g.hardpoints[seat]]
func seats(g)->Array:
	var out=[]
	for i in 4:out.append(kit(g,i))
	return out
func snap(path:String)->PackedByteArray:return FileAccess.get_file_as_bytes(path)
func go():
	var cfg="user://locker-qa-%d.cfg"%OS.get_process_id()
	var old=ConfigFile.new()
	old.set_value("flight","rig","Moth");old.set_value("flight","wing_rig","Anvil")
	old.set_value("flight","pilot_3_rig","Needle");old.set_value("flight","pilot_4_rig","Scout")
	old.set_value("flight","reduce_motion",true);old.save(cfg)
	var g=open_game(cfg)
	var old_hulls=["Moth","Anvil","Needle","Scout"]
	var defaults=[["Railgunner","Arc coil"],["Guardian","Seeker rack"],["Railgunner","Pulse emitter"],["Guardian","Lance beam"]]
	for s in 4:
		ck(kit(g,s)==[old_hulls[s],defaults[s][0],defaults[s][1]] and g.locker.entries(s)==[{},{},{}],"An old game migrates each legacy hull and its seat's own path/secondary defaults")
	ck(g.reduced_motion,"Unrelated legacy device settings survive migration")
	var kits=[["Anvil","Guardian","Seeker rack"],["Moth","Skirmisher","Shard fan"],["Needle","Railgunner","Rift mine"],["Scout","Guardian","Cold Snap"]]
	for s in 4:
		set_kit(g,s,kits[s])
		ck(g.locker.remember(s) and g.locker.store(s,0,"Seat %d"%(s+1)),"Store and ordinary equipped selections support every couch seat")
	var before=snap(cfg)
	for s in 4:
		var own:Array=g.locker.entries(s)
		ck(own[0].label=="Seat %d"%(s+1) and own[0].hull==kits[s][0],"A favorite is scoped to exactly one seat")
		own[0]["label"]="Mutated caller copy"
		ck(g.locker.entries(s)[0].label!="Mutated caller copy","Returned nested favorites cannot mutate the stored preset")
	ck(not g.locker.store(0,0,"Overwrite denied") and not g.locker.store(4,2,"out of range") and not g.locker.store(-1,0,"bad") and not g.locker.apply(3,12) and snap(cfg)==before,"Rejected overwrite and invalid slots/indices cannot alter a device profile")
	var lockdir=ProjectSettings.globalize_path(cfg+".locker-pending")
	DirAccess.make_dir_absolute(lockdir)
	var oldfav:Array=g.locker.entries(3)
	set_kit(g,3,["Moth","Railgunner","Arc coil"])
	var current_now=seats(g)
	ck(not g.locker.store(3,0,"Unavailable write",true) and g.locker.entries(3)==oldfav and snap(cfg)==before,"Failed favorite writes preserve the complete original config and in-memory shelf")
	ck(not g.locker.apply(3,0) and seats(g)==current_now and snap(cfg)==before,"Failed outfit application cannot leave a half-switched pilot or settings mutation")
	DirAccess.remove_absolute(lockdir)
	close_game(g);g=open_game(cfg)
	ck(seats(g)==kits and g.locker.entries(3)[0].secondary=="Cold Snap","All four independent equipped selections and favorites survive a fresh game")
	var final_kits:Array=kits.duplicate(true)
	var third=["Moth","Guardian","Arc coil"]
	set_kit(g,2,third);ck(g.locker.store(2,0,"Replacement",true),"Explicit overwrite updates only the requested favorite")
	set_kit(g,2,kits[2]);g.locker.remember(2)
	ck(g.locker.apply(2,0),"The validated replacement can be equipped")
	final_kits[2]=third
	ck(seats(g)==final_kits and g.locker.entries(0)[0].label=="Seat 1","Applying P3 changes no other pilot or entry")
	var pre=seats(g);before=snap(cfg)
	for mode in ["Seeded Flight","Bounty Board","Daily Flight","Draft Flight"]:
		g.selected_mode=mode
		ck(not g.locker.apply(0,0) and seats(g)==pre and snap(cfg)==before,"Fixed-rule "+mode+" cannot change outfit or persist a partial mutation")
	g.selected_mode="Standard"
	close_game(g)
	var patches=[
		{"bad":{"label":"Stale","hull":"Unknown retired hull","path":"Guardian","secondary":"Arc coil"}},
		{"bad":{"label":"Tampered","hull":"Firefly","path":"Guardian","secondary":"Arc coil"}},
		{"bad":{"label":"Invalid path","hull":"Scout","path":"bogus","secondary":"Seeker rack"}},
		{"bad":{"label":"Invalid secondary","hull":"Anvil","path":"Railgunner","secondary":{}}},
		{"bad":["wrong","format"]}]
	for test in patches:
		var disk=ConfigFile.new();disk.load(cfg)
		disk.set_value("locker","seat_1_favorites",[test.bad,{},{}]);disk.save(cfg)
		g=open_game(cfg);pre=seats(g);before=snap(cfg)
		ck(g.locker.entries(1)[0].is_empty() and not g.locker.apply(1,0) and seats(g)==pre and snap(cfg)==before,"Corrupt, locked or retired persisted favorite is never half-applied")
		ck(g.locker.entries(2)[0].label=="Replacement","A broken P2 saved entry does not damage P3's intact favorite")
		close_game(g)
	var malformed=ConfigFile.new();malformed.load(cfg)
	malformed.set_value("locker","seat_0_current",["unknown schema"])
	malformed.set_value("locker","seat_2_favorites","not a collection")
	malformed.save(cfg);g=open_game(cfg)
	ck(kit(g,0)[0]==malformed.get_value("flight","rig","Scout") and kit(g,0).slice(1)==defaults[0],"Malformed current selection falls back to legacy hull and defaults without breaking startup")
	ck(g.locker.entries(2)==[{},{},{}] and g.locker.entries(3)[0].label=="Seat 4","Malformed favorites container is isolated from other seats")
	close_game(g)
	print("Locker migration and isolation: %s (%d checks, %d failures)"%["PASS" if failures==0 else "FAIL",checks,failures]);quit(1 if failures else 0)
