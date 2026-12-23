extends RefCounted
## Campaign tracking is per device. All drawings consume data; only the pilot's
## explicit tracking action writes and only the existing finish path grants rewards.
const Stamps := preload("res://scripts/ship_stamps.gd")
const PL={
	"Reward receipt (%d)":"Pokwitowanie nagr\u00f3d (%d)","REWARD RECEIPT":"POKWITOWANIE NAGR\u00d3D",
	"Banked %d/%d":"Zapisano %d/%d","This flight +%d":"Ten lot +%d","TRACKED UNLOCK":"OBSERWOWANY CEL",
	"Choose an unfinished row to track its reward. Select it again to stop.":"Wybierz nieuko\u0144czony cel, aby go obserwowa\u0107. Wybierz ponownie, aby przesta\u0107.",
	"%d / %d unlocked":"%d / %d odblokowano","Reward: %s":"Nagroda: %s","READY TO BANK":"GOTOWE DO ZAPISU",
	"Practice does not count.":"Trening nie wlicza si\u0119.","View tracked goal":"Zobacz obserwowany cel",
	"%d new rewards on this device":"Nowe nagrody na tym urz\u0105dzeniu: %d","Back":"Wstecz",
	"Crew hangar":"Hangar za\u0142ogi","Map selection":"Wyb\u00f3r mapy","Salvage Exchange":"Gie\u0142da z\u0142omu",
	"Archive > Pets / Exchange":"Archiwum > Zwierzaki / Gie\u0142da","Archive > Paint shop":"Archiwum > Lakiernia",
	"TRACKING":"OBSERWOWANE","UNLOCKED":"ODBLOKOWANO","Track":"Obserwuj",
	"All goals":"Wszystkie cele","Remaining: %d":"Pozostało: %d","All goals completed.":"Wszystkie cele ukończone."
}
const WHERE={"pet":"Archive > Pets / Exchange","hull":"Crew hangar","map":"Map selection","item":"Salvage Exchange","paint":"Archive > Paint shop","trail":"Archive > Paint shop"}
static func msg(a,s:String)->String:return PL.get(s,s) if a.game.polish_nightmare else s

static func visible_rows(a)->Array:
	var rows:Array=a.Collection.ACHIEVEMENTS
	return rows.filter(func(row):return not a.profile.achievements.has(row[0])) if a.unfinished_achievements_only else rows

static func toggle_filter(a):
	a.unfinished_achievements_only=not a.unfinished_achievements_only
	a.show("Achievements",0)
	a.game.focus_menu_control("achievement_filter",true)

static func draw(a,page:int):
	var g=a.game
	var rows:Array=visible_rows(a)
	var all_rows:Array=a.Collection.ACHIEVEMENTS
	var remaining:=all_rows.filter(func(row):return not a.profile.achievements.has(row[0])).size()
	var pages:=maxi(1,ceili(rows.size()/8.0))
	page=clampi(page,0,pages-1)
	g.caption(msg(a,"%d / %d unlocked")%[all_rows.size()-remaining,all_rows.size()],Vector2(78,178),20,g.ICE,false)
	g.caption(msg(a,"Choose an unfinished row to track its reward. Select it again to stop."),Vector2(78,204),14,g.MUTED,false)
	var filter:Button=g.button(msg(a,"Remaining: %d")%remaining if a.unfinished_achievements_only else msg(a,"All goals"),Vector2(550,178),240,toggle_filter.bind(a),a.unfinished_achievements_only)
	filter.set_meta("achievement_filter",true)
	if rows.is_empty():g.caption(msg(a,"All goals completed."),Vector2(80,250),20,g.ICE,false)
	var tracked_key:String=a.tracked_goal()
	var tracked_index:=rows.find(a.achievement_row(tracked_key))
	if tracked_index>=0 and int(tracked_index/8)!=page:
		var jump:Button=g.button(msg(a,"View tracked goal"),Vector2(804,178),266,open_current.bind(a))
		jump.set_meta("archive_tracked_goal",true)
	var start:=page*8
	for i in range(start,mini(start+8,rows.size())):
		var row:Array=rows[i]
		var key:String=row[0]
		var pos:=Vector2(77+511*((i-start)%2),234+int((i-start)/2)*72)
		var earned:bool=a.profile.achievements.has(key)
		var active:bool=tracked_key==key
		var current:=clampi(int(a.profile.totals.get(row[1],0)),0,int(row[2]))
		var prefix:String=msg(a,"UNLOCKED") if earned else msg(a,"TRACKING") if active else msg(a,"Track")
		var text:String="%s  /  %s    %d/%d"%[prefix,g.localized(key),current,row[2]]
		var b:Button=g.button(text,pos,482,select.bind(a,key,page),active)
		b.add_theme_font_size_override("font_size",15);b.size.y=30;b.disabled=earned
		b.set_meta("track_achievement",key)
		g.caption(g.localized(row[3]),pos+Vector2(4,31),14,g.WHITE,false)
		var reward: String=msg(a,"Reward: %s")%g.localized(row[5])
		for name in Stamps.SHELF:
			if Stamps.requirement(name)==key: reward+="  +  "+name+" stamp"
		g.caption(reward,pos+Vector2(4,49),14,g.GOLD if active else g.ICE,false)
	g.button("Legacy trophies",Vector2(338,556),210,a.show.bind("Legacy trophies"))
	a.collection_pages("Achievements",page,pages)

