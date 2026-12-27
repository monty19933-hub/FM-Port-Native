extends RefCounted

enum Mode { MENU, SAVE, TITLE, SAVED, DECLINED }
var panel := Mode.MENU
var option := 0
var rows: PackedStringArray
var answers: PackedStringArray
var save_ok := ""
var save_cancelled := ""

func configure(labels: String, choices: String) -> void:
	rows = labels.split("\n")
	answers = choices.split("\n")


func choose(row: int) -> String:
	match panel:
		Mode.MENU:
			option = 0
			match row:
				0: panel = Mode.SAVE
				1: return "deck"
				2: panel = Mode.TITLE
				3: return "leave"
		Mode.TITLE:
			panel = Mode.MENU
			if option==1:
				return "title"
		Mode.SAVE:
			panel = Mode.DECLINED
			if option==0:
				return "save"
		_:
			panel = Mode.MENU
	return ""


func move(row: int, step: int) -> int:
	if panel==Mode.MENU:
		return clampi(row+step,0,3)
	if panel in [Mode.SAVE,Mode.TITLE]:
		option = clampi(option+step,0,1)
	return row


func click(pos: Vector2, row: int) -> int:
	var menu := Rect2(16,58,120,48)
	if panel==Mode.TITLE:
		menu = Rect2(144,114,24,24)
	elif panel==Mode.SAVE:
		menu = Rect2(32,94,256,24)
	elif panel!=Mode.MENU:
		return row
	if not menu.has_point(pos):
		return -1
	var index := floori((pos.y-menu.position.y)/12)
	if panel==Mode.MENU:
		return index
	option = index
	return row


func _shade(r: FMDuelRaster, x: int, y: int, width: int, h: int) -> void:
	for edge in [y-h,y+h]:
		var t := [0,x,edge,0,0,160,x+width,edge,0,0,160,x-8,y,0,0,128,x+width+8,y,0,0,128]
		r._triangle(t,1,6,11,-1,128,-1,-2)
		r._triangle(t,6,11,16,-1,128,-1,-2)


func _highlight(r: FMDuelRaster, x: int, y: int, width: int, peak: int) -> void:
	r.colored = true
	for edge in [y,y+12]:
		var low := (peak>>2)*257
		var high := peak*257
		var t := [0,x,edge,0,0,low,x+width,edge,0,0,low,x,y+8,0,0,high,x+width,y+8,0,0,high]
		r._triangle(t,1,6,11,-1,128,-1,-5)
		r._triangle(t,6,11,16,-1,128,-1,-5)
	r.colored = false


func draw(r: FMDuelRaster, row: int, cycle: int, prompt: int, dx := 0) -> void:
	var peak := 128+cycle*2 if cycle<64 else 254-(cycle-64)*2
	_shade(r,16+dx,80,120,32)
	for i in rows.size():
		r.text(rows[i],76+dx-rows[i].length()*4,58+12*i)
	_highlight(r,16+dx,58+row*12,120,peak)
	if panel==Mode.MENU:
		return
	if panel==Mode.TITLE:
		_shade(r,144,124,24,20)
		for i in answers.size():
			r.text(answers[i],156-answers[i].length()*4,114+12*i)
		_highlight(r,144,114+option*12,24,peak)
		return
	for p in [[32,70,16,32,96,8],[192,130,16,40,96,8],[128,70,0,120,64,8],
			[128,130,0,120,64,8],[32,130,16,32,96,8],[192,70,16,40,96,8],
			[24,70,0,32,8,72],[288,70,8,32,8,72],[32,76,128,184,112,56],
			[144,76,128,184,112,56],[256,76,128,184,32,56]]:
		r._sprite(r.ICON,0xb60980,p[0],p[1],p[2],p[3],p[4],p[5])
	if panel==Mode.SAVE:
		r.text(rows[0],32,82,4,0xb61020)
		r.text("?",64,82)
		r.text(answers[1],40,94)
		r.text(answers[0],40,106)
		_highlight(r,32,94+option*12,256,peak)
	else:
		var line := save_ok if panel==Mode.SAVED else save_cancelled
		r.text(line,160-line.length()*4,94)
		var cell: Array = [[16,48],[32,48],[16,64],[32,48]][prompt%4]
		r._sprite(r.ICON,0xb60880,272,112,cell[0],cell[1],16,16)
