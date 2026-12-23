extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
var game
var view:SubViewport
var checks:=0
var failures:=0

func _initialize():run.call_deferred()
func expect(ok:bool,msg:String):
	checks+=1
	if not ok:failures+=1;push_error(msg)
func button(text:String)->Button:
	for b in game.buttons:
		if b.text==text:return b
	return null
func press_pad(index:int):
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.device=21;e.button_index=index;e.pressed=down
		root.push_input(e)

func click(target: Button):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		e.position=target.position+target.size*.5;e.global_position=e.position
		view.push_input(e,true)

func label_exists(value:String)->bool:
	for node in game.ui.get_children():
		if node is Label and node.text==value:return true
	return false
func equipped_art()->Array:
	var list:=[]
	for node in game.ui.get_children():
		if node.has_meta("profile_equipped_card"):list.append(node.get_meta("profile_equipped_card"))
	return list
func badge_art(tier:int)->Control:
	for node in game.ui.get_children():
		if node.get_meta("profile_badge_tier",0)==tier:return node
	return null
func fit():
	for b in game.buttons:
		var font:Font=b.get_theme_font("font")
		var measured:=font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size"))
		if b.position.y>=560:
			expect(measured.x<=b.size.x-b.get_theme_stylebox("normal").get_minimum_size().x,"Footer text fits: "+b.text)
	for node in game.ui.get_children():
		if not node is Label or node.position.y<190 or node.position.y>=550:continue
		var font:Font=node.get_theme_font("font")
		var measured:=font.get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,node.get_theme_font_size("font_size"))
		if node.autowrap_mode!=TextServer.AUTOWRAP_OFF:
			expect(node.get_line_count()<=2,"Wrapped perk fits: "+node.text)
		else:
			expect(measured.x<=node.size.x+1,"Profile label fits: "+node.text)
		expect(Rect2(0,0,1152,648).encloses(Rect2(node.position,node.size)),"Profile label in viewport: "+node.text)

func run():
	var deck=Deck.instantiate()
	game=deck.get_node("GameViewport/FlightGame")
	game.settings_path="user://profile-loadout-%d.cfg"%OS.get_process_id()
	game.online.profile_path=game.settings_path+".online"
	root.add_child(deck);view=deck.game_viewport
	game.set_process(false);game.set_physics_process(false);game.sound=false;game.music=false
	await process_frame
	var entry=button("Pilot archive")
	expect(entry!=null,"Hangar contains actual Archive button")
	click(entry)
	await process_frame
	expect(game.state=="archive","Pointer opens Archive")
	button("Profile").grab_focus();press_pad(JOY_BUTTON_A)
	expect(badge_art(1)!=null and badge_art(2)!=null,"Profile defaults to badge gallery")
	button("Card loadout").grab_focus();press_pad(JOY_BUTTON_A)
	await process_frame
	expect(game.archive.profile_loadout and label_exists("Equipped cards: 0 / 3"),"Controller opens empty loadout")
	expect(label_exists("Slot 1 / Empty") and label_exists("Slot 2 / Empty") and label_exists("Slot 3 / Empty"),"Empty slots explicitly shown")
	expect(not badge_art(1).unlocked and not badge_art(2).unlocked and label_exists("No bonus (not earned)"),"Locked badge has no bonus")
	fit()
	# Award a real complete pair of sets and spare cards via model.
	for key in game.ship_cards.KEYS:
		expect(game.ship_cards.award(0,"loadout-redeem-"+key,key),"Award "+key)
	expect(game.ship_cards.redeem(0),"Earn Founder")
	expect(game.ship_cards.redeem(0,"veteran"),"Earn Veteran")
	for key in ["Moth","Interceptor","Bastion"]:
		expect(game.ship_cards.award(0,"loadout-extra-"+key,key),"Earn spare "+key)
	expect(game.ship_cards.equip(0,["Moth","Interceptor","Bastion"]),"Attach mixed-set cards")
	expect(game.ship_cards.award(1,"other-pilot","Firefly") and game.ship_cards.equip(1,["Firefly"]),"Second seat owns different card")
	game.local_pilot_names[1]="Wing Pilot"
	game.archive.show("Profile")
	await process_frame
	expect(equipped_art()==["Moth","Interceptor","Bastion"],"Actual three mixed-set perks in equip order")
	expect(label_exists("+20 crystal pickup range") and label_exists("-8% rail firing interval") and label_exists("+0.20s dash shield"),"Attached bonuses appear")
	expect(badge_art(1).unlocked and badge_art(2).unlocked and label_exists("+10 crystal pickup range") and label_exists("+0.5 rail damage"),"Both earned badge bonuses appear")
	expect(label_exists("Equipped cards: 3 / 3") and label_exists("LOCAL LOADOUT"),"Local status and three of three slots")
	expect(label_exists("Cards and earned badges affect eligible regular flights, not fixed challenge or practice modes.") and label_exists("Bonuses lock at launch; changes do not alter a resumed flight."),"Honest eligibility and checkpoint explanation")
	fit()
	click(button(">"))
	await process_frame
	expect(game.archive.profile_pilot==1 and equipped_art()==["Firefly"] and label_exists("PILOT 02 / Wing Pilot"),"Pointer switches to independent seat")
	expect(not badge_art(1).unlocked and not badge_art(2).unlocked,"Other seat badges are not inherited")
	expect(label_exists("-0.20s dash cooldown") and label_exists("Slot 2 / Empty"),"Second pilot actual bonus and empty slot")
	expect(view.gui_get_focus_owner()==button(">"),"Seat switch maintains focus")
	var before:Dictionary=game.ship_cards.snapshot(1)
	click(button("Edit this pilot's cards"))
	await process_frame
	expect(game.state=="ship_cards" and game.cards_ui.seat==1,"Edit shortcut opens exact selected pilot's actual collection")
	expect(game.ship_cards.snapshot(1)==before,"Read-only navigation changes no collection data")
	game.cards_ui.exit()
	click(button("Pilot archive"))
	button("Profile").grab_focus();press_pad(JOY_BUTTON_A)
	expect(game.archive.profile_loadout,"Return to Profile retains selected subpage")
	# Online profile uses only local seat 0 and actual readiness.
	game.online.mode=game.online.HOST
	game.online.local_ready=false
	game.archive.show("Profile")
	await process_frame
	expect(game.archive.profile_pilot==0 and equipped_art()==["Moth","Interceptor","Bastion"],"Online view never exposes other local or peer profile")
	expect(label_exists("NOT READY") and button("Edit this pilot's cards").disabled and button(">").disabled,"Online readiness and editing/seat guard")
	game.online.local_ready=true
	game.archive.show("Profile")
	expect(label_exists("READY"),"Ready status comes from local session")
	game.archive.edit_profile_cards()
	expect(game.state=="archive","Direct online edit call guarded")
	game.online.mode=game.online.OFFLINE
	game.polish_nightmare=true
	game.archive.show("Profile")
	await process_frame
	expect(label_exists("Zalozone karty: 3 / 3") and label_exists("Stala premia"),"Localized equipped and permanent labels")
	fit()
	game.polish_nightmare=false
	game.archive.show("Profile")
	click(button("Badge gallery"))
	expect(not game.archive.profile_loadout and badge_art(1).unlocked and equipped_art().is_empty(),"Badge gallery retained, loadout not conflated")
	button("Return to hangar").grab_focus();press_pad(JOY_BUTTON_A)
	expect(game.state=="hangar","Controller returns to Hangar")
	print("Pilot card loadout: %d checks, %d failures"%[checks,failures])
	deck.queue_free();await process_frame
	quit(0 if failures==0 else 1)