static func select(a,key:String,page:int):
	if a.track_goal("" if a.tracked_goal()==key else key):
		a.game.cue("select",-17)
		a.show("Achievements",page)
		a.game.focus_menu_control("track_achievement",key)

static func hangar(a):
	var p:Dictionary=a.goal_progress()
	if p.is_empty():return
	var g=a.game
	g.menu_card(Rect2(775,292,315,143),g.GOLD)
	g.caption(msg(a,"TRACKED UNLOCK"),Vector2(792,304),13,g.GOLD,false)
	g.caption(g.localized(p.key),Vector2(792,324),21,g.WHITE,false)
	g.caption(msg(a,"Banked %d/%d")%[p.banked,p.target],Vector2(792,356),16,g.ICE,false)
	var find_goal:Button=g.button(msg(a,"View tracked goal"),Vector2(791,387),283,open_current.bind(a))
	find_goal.set_meta("open_tracked_goal",true)
static func open_current(a):
	var key:String=a.tracked_goal()
	if key.is_empty():return
	var idx:int=visible_rows(a).find(a.achievement_row(key))
	if idx<0:return
	a.show("Achievements",int(idx/8));a.game.focus_menu_control("track_achievement",key)

static func paused(a):
	var p:Dictionary=a.goal_progress()
	if p.is_empty():return
	var g=a.game
	var text:String="%s   /   %s   /   %s"%[g.localized(p.key),msg(a,"Banked %d/%d")%[p.banked,p.target],msg(a,"This flight +%d")%(p.projected-p.banked) if p.eligible else msg(a,"Practice does not count.")]
	if p.eligible and p.projected>=p.target:text+="   /   "+msg(a,"READY TO BANK")
	var label:Label=g.caption(text,Vector2(250,245),14,g.GOLD,false)
	label.set_meta("tracked_unlock_progress",p.duplicate(true))

static func receipt_button(a,rows:Array,position:Vector2,back:Callable):
	if rows.is_empty():return
	var b:Button=a.game.button(msg(a,"Reward receipt (%d)")%rows.size(),position,273,receipt.bind(a,rows,0,back))
	b.set_meta("open_reward_receipt",true)

static func receipt(a,rows:Array,page:int,back:Callable):
	var g=a.game
	a.receipt_back=back
	g.state="reward_receipt"
	g.draw_menu_background(.95)
	var pages:=maxi(1,ceili(rows.size()/6.0))
	page=clampi(page,0,pages-1)
	g.caption(msg(a,"REWARD RECEIPT"),Vector2(55,42),44,g.WHITE,false)
	g.caption(msg(a,"%d new rewards on this device")%rows.size(),Vector2(59,104),19,g.GOLD,false)
	for i in range(page*6,mini(rows.size(),page*6+6)):
		var row=rows[i]
		if not row is Dictionary:continue
		var y:=156+(i-page*6)*62
		g.menu_card(Rect2(57,y,1038,54),g.ICE)
		g.caption(g.localized(str(row.get("reward","?"))),Vector2(75,y+6),19,g.WHITE,false)
		g.caption(g.localized(str(row.get("achievement",""))),Vector2(77,y+29),14,g.MUTED,false)
		g.caption(msg(a,WHERE.get(row.get("kind",""),"")),Vector2(620,y+15),16,g.ICE,false)
	g.button(msg(a,"Back"),Vector2(57,558),233,back,true)
	if pages>1:
		var prev:Button=g.button("Previous",Vector2(613,558),129,receipt.bind(a,rows,page-1,back))
		prev.disabled=page==0;prev.set_meta("receipt_page",-1)
		g.caption("%d / %d"%[page+1,pages],Vector2(770,567),16,g.MUTED,false)
		var next:Button=g.button("Next",Vector2(870,558),130,receipt.bind(a,rows,page+1,back))
		next.disabled=page==pages-1;next.set_meta("receipt_page",1)
		if page>0:(next if not next.disabled else prev).grab_focus()
	g.setup_spatial_menu()
