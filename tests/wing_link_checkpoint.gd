extends SceneTree
## Two distinct pilots; buy the pet as a stock item, resume a pre-cache save and preserve its exact clock.
const Deck=preload("res://FlightDeck.tscn")
const Save=preload("res://scripts/flight_save.gd")
var checks:=0
var failures:=0
func _initialize(): run.call_deferred()
func check(ok:bool,note:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(note)
func start(cfg):
	var deck=Deck.instantiate()
	var g=deck.get_node("GameViewport/FlightGame")
	g.settings_path=cfg;g.online.profile_path=cfg+".network"
	root.add_child(deck)
	g.set_physics_process(false);g.sound=false;g.music=false
	return g
func buy(g,gear,seat):
	g.dock[seat].stock=[gear]
	g.flight_network.dock_action("buy",gear,seat)
func run():
	var cfg: String="user://wing-old-%d.cfg"%OS.get_process_id()
	var g=start(cfg)
	g.archive.profile.unlocks[g.Collection.reward_key("pet","Mender")]=true
	g.launch(2)
	g.age=g.next_dock-.001;g.advance(.002)
	var q:Dictionary=g.pilots[1]
	q.wallet=500
	var hulls:Array=g.GOODS.keys().filter(func(k):return not g.Collection.DRONES.has(k) and g.Collection.category(k,g.GOODS)=="hull")
	check(hulls.size()>=2 and g.state=="shop" and "Mender" in q.get("unlocked_pets",[]),"Earned Mender and two actual matching ordinary shop items are available")
	buy(g,"Mender",1)
	check(q.pet=="Mender" and "Mender" in q.pet_owned and g.pilots[0].get("pet","")!="Mender","Real P2 purchase equips only P2 and keeps the pet on ordinary stock")
	buy(g,hulls[0],1);buy(g,hulls[0],1)
	check(q.cargo.get(hulls[0],0)==2 and not q.get("wing_link",false),"Two copies of one item cannot accidentally activate the wing")
	buy(g,hulls[1],1)
	check(q.get("wing_link",false) and not g.pilots[0].get("wing_link",false),"Two different matching items activate P2 only")
	g.leave_exchange(0);g.leave_exchange(1)
	var hp_before:float=g.pilots[0].maxhp-3.0
	g.pilots[0].hp=hp_before;q.hp=q.maxhp
	g.pilots[0].p=q.p+Vector2(50,0)
	var due:float=g.age+4.25
	q.companion_due["Mender:0"]=due
	check(g.save_flight(),"Save two-pilot linked Mender during its cooldown")
	var old:Dictionary=Save.read(cfg,false)
	old.erase("integrity_sha256")
	old.pilots[1].erase("wing_link")
	old.pilots[0].wing_link=true # cached information is never authoritative
	var f=FileAccess.open(Save.path_for(cfg,false),FileAccess.WRITE)
	f.store_var(old);f.close()
	g.get_parent().get_parent().free()
	g=start(cfg)
	var restored:Dictionary=Save.read(cfg,false)
	check(not restored.is_empty(),"Pre-Wing-Link checkpoint successfully decodes")
	if restored.is_empty(): quit(1);return
	g.restore_flight(restored)
	q=g.pilots[1]
	check(q.wing_link and not g.pilots[0].wing_link and g.Collection.wing_link_progress(q,g.GOODS).count==2,"Cold migration derives links from each pilot's real inventory, never stale/missing flags")
	check(q.pet=="Mender" and q.pet_owned.has("Mender") and is_equal_approx(q.companion_due["Mender:0"],due),"Restore preserves pet ownership, selected pet and the original nonexpired deadline")
	g.age=due-.01;g.update_companions(1)
	check(is_equal_approx(g.pilots[0].hp,hp_before) and is_equal_approx(q.companion_due["Mender:0"],due),"Saving cannot accelerate the nearby wingmate's next repair")
	g.age=due+.01;g.update_companions(1)
	check(g.pilots[0].hp>hp_before and q.companion_due["Mender:0"]>g.age,"At the genuine deadline the restored link repairs the wounded wingmate")
	var healed:float=g.pilots[0].hp
	g.save_flight();g.restore_flight(Save.read(cfg,false));g.update_companions(1)
	check(g.pilots[0].hp==healed,"Repeated reload after payoff cannot grant a duplicate repair")
	Save.remove(cfg,false)
	g.get_parent().get_parent().free()
	print("Wing Link checkpoint: %s (%d checks, %d failures)"%["PASS" if failures==0 else "FAIL",checks,failures])
	quit(1 if failures else 0)
