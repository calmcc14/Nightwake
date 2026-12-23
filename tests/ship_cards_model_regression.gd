extends SceneTree
const Cards=preload("res://scripts/ship_cards.gd")
var fails:=0
var checks:=0
func check(ok: bool, label: String):
	checks+=1
	if not ok:
		fails+=1
		push_error(label)

func _initialize():
	call_deferred("run")

func run():
	var path:="user://ship-cards-tests.cfg"
	var c:=Cards.new(path)
	check(not c.read_only and c.snapshot(0).counts=={"Scout":0,"Anvil":0,"Needle":0,"Moth":0,"Interceptor":0,"Firefly":0,"Bastion":0},"Blank profile safely starts empty")
	check(not c.award(-1,"invalid","Scout") and not c.award(0,"","Scout") and not c.award(0,"wrong","Other"),"Reject malformed awards")
	check(not c.equip(0,["Scout"]) and not c.redeem(0),"Reject missing cards")
	for key in Cards.FOUNDER_KEYS:
		check(c.award(0,"run-"+key,key),"Award "+key)
	check(not c.award(0,"run-Scout","Scout") and not c.award(0,"run-Scout","Anvil"),"Duplicate run never awards")
	check(c.award(0,"run-extra","Scout"),"Earn duplicate")
	check(c.award(1,"run-Scout","Scout"),"Run token separate per seat")
	check(c.snapshot(1).counts.Anvil==0,"Seat ownership isolated")
	check(c.equip(0,["Scout","Anvil","Moth"]),"Three distinct equipped")
	check(not c.equip(0,["Scout","Scout"]) and not c.equip(0,Cards.KEYS),"Reject repeated or fourth card")
	var exposed:=c.snapshot(0)
	exposed.counts.Scout=9000
	exposed.equipped.clear()
	check(c.snapshot(0).counts.Scout==2 and c.snapshot(0).equipped.size()==3,"Snapshot mutation cannot alter real records")
	var reopen:=Cards.new(path)
	check(reopen.snapshot(0)==c.snapshot(0) and reopen.snapshot(1)==c.snapshot(1),"Cold reopen persists all seats")
	check(reopen.redeem(0),"Exchange complete set for badge")
	check(reopen.snapshot(0).badge and reopen.snapshot(0).counts.Scout==1 and reopen.snapshot(0).equipped==["Scout"],"Badge nonstacking, consume all four, remove last-copy equip")
	check(not reopen.redeem(0) and not reopen.award(0,"run-Anvil","Anvil"),"Cannot redeem twice or re-award spent card")
	check(not c.award(0,"stale","Needle"),"Do not overwrite newer model from stale instance")
	check(reopen.prepare_trade(0,"token-1","Scout","Moth","friend-1",true),"Reserve exact give")
	check(reopen.snapshot(0).counts.Scout==0 and reopen.snapshot(0).equipped.is_empty(),"Reservation unavailable and unequipped")
	check(reopen.prepare_trade(0,"token-1","Scout","Moth","friend-1",true),"Idempotent prepare")
	check(not reopen.prepare_trade(0,"token-1","Scout","Moth","other-friend",true) and not reopen.prepare_trade(0,"token-1","Scout","Moth","friend-1",false),"Reject altered peer metadata")
	var after_prepare:=Cards.new(path)
	check(after_prepare.pending_trades(0).size()==1 and after_prepare.trade_state("token-1")=="prepared","Cold reopen retains exact pending ledger")
	check(after_prepare.records_for_peer(0,"friend-1").size()==1 and after_prepare.records_for_peer(0,"other-friend").is_empty(),"Peer ledger scoped")
	check(after_prepare.commit_trade("token-1") and after_prepare.commit_trade("token-1") and not after_prepare.abort_trade("token-1"),"Commit exactly once, cannot refund committed transaction")
	var after_commit:=Cards.new(path)
	check(after_commit.snapshot(0).counts.Moth==1 and after_commit.pending_trades(0).is_empty() and after_commit.trade_state("token-1")=="committed","Cold reopen receives exactly one card")
	check(after_commit.prepare_trade(0,"token-2","Moth","Needle","friend-2",false),"Prepare second trade")
	check(after_commit.abort_trade("token-2") and after_commit.abort_trade("token-2") and not after_commit.commit_trade("token-2"),"Abort returns exact give once, blocks commit")
	check(after_commit.snapshot(0).counts.Moth==1 and after_commit.snapshot(0).counts.Needle==0,"Aborted trade restores exact ownership")
	check(not after_commit.prepare_trade(0,"self","Moth","Moth") and not after_commit.prepare_trade(0,"unowned","Needle","Scout"),"Reject same/unowned trade")
	check(after_commit.trade_record("token-1").peer_profile=="friend-1" and after_commit.snapshot(1).counts.Scout==1,"Trade metadata and other seat unchanged")
	var day:=Time.get_date_string_from_system(true)
	var objective:=Cards.mission(day)
	check(objective.day==day and objective.reward==3 and Cards.mission("not-a-date").is_empty() and Cards.mission("2026-02-29").is_empty(),"UTC mission definition validates dates")
	var next_day:=Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(day+"T00:00:00"))+86400)
	check(Cards.mission(next_day).description!=objective.description,"Daily mission rotates")
	check(not after_commit.buy(0,"Scout") and not after_commit.buy(0,"Other"),"No cards bought without earned credits")
	check(not after_commit.complete_mission(0,"mission-wrong-day",next_day,9999,9999,true),"Reject future-day reward")
	check(not after_commit.complete_mission(0,"mission-insufficient",day,0,0,false),"Reject incomplete objective")
	check(after_commit.complete_mission(0,"mission-complete",day,objective.score_goal,objective.crystals_goal,true),"Earn exact mission credits")
	check(not after_commit.complete_mission(0,"mission-complete",day,9999,9999,true) and not after_commit.complete_mission(0,"another-run",day,9999,9999,true),"One credit reward per seat/day")
	check(after_commit.snapshot(0).credits==3 and after_commit.snapshot(1).credits==0 and after_commit.mission_claimed(0,day),"Earned credits isolated by seat")
	check(not after_commit.buy(0,"Other") and after_commit.snapshot(0).credits==3,"Invalid purchase has no debit")
	check(after_commit.buy(0,"Scout") and after_commit.snapshot(0).credits==0 and after_commit.snapshot(0).counts.Scout==1 and not after_commit.buy(0,"Scout"),"Purchase spends exact earned credits once and adds card")
	var currency_cold:=Cards.new(path)
	check(currency_cold.snapshot(0).credits==0 and currency_cold.snapshot(0).counts.Scout==1 and currency_cold.mission_claimed(0,day),"Purchase and daily receipt survive cold reload")
	# Veteran cards share the same binder, earned currency, and trade journal.
	var veteran:=Cards.new(path)
	check(not veteran.redeem(2,"veteran") and not veteran.redeem(2,"unknown"),"Reject incomplete or unknown collection")
	for key in Cards.VETERAN_KEYS:
		check(veteran.award(2,"vet-"+key,key),"Award "+key)
	check(veteran.award(2,"extra-Bastion","Bastion") and veteran.award(2,"founder-Scout","Scout"),"Collect duplicates across sets")
	check(veteran.equip(2,["Scout","Interceptor","Bastion"]) and not veteran.equip(2,["Scout","Interceptor","Firefly","Bastion"]),"Mixed sets share three distinct attachment slots")
	check(veteran.redeem(2,"veteran") and not veteran.redeem(2,"veteran"),"Veteran badge redeems once")
	check(veteran.snapshot(2).veteran_badge and not veteran.snapshot(2).badge and veteran.snapshot(2).counts.Scout==1 and veteran.snapshot(2).counts.Bastion==1 and veteran.snapshot(2).equipped==["Scout","Bastion"],"Veteran redemption preserves founder cards and last-copy rules")
	check(veteran.prepare_trade(2,"vet-trade","Bastion","Firefly","friend-v",true) and veteran.commit_trade("vet-trade"),"New cards support existing trade API")
	var vet_reopen:=Cards.new(path)
	check(vet_reopen.snapshot(2).veteran_badge and vet_reopen.snapshot(2).counts.Firefly==1 and not vet_reopen.snapshot(2).counts.Bastion,"Veteran badge and trade persist")
	for key in ["Anvil","Needle","Moth"]:
		check(vet_reopen.award(2,"founder-"+key,key),"Complete founder set after veteran badge")
	check(vet_reopen.redeem(2) and vet_reopen.snapshot(2).badge and vet_reopen.snapshot(2).veteran_badge,"Both permanent badges coexist")
	check(vet_reopen.complete_mission(3,"buy-veteran",day,9999,9999,true) and vet_reopen.buy(3,"Interceptor") and vet_reopen.snapshot(3).counts.Interceptor==1 and vet_reopen.snapshot(3).credits==0,"Buy veteran with earned credits only")
	check_v1_migration()
	# A pending directory causes a real write failure; in-memory data must stay untouched.
	var bad_path:="user://ship-cards-blocked.cfg"
	var bad:=Cards.new(bad_path)
	check(bad.complete_mission(0,"bad-mission",day,9999,9999,true),"Fund test purchase through real mission")
	DirAccess.make_dir_recursive_absolute(bad.path+".pending")
	check(not bad.award(0,"failed","Scout") and not bad.buy(0,"Scout") and bad.snapshot(0).counts.Scout==0 and bad.snapshot(0).credits==3,"Write failure leaves card and credits unchanged")
	# Corrupt the saved sidecar; never fall back to an old ledger that could mint twice.
	var file:=FileAccess.open(after_commit.path,FileAccess.WRITE)
	file.store_buffer(PackedByteArray([1,2,3]))
	file.close()
	var damaged:=Cards.new(path)
	check(damaged.read_only and not damaged.award(0,"new","Scout") and not damaged.commit_trade("token-1"),"Corruption safely disables mutation")
	check(FileAccess.get_file_as_bytes(after_commit.path)==PackedByteArray([1,2,3]),"Corruption is not silently overwritten")
	print("SHIP CARDS MODEL: %d checks, %d failures"%[checks,fails])
	quit(fails)

