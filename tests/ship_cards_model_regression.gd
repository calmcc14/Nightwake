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
	check(not c.read_only and c.snapshot(0).counts=={"Scout":0,"Anvil":0,"Needle":0,"Moth":0},"Blank profile safely starts empty")
	check(not c.award(-1,"invalid","Scout") and not c.award(0,"","Scout") and not c.award(0,"wrong","Other"),"Reject malformed awards")
	check(not c.equip(0,["Scout"]) and not c.redeem(0),"Reject missing cards")
	for key in Cards.KEYS:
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
