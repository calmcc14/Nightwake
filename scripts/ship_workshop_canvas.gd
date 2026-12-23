extends "res://scripts/instruments.gd"

const GRID := 12.0
const BOARD := 384.0
var workshop

func _draw():
	draw_rect(Rect2(0,0,BOARD,BOARD),Color("#101a30"))
	if workshop==null: return
	if workshop.show_grid:
		for y in range(0,32,4):
			for x in range(0,32,4):
				if (x+y)%8==0: draw_rect(Rect2(x*GRID,y*GRID,4*GRID,4*GRID),Color("#152139"))
	hull(Vector2(BOARD,BOARD)*.5,0,PILOT_COLORS[workshop.seat],GRID*.5,.12,workshop.model,Color.TRANSPARENT,workshop.fittings(),workshop.draft.pixels)
	if workshop.show_grid:
		for i in range(0,33):
			var ink := Color("#627a99") if i%8==0 else Color("#26374d")
			ink.a=.45 if i%8==0 else .30
			draw_line(Vector2(i*GRID,0),Vector2(i*GRID,BOARD),ink)
			draw_line(Vector2(0,i*GRID),Vector2(BOARD,i*GRID),ink)
	var preview:=Color(workshop.brush,.50)
	for q in workshop.shape_points():
		draw_rect(Rect2(Vector2(q)*GRID,Vector2.ONE*GRID),preview)
	if workshop.tool=="Stamp":
		var ink:=Color(workshop.brush,.48)
		for q in workshop.stamp_points():
			draw_rect(Rect2(Vector2(q)*GRID,Vector2.ONE*GRID),ink)
	var selected: Rect2i=workshop.selection_outline()
	if selected.has_area():
		draw_rect(Rect2(Vector2(selected.position)*GRID,Vector2(selected.size)*GRID),Color(0.4,0.9,1.0,.16))
		draw_rect(Rect2(Vector2(selected.position)*GRID,Vector2(selected.size)*GRID),ICE,false,2)
	if workshop.tool=="Paste" and workshop.inside_board(workshop.cursor):
		var valid: bool=workshop.can_paste(workshop.cursor)
		for offset in workshop.clip_pixels:
			var q: Vector2i=workshop.cursor+offset
			if workshop.inside_board(q):
				var ink:=Color(workshop.clip_pixels[offset],.55) if valid else Color("#ff6666")
				draw_rect(Rect2(Vector2(q)*GRID,Vector2.ONE*GRID),ink,valid,1)
	if workshop.cursor.x>=0:
		draw_rect(Rect2(Vector2(workshop.cursor)*GRID,Vector2.ONE*GRID),Color("#fff0ac"),false,2)
	draw_rect(Rect2(0,0,BOARD,BOARD),ICE,false,1)