func legacy_write(path: String, data: Dictionary):
	var payload:=var_to_bytes(data)
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(payload)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_buffer(payload)
	file.store_buffer(digest.finish())
	file.close()

func check_v1_migration():
	# Write literal version-one layout (not v2 save with a version tag changed).
	var old_seats: Array=[]
	for i in 4:
		old_seats.append({"counts":{"Scout":0,"Anvil":0,"Needle":0,"Moth":0},"equipped":[],"badge":false,"awards":{},"credits":0,"missions":{}})
	old_seats[0].counts={"Scout":1,"Anvil":2,"Needle":0,"Moth":0}
	old_seats[0].equipped=["Scout","Anvil"]
	old_seats[0].credits=6
	old_seats[0].missions={"2026-12-23":"old-mission"}
	old_seats[0].awards={"old-win":"Anvil"}
	old_seats[1].badge=true
	old_seats[1].counts.Needle=1
	old_seats[1].equipped=["Needle"]
	var legacy: Dictionary={"version":1,"seats":old_seats,"trades":{
		"legacy-pending":{"token":"legacy-pending","seat":0,"give":"Moth","receive":"Needle","peer_profile":"legacy-friend","proposer":true,"state":"prepared"},
		"legacy-complete":{"token":"legacy-complete","seat":1,"give":"Scout","receive":"Needle","peer_profile":"legacy-friend","proposer":false,"state":"committed"}
	}}
	var path:="user://ship-cards-v1.cfg"
	legacy_write(path+".shipcards",legacy)
	var original_bytes:=FileAccess.get_file_as_bytes(path+".shipcards")
	var migrated:=Cards.new(path)
	check(not migrated.read_only and migrated.snapshot(0).counts.Scout==1 and migrated.snapshot(0).counts.Anvil==2 and migrated.snapshot(0).credits==6 and migrated.snapshot(0).equipped==["Scout","Anvil"],"True v1 migration preserves ownership, credits and attachments")
	check(not migrated.snapshot(0).veteran_badge and migrated.snapshot(1).badge and not migrated.snapshot(1).veteran_badge and migrated.snapshot(0).counts.Interceptor==0,"New collection starts empty, founder badge retained")
	check(migrated.mission_claimed(0,"2026-12-23") and not migrated.award(0,"old-win","Anvil") and migrated.trade_record("legacy-pending")==legacy.trades["legacy-pending"] and migrated.trade_record("legacy-complete")==legacy.trades["legacy-complete"],"Legacy receipts and exact prepared/committed journal retained")
	check(FileAccess.get_file_as_bytes(path+".shipcards")==original_bytes,"Read migration leaves original bytes until next real commit")
	check(migrated.commit_trade("legacy-pending") and not migrated.abort_trade("legacy-complete") and migrated.buy(0,"Bastion"),"Legacy pending trade safely completes; new purchase commits migrated ledger")
	var reopened:=Cards.new(path)
	check(reopened.snapshot(0).counts.Needle==1 and reopened.snapshot(0).counts.Bastion==1 and reopened.snapshot(0).credits==3 and reopened.trade_state("legacy-pending")=="committed" and reopened.snapshot(1).badge,"Version-two cold reload preserves old and new state")
	var raw:=FileAccess.get_file_as_bytes(path+".shipcards")
	check(bytes_to_var(raw.slice(0,raw.size()-32)).version==2,"First mutation persists actual version-two layout")
	legacy.seats[0].counts.Interceptor=1
	var invalid:="user://ship-cards-v1-invalid.cfg"
	legacy_write(invalid+".shipcards",legacy)
	check(Cards.new(invalid).read_only,"Malformed legacy payload cannot smuggle veteran cards")
