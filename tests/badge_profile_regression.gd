extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
var game
var view:SubViewport
var checks:=0
var failures:=0
func _initialize(): run.call_deferred()
func expect(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func button(text:String)->Button:
	for b in game.buttons:
		if b.text==text:return b
	return null
func press_pad(index:int):
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.device=21;e.button_index=index;e.pressed=down
		root.push_input(e)
func art(tier:int)->Control:
	for child in game.ui.get_children():
		if child.get_meta("profile_badge_tier",0)==tier:return child
	return null
func label_exists(text:String)->bool:
	for child in game.ui.get_children():
		if child is Label and child.text==text:return true
	return false
func bounds():
	for b in game.buttons:
		var font:Font=b.get_theme_font("font")
		var measured:=font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size"))
		expect(measured.x<=b.size.x-b.get_theme_stylebox("normal").get_minimum_size().x,"Button text fits: "+b.text)
		expect(Rect2(0,0,1152,648).encloses(Rect2(b.position,b.size)),"Button fits: "+b.text)
	for tier in [1,2]:
		var a=art(tier)
		expect(a!=null and Rect2(78,265,988,245).encloses(Rect2(a.position,a.size)),"Badge artwork fits in gallery")
func run():
	var deck=Deck.instantiate()
	game=deck.get_node("GameViewport/FlightGame")
	game.settings_path="user://badge-profile-%d.cfg"%OS.get_process_id()
	game.online.profile_path=game.settings_path+".online"
	root.add_child(deck)
	view=deck.game_viewport
	game.set_process(false)
	game.set_physics_process(false)
	game.sound=false;game.music=false
	await process_frame
	var entry=button("Pilot archive")
	expect(entry!=null,"Hangar contains archive entry")
	entry.grab_focus();press_pad(JOY_BUTTON_A)
	expect(game.state=="archive","Controller opens Archive")
	for tab in game.archive.TABS:
		expect(button(tab)!=null,"All tabs retained: "+tab)
	var profile_button=button("Profile")
	profile_button.grab_focus();press_pad(JOY_BUTTON_A)
	expect(game.state=="archive" and art(1)!=null and art(2)!=null,"Controller opens Profile badge gallery")
	expect(not art(1).unlocked and not art(2).unlocked,"Fresh profile locked crests")
	expect(label_exists("0 / 4 distinct cards held") and label_exists("0 / 3 distinct cards held"),"Empty-set progress")
	bounds()
	# Award and redeem through the real persistent model, not by setting UI flags.
	for hull in game.ship_cards.FOUNDER_KEYS:
		expect(game.ship_cards.award(0,"profile-founder-"+hull,hull),"Earn Founder card")
	expect(game.ship_cards.redeem(0),"Redeem Founder set")
	for hull in game.ship_cards.VETERAN_KEYS:
		expect(game.ship_cards.award(1,"profile-veteran-"+hull,hull),"Earn Veteran card for seat two")
	expect(game.ship_cards.redeem(1,"veteran"),"Redeem Veteran set")
	game.local_pilot_names[1]="Wing Pilot"
	game.archive.show("Profile")
	expect(art(1).unlocked and not art(2).unlocked,"Seat one earned Founder only")
	expect(label_exists("4 / 4 cards redeemed"),"Redeemed Founder progress stays completed despite spent cards")
	var next=button(">")
	next.grab_focus();press_pad(JOY_BUTTON_A)
	expect(game.archive.profile_pilot==1 and art(2).unlocked and not art(1).unlocked,"Switch seat by pad, independent badge state")
	expect(label_exists("PILOT 02 / Wing Pilot") and label_exists("3 / 3 cards redeemed"),"Local profile name and veteran progress")
	expect(view.gui_get_focus_owner()==button(">"),"Seat switch retains focus")
	# Online mode is local-first and cannot choose another local or peer seat.
	game.online.mode=game.online.HOST
	game.archive.show("Profile")
	expect(game.archive.profile_pilot==0 and button("<").disabled and button(">").disabled,"Online seat selection blocked")
	expect(art(1).unlocked and not art(2).unlocked,"Online gallery reads local seat zero only")
	game.archive.switch_profile_pilot(1)
	expect(game.archive.profile_pilot==0,"Direct seat-switch callback respects online guard")
	game.online.mode=game.online.OFFLINE
	game.polish_nightmare=true
	game.archive.show("Profile")
	expect(label_exists("ZDOBYTA / na stale") and label_exists("Wymieniono 4 / 4 kart"),"Profile localized earned and progress")
	# Existing Archive labels may already truncate in Polish; the new Profile button fits.
	var profile=button("Profil")
	expect(profile!=null and profile.get_theme_font("font").get_string_size(profile.text,HORIZONTAL_ALIGNMENT_LEFT,-1,profile.get_theme_font_size("font_size")).x<profile.size.x,"Localized Profile tab fits")
	game.polish_nightmare=false
	game.archive.show("Flight log")
	expect(art(1)==null and button("Flight log")!=null,"Leaving Profile restores existing tab")
	game.archive.show("Profile")
	button("Return to hangar").grab_focus();press_pad(JOY_BUTTON_A)
	expect(game.state=="hangar","Controller return to hangar")
	print("Pilot profile gallery: %d checks, %d failures"%[checks,failures])
	deck.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)