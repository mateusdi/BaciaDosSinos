extends Control
var game
const GOLD=Color("ffcf79")
const PAPER=Color("fff1d6")
const DARK=Color("101620ed")
const JADE=Color("72e0cb")
const RED=Color("ff7a63")
const BRONZE=Color("967444")
const GLYPHS=[
	[Vector2(-8,8),Vector2(-4,4),Vector2(-8,0),Vector2(0,8),Vector2(-4,4),Vector2(-4,0),Vector2(4,-8),Vector2(9,-9),Vector2(8,-4),Vector2(0,4),Vector2(-4,4)],
	[Vector2(0,-9),Vector2(8,-6),Vector2(7,3),Vector2(0,10),Vector2(-7,3),Vector2(-8,-6),Vector2(0,-9),Vector2(0,6)],
	[Vector2(5,-10),Vector2(-7,2),Vector2(0,2),Vector2(-4,10),Vector2(8,-2),Vector2(1,-2),Vector2(5,-10)],
	[Vector2(-9,-4),Vector2(8,-4),Vector2(4,-8),Vector2(8,-4),Vector2(-8,4),Vector2(-4,8),Vector2(-8,4),Vector2(9,4)],
	[Vector2(-8,3),Vector2(-8,9),Vector2(8,9),Vector2(8,3),Vector2(0,5),Vector2(-5,0),Vector2(0,5),Vector2(0,-9),Vector2(0,5),Vector2(5,0)],
	[Vector2(0,-10),Vector2(7,0),Vector2(0,10),Vector2(-7,0),Vector2(0,-10),Vector2(0,4)],
	[Vector2(-4,-8),Vector2(0,-4),Vector2(4,-8),Vector2(10,-4),Vector2(6,1),Vector2(5,0),Vector2(5,8),Vector2(-5,8),Vector2(-5,0),Vector2(-6,1),Vector2(-10,-4),Vector2(-4,-8)],
	[Vector2(-7,-3),Vector2(7,-3),Vector2(9,8),Vector2(-9,8),Vector2(-7,-3),Vector2(-4,-3),Vector2(-3,-8),Vector2(3,-8),Vector2(4,-3)],
	[Vector2(-7,-9),Vector2(1,-6),Vector2(5,0),Vector2(1,6),Vector2(-7,9),Vector2(-7,-9),Vector2(-7,0),Vector2(10,0),Vector2(6,-4),Vector2(10,0),Vector2(6,4)],
	[Vector2(0,-10),Vector2(3,-3),Vector2(10,0),Vector2(3,3),Vector2(0,10),Vector2(-3,3),Vector2(-10,0),Vector2(-3,-3),Vector2(0,-10)]
]
var strokes:Array[PackedVector2Array]=[]

func _ready():
	for path in GLYPHS:strokes.append(PackedVector2Array(path))

func glyph(index:int,at:Vector2,tint:Color,zoom:=1.0):
	draw_set_transform(at,0,Vector2.ONE*zoom)
	draw_polyline(strokes[index],tint,1.7,true)
	draw_set_transform(Vector2.ZERO)

func frame(bounds:Rect2):
	draw_rect(bounds,DARK)
	draw_rect(bounds,BRONZE,false,1)
	draw_rect(Rect2(bounds.position,Vector2(42,2)),GOLD)
	draw_rect(Rect2(bounds.end-Vector2(42,2),Vector2(42,2)),GOLD)
func label(x:float,y:float,value:String,px:=16,color:=PAPER):
	var font:=ThemeDB.fallback_font
	draw_string(font,Vector2(x+1,y+2),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("11121b"))
	draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw():
	var b:PackedByteArray=game.net.header
	var pointer:=get_local_mouse_position() if Input.mouse_mode==Input.MOUSE_MODE_VISIBLE else Vector2(-1,-1)
	label(780,32,"F6    3D   %d%%"%[65,80,100][game.quality],14,JADE)
	if b.is_empty() or b[12]==0:
		draw_rect(Rect2(0,0,432,720),DARK)
		draw_rect(Rect2(430,0,2,720),GOLD)
		glyph(9,Vector2(59,62),GOLD,1.15)
		label(84,68,"B A T T L E    R O Y A L E",14,GOLD)
		draw_rect(Rect2(302,61,92,1),BRONZE)
		label(45,125,"Bacia dos Sinos",42)
		label(48,171,"ESCOLHA SUA CLASSE",15,JADE)
		for i in range(1,6):
			var y:=193+(i-1)*65
			var active:bool=i==game.role
			var card:=Rect2(36,y,358,61)
			var hot:=card.has_point(pointer)
			draw_rect(card,Color("40332a") if active else Color("244044") if hot else Color("17232e"))
			if active or hot:
				draw_rect(card,GOLD if active else JADE,false,1)
				draw_rect(Rect2(36,y,3,61),GOLD if active else JADE)
			var badge:=Vector2(67,y+30)
			draw_circle(badge,21,Color("0f1922"))
			draw_arc(badge,21,0,TAU,24,BRONZE if active else Color("36575e"),1,true)
			glyph([1,5,8,0,9][i-1],badge,GOLD if active else JADE,1.26)
			label(370,y+24,str(i),13,GOLD if active else Color("98b1b8"))
			label(99,y+26,game.NAMES[i],21,GOLD if active else PAPER)
			label(99,y+48,["","Espada e escudo pesado","Discos orbitais e cura","Arco de tensão e besta","Cimitarras e adagas","Fogo e campo de gelo"][i],14,Color("dbcdbb"))
		var selected:int=game.mode if b.is_empty() or b[8]==1 else b[15]>>6
		for i in 3:
			var x:=36+i*121
			var mode_box:=Rect2(x,520,116,42)
			draw_rect(mode_box,Color("295258") if i==selected or mode_box.has_point(pointer) else Color("212b38"))
			if i==selected:draw_rect(Rect2(x,560,116,2),GOLD)
			label(x+28,547,["Squad","Solo","Duo"][i],17,GOLD if i==selected else PAPER)
		var play:=Rect2(36,576,358,51)
		draw_rect(play,Color("285457") if game.ready_to_play or b.is_empty() else Color("a25c21") if play.has_point(pointer) else Color("80431c"))
		draw_rect(play,GOLD,false,1.5)
		for x in [57,372]:glyph(9,Vector2(x,602),GOLD,0.72)
		var action:="PRONTO • AGUARDANDO" if game.ready_to_play else "BUSCAR PARTIDA"
		draw_string(ThemeDB.fallback_font,Vector2(71,608),action,HORIZONTAL_ALIGNMENT_CENTER,288,18,PAPER)
		frame(Rect2(492,608,400,76))
		glyph(2,Vector2(520,646),GOLD,1.25)
		label(547,638,"Q   /   "+["","Impacto","Cura","Rajada","Corte","Gelo"][game.role],17,GOLD)
		label(547,663,["","Golpe pesado com a espada","Restaura vida de aliados próximos","Dispara uma flecha veloz","Ataca com alcance estendido","Desacelera inimigos na área"][game.role],15)
		frame(Rect2(948,56,312,390))
		label(966,94,game.guest,21,GOLD)
		draw_string(ThemeDB.fallback_font,Vector2(1145,94),"%d pts"%game.rating,HORIZONTAL_ALIGNMENT_RIGHT,98,15,JADE)
		label(966,132,"Líder escolhe o modo" if b.is_empty() or b[8]!=1 else "Você lidera a sala",15,JADE)
		var team_box:=Rect2(964,158,282,42)
		draw_rect(team_box,Color("305356") if selected!=1 and team_box.has_point(pointer) else Color("263846"))
		label(977,185,"Solo" if selected==1 else "Equipe   /   "+("Automática" if game.squad==0 else str(game.squad))+"      ›",17)
		if not b.is_empty():
			var row:=0
			for id in game.net.state:
				var ally:Dictionary=game.net.state[id]
				if ally.team!=game.net.state[b[8]].team:continue
				label(971,236+row*35,("Você" if id==b[8] else "P%d"%id)+"   "+game.NAMES[ally.role],16)
				label(1155,236+row*35,"Pronto" if ally.flags&16 else "Seleção",14,JADE)
				row+=1
			label(970,424,"Equipe confirmada   %02d"%game.net.state[b[8]].team,15,GOLD)
		label(48,653,"L    "+("Online   →   Jogar local" if game.remote else "Local   →   Jogar online"),15)
		label(48,686,"Aguardando vaga no servidor…" if b.is_empty() or Time.get_ticks_msec()-game.net.last_received>2000 else (("Início em %ds  •  Esc cancela"%b[27] if b[27] else "Aguardando grupo") if game.ready_to_play else ("ONLINE    /    VPS" if game.remote else "PARTIDA LOCAL    /    BOTS")),14,JADE)
		return
	var me:Dictionary=game.net.state[b[8]]
	frame(Rect2(22,20,295,103))
	label(36,47,"%s   /   Squad %d"%[game.NAMES[me.role],me.team],18,GOLD)
	for i in 3:
		var val:int=[me.hp,me.stamina,me.mana][i]
		draw_rect(Rect2(36,59+18*i,220,10),Color("36353e"))
		draw_rect(Rect2(36,59+18*i,2.2*val,10),[RED,JADE,Color("819df5")][i])
		label(268,69+18*i,str(val),13)
	frame(Rect2(950,20,308,89))
	label(968,48,"Zona  %.1f m     /     %d abates"%[b.decode_u16(16)*0.01,b[26]],18)
	label(968,76,"%d moedas    ·    Arma %d   %s"%[b.decode_u16(18),b[20],"Elo" if b[23] else ""],15,GOLD)
	label(968,98,"Bolsa   "+(game.NAMES[b[21]]+" "+str(b[22]) if b[21] else "vazia"),14,JADE)
	for id in game.actors:
		var unit=game.actors[id]
		if id==b[14] or not unit.visible:continue
		var p:Dictionary=game.net.state[id]
		var top:Vector3=unit.position+Vector3.UP*2.2
		if game.cam.is_position_behind(top):continue
		var point:Vector2=game.cam.unproject_position(top)
		if p.team==me.team:
			draw_circle(point,4,JADE)
		elif unit.position.distance_to(game.net.pos)<22:
			draw_rect(Rect2(point-Vector2(18,0),Vector2(36,4)),DARK)
			draw_rect(Rect2(point-Vector2(18,0),Vector2(0.36*p.hp,4)),RED)
	var center:=Vector2(640,360)
	if me.life==0:
		center=game.cam.unproject_position(game.net.pos+Vector3.UP*1.3-game.cam.basis.z*15)
		draw_arc(center,8+0.3*b[25],0,TAU,30,RED if b[27] else PAPER,2,true)
		draw_circle(center,2,PAPER)
	if me.flags&8:draw_rect(Rect2(0,0,1280,720),Color(1,0.2,0.1,0.12))
	if b[12]==2:
		label(490,306,"VITÓRIA" if b[13]==me.team else ("EMPATE" if not b[13] else "FIM DE PARTIDA"),38,GOLD)
		label(494,340,"Retornando à seleção de classes…",18)
	elif me.life==1:label(470,270,"Capturado   ·   %d s"%ceili(b.decode_u16(28)/30.0),28,GOLD)
	elif me.life==2:label(416,270,"Espectador   ·   V para trocar de aliado",22)
	elif b[31]:label(540,240,"Guarda rompida",20,RED)
	elif Vector2(game.net.pos.x,game.net.pos.z).length()>b.decode_u16(16)/100.0:label(526,216,"Volte ao centro da zona",20,RED)
	if game.hint!="":label(408,566,game.hint,20,GOLD)
	if b[24]:draw_rect(Rect2(500,590,b[24]*3,8),JADE)
	var origin:=Vector2(1160,605)
	draw_circle(origin,97,DARK)
	draw_circle(origin,89,Color("203d40"))
	draw_arc(origin,5.25,0,TAU,18,GOLD,2,true)
	if me.life==0 and b[28]>0:
		label(507,58,"Sino da ponte   /   %ds"%b[28],17,GOLD)
		if b[28]<=12:label(435,85,"Domine o centro   •   +15 vida e +10 moedas por aliado",15,PAPER)
	draw_arc(origin,89,0,TAU,64,GOLD,1.5,true)
	var radius:=b.decode_u16(16)*0.01
	var next:=maxf(0.0,(ceilf(radius/10.0)-1)*10)
	if next>0:draw_arc(origin,next*1.75,0,TAU,64,JADE,1.4,true)
	if me.life==0 and radius>0:
		draw_rect(Rect2(1050,468,215,32),DARK)
		label(1061,490,("Fecha em %ds"%b[29] if b[29] else "Fechando")+"   ›   %dm"%int(next),15,JADE if b[29]>10 else GOLD)
	for block in game.world.blocks:
		var p:Vector3=block.get_center()
		var at:=origin+Vector2(p.x,p.z)*1.75
		if block.size.x==1:draw_circle(at,3,Color("44826a"))
		else:draw_rect(Rect2(at-Vector2(block.size.x,block.size.z)*0.875,Vector2(block.size.x,block.size.z)*1.75),Color("af977b"))
	draw_arc(origin,b.decode_u16(16)*0.0175,0,TAU,64,RED,1.5,true)
	for id in game.net.state:
		var ally:Dictionary=game.net.state[id]
		if ally.team==me.team and ally.life==0:
			var at:=origin+Vector2(ally.pos.x,ally.pos.z).limit_length(49)*1.75
			draw_circle(at,4,GOLD if id==b[8] else JADE)
			if id==b[8]:draw_line(at,at+Vector2.UP.rotated(-game.yaw)*13,PAPER,2)
	label(1154,517,"N",14,GOLD)
	frame(Rect2(325,609,630,104))
	var titles:=["Ataque","Guarda",["","Impacto","Cura","Rajada","Corte","Gelo"][me.role],"Trocar","Coleta","Ritual","Equipar","Loja"]
	for i in 8:
		var x:=337+i*76
		var active:bool=(i==0 and me.flags&32) or (i==1 and me.flags&1)
		var tint:=GOLD if i<2 else JADE
		if i==2 and (me.flags&32 or (me.role in [1,3,4] and me.stamina<25)):tint=Color("839196")
		var slot:=Rect2(x,619,69,62)
		draw_rect(slot,Color("68432f") if active else Color("295258") if slot.has_point(pointer) else Color("172833"))
		draw_rect(slot,tint,false,1)
		draw_rect(Rect2(x+2,659,65,20),Color("0c141d"))
		glyph(i,Vector2(x+18,639),tint,1.15)
		label(x+34,644,["M1","M2","Q","TAB","E","R","F","C/B"][i],14,PAPER)
		label(x+9,674,titles[i],13)
	for i in 3:
		draw_rect(Rect2(338,692+i*5,600,4),Color("303949"))
		draw_rect(Rect2(338,692+i*5,6*[me.hp,me.stamina,me.mana][i],4),[RED,JADE,Color("819df5")][i])
	label(24,661,"Shift  Correr    Espaço  Pular",14)
	label(24,680,"G  Descartar    Y  Chat",14)
	label(24,695,"%d FPS"%Engine.get_frames_per_second(),14,GOLD)
	if Time.get_ticks_msec()-game.net.last_received>1500:label(460,164,"Servidor sem resposta",20,RED)
