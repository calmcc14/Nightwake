extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
var checks:=0
var failures:=0
var game
var v: SubViewport

func _initialize(): run.call_deferred()

func expect(ok: bool, message: String):
	checks+=1
	if not ok:failures+=1;push_error(message)

func button(label: String) -> Button:
	for b in game.buttons:
		if b.text==label:return b
	return null

func meta_button(key: String,value: String) -> Button:
	for b in game.buttons:
		if b.get_meta(key,"")==value:return b
	return null

func press_pad(index: int):
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.device=21;e.button_index=index;e.pressed=down
		root.push_input(e)

func click(target: Button):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		e.position=target.position+target.size*.5;e.global_position=e.position
		v.push_input(e,true)

func bounds():
	for b in game.buttons:
		var font: Font=b.get_theme_font("font")
		var text_size: Vector2=font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size"))
		expect(text_size.x<=b.size.x-b.get_theme_stylebox("normal").get_minimum_size().x,"Button text fits: "+b.text)
		expect(Rect2(0,0,1152,648).encloses(Rect2(b.position,b.size)),"Button fits inside viewport: "+b.text)

func run():
	var deck:=Deck.instantiate()
	game=deck.get_node("GameViewport/FlightGame")
	game.settings_path="user://card-ui-%d.cfg"%OS.get_process_id()
	game.online.profile_path=game.settings_path+".online"
	root.add_child(deck);v=deck.game_viewport
	game.set_process(false);game.set_physics_process(false);game.sound=false;game.music=false
	await process_frame
	var entry:=button("Card Collection")
	expect(entry!=null,"Hangar exposes Card Collection")
	entry.grab_focus()
	press_pad(JOY_BUTTON_A)
	expect(game.state=="ship_cards","Controller opens collection")
	bounds()
	for hull in game.ship_cards.FOUNDER_KEYS:
		expect(meta_button("ship_card",hull).disabled and meta_button("card_buy",hull).disabled,"Empty inventory cannot attach or buy")
	var empty_before: Dictionary=game.ship_cards.snapshot(0)
	click(button("Filter: All"))
	expect(button("Filter: Owned")!=null and meta_button("ship_card","Scout")==null,"Owned view hides missing cards")
	bounds()
	press_pad(JOY_BUTTON_A)
	expect(button("Filter: Missing")!=null and meta_button("card_buy","Scout")!=null,"Controller cycles focused filter; Missing keeps purchase actions")
	click(button("Filter: Missing"))
	expect(button("Filter: Duplicates")!=null and meta_button("ship_card","Scout")==null,"Empty duplicate view")
	click(button("Filter: Duplicates"))
	expect(game.ship_cards.snapshot(0)==empty_before,"Filter does not alter inventory")
	click(button("Veteran set (3)"))
	bounds()
	for hull in game.ship_cards.VETERAN_KEYS:
		expect(meta_button("ship_card",hull).disabled and meta_button("card_buy",hull).disabled,"Empty Veteran inventory cannot attach or buy")
	expect(meta_button("ship_card","Scout")==null,"Veteran set shows only its three cards")
	click(button("Founder set (4)"))
	expect(meta_button("ship_card","Interceptor")==null,"Founder set shows only its four cards")
	expect(button("Exchange full set").disabled,"Cannot redeem empty set")
	press_pad(JOY_BUTTON_B)
	expect(game.state=="hangar" and v.gui_get_focus_owner()==button("Card Collection"),"Controller Back restores Hangar collection focus")
	button("Card Collection").pressed.emit()
	for hull in game.ship_cards.KEYS:
		expect(game.ship_cards.award(0,"ui-"+hull,hull),"Earn a card through model fixture")
	game.cards_ui.draw()
	for hull in ["Scout","Anvil","Needle"]:
		click(meta_button("ship_card",hull))
	expect(game.ship_cards.snapshot(0).equipped==["Scout","Anvil","Needle"] and meta_button("ship_card","Moth").disabled,"Three attached unique cards, fourth disabled")
	bounds()
	click(button("Veteran set (3)"))
	expect(meta_button("ship_card","Interceptor").disabled,"Three-card cap applies across both pages")
	click(button("Founder set (4)"))
	click(meta_button("ship_card","Scout"))
	expect(meta_button("ship_card","Moth").disabled==false and game.ship_cards.snapshot(0).equipped.size()==2,"Detach frees a slot")
	click(button("Veteran set (3)"))
	click(meta_button("ship_card","Interceptor"))
	expect(game.ship_cards.snapshot(0).equipped==["Anvil","Needle","Interceptor"],"Veteran card occupies a shared slot")
	bounds()
	click(button("Founder set (4)"))
	expect(meta_button("ship_card","Moth").disabled,"Founder fourth choice remains disabled")
	var mission: Dictionary=game.ship_cards.mission()
	expect(game.ship_cards.complete_mission(0,"ui-mission",mission.day,mission.score_goal,mission.crystals_goal,true),"Earn today's mission credits")
	game.cards_ui.draw()
	expect(not meta_button("card_buy","Scout").disabled,"Earned credits enable purchase")
	var before_purchase: Dictionary=game.ship_cards.snapshot(0)
	game.ship_cards.read_only=true
	click(meta_button("card_buy","Scout"))
	expect(game.ship_cards.snapshot(0)==before_purchase and "unchanged" in game.cards_ui.note,"Failed transaction leaves credits and inventory intact")
	game.ship_cards.read_only=false
	click(meta_button("card_buy","Scout"))
	expect(game.ship_cards.snapshot(0).counts.Scout==2 and game.ship_cards.snapshot(0).credits==0,"Purchase consumes credits and adds exactly one card")
	expect(meta_button("card_buy","Scout").disabled,"Zero credits disable further purchase")
	var filter_before: Dictionary=game.ship_cards.snapshot(0)
	click(button("Filter: All"))
	expect(meta_button("ship_card","Scout")!=null and meta_button("ship_card","Moth")!=null,"Owned view shows all currently owned cards")
	click(button("Filter: Owned"))
	expect(meta_button("ship_card","Scout")==null and not button("Exchange full set").disabled,"Empty Missing view preserves complete set redemption")
	click(button("Filter: Missing"))
	expect(meta_button("ship_card","Scout")!=null and meta_button("ship_card","Moth")==null,"Duplicates shows only two-copy Scout")
	bounds()
	click(button("Veteran set (3)"))
	expect(meta_button("ship_card","Interceptor")==null and not button("Exchange full set").disabled,"Duplicate filter across sets does not change redemption")
	click(button("Founder set (4)"))
	click(button("Filter: Duplicates"))
	expect(game.ship_cards.snapshot(0)==filter_before,"Filters preserve cards, credits, and slots")
	button(">").pressed.emit()
	expect(game.cards_ui.seat==1 and meta_button("ship_card","Scout").disabled and game.ship_cards.snapshot(1).counts.Scout==0,"Switch pilot shows independent empty collection")
	click(button("Daily missions"))
	expect(game.state=="daily_missions","Collection opens daily missions")
	press_pad(JOY_BUTTON_B)
	expect(game.state=="ship_cards" and game.cards_ui.seat==1,"Daily mission Back returns to same pilot collection")
	button("<").pressed.emit()
	expect(game.cards_ui.seat==0,"Return to first pilot")
	var before: Dictionary=game.ship_cards.snapshot(0)
	click(button("Exchange full set"))
	expect(game.state=="ship_cards_confirm" and game.ship_cards.snapshot(0)==before,"Exchange asks before consuming set")
	press_pad(JOY_BUTTON_B)
	expect(game.state=="ship_cards" and game.ship_cards.snapshot(0)==before,"Cancel preserves exact inventory")
	click(button("Exchange full set"))
	click(button("Exchange 4 cards"))
	expect(game.state=="ship_cards" and game.ship_cards.snapshot(0).badge and game.ship_cards.snapshot(0).counts.Scout==1 and game.ship_cards.snapshot(0).equipped==["Interceptor"] and not game.ship_cards.snapshot(0).veteran_badge,"Founder exchange consumes only its set, preserves Veteran slot and badge")
	expect(button("Badge unlocked").disabled,"Badge cannot be redeemed twice")
	bounds()
	click(button("Veteran set (3)"))
	expect(not button("Exchange full set").disabled,"Veteran set redeem independently available")
	var veteran_before: Dictionary=game.ship_cards.snapshot(0)
	click(button("Exchange full set"))
	expect(game.state=="ship_cards_confirm" and game.ship_cards.snapshot(0)==veteran_before,"Veteran redemption confirmation")
	press_pad(JOY_BUTTON_B)
	expect(game.state=="ship_cards" and game.cards_ui.set_name=="veteran" and game.ship_cards.snapshot(0)==veteran_before,"Cancel preserves Veteran set and page")
	click(button("Exchange full set"))
	click(button("Exchange 3 cards"))
	var final_cards: Dictionary=game.ship_cards.snapshot(0)
	expect(final_cards.badge and final_cards.veteran_badge and final_cards.equipped.is_empty() and final_cards.counts.Scout==1,"Veteran exchange preserves Founder badge and remaining Founder cards")
	expect(button("Badge unlocked").disabled,"Veteran badge cannot be redeemed twice")
	bounds()
	button(">").pressed.emit()
	expect(game.cards_ui.seat==1 and game.cards_ui.set_name=="veteran" and button("Exchange full set").disabled,"Veteran page tracks independent pilot inventory")
	var second_mission: Dictionary=game.ship_cards.mission()
	expect(game.ship_cards.complete_mission(1,"veteran-ui-mission",second_mission.day,second_mission.score_goal,second_mission.crystals_goal,true),"Earn second local pilot mission credits")
	game.cards_ui.draw()
	click(meta_button("card_buy","Bastion"))
	expect(game.ship_cards.snapshot(1).counts.Bastion==1 and game.ship_cards.snapshot(1).credits==0 and game.ship_cards.snapshot(0)==final_cards,"Buy Veteran card for earned credits without affecting other pilot")
	deck.free()
	await process_frame
	print("Card Collection UI: %d checks, %d failures"%[checks,failures])
	quit(failures)
