extends Control
var game
const GOLD=Color("ffcf79")
const PAPER=Color("fff1d6")
const DARK=Color("101620ed")
const JADE=Color("72e0cb")
const RED=Color("ff7a63")
func label(x:float,y:float,value:String,px:=16,color:=PAPER):
	var font:=ThemeDB.fallback_font
	draw_string(font,Vector2(x+1,y+2),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("11121b"))
	draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw():
	var b:PackedByteArray=game.net.header
	if b.is_empty() or b[12]==0:
		draw_rect(Rect2(0,0,432,720),DARK)
		draw_rect(Rect2(430,0,2,720),GOLD)
		label(48,69,"B A T T L E    R O Y A L E     /     T P S",14,GOLD)
		label(45,125,"Bacia dos Sinos",42)
		label(48,171,"ESCOLHA SUA CLASSE",15,JADE)
		for i in range(1,6):
			var y:=193+(i-1)*65
			var active:bool=i==game.role
			if active:
				draw_rect(Rect2(36,y,358,61),Color("393237"))
				draw_rect(Rect2(36,y,3,61),GOLD)
			label(52,y+32,"0%d"%i,16,GOLD if active else JADE)
			label(99,y+26,game.NAMES[i],21,GOLD if active else PAPER)
			label(99,y+48,["","Machado e escudo pesado","Discos orbitais e cura","Arco de tensão e besta","Espada de corrente e adagas","Fogo e campo de gelo"][i],14,Color("dbcdbb"))
		var selected:int=game.mode if b.is_empty() or b[8]==1 else b[15]>>6
		label(48,538,("N   " if b.is_empty() or b[8]==1 else "Sala   ")+["Squad","Solo","Duo"][selected],17,GOLD)
		label(48,570,"1 — 5    Escolher classe",16)
		label(48,611,"ENTER    Entrar na batalha",21,GOLD)
		label(48,653,"L    "+("Online   →   Jogar local" if game.remote else "Local   →   Jogar online"),15)
		label(48,686,"Conectando ao servidor…" if b.is_empty() else ("Aguardando grupo" if game.ready_to_play else ("ONLINE    /    VPS" if game.remote else "PARTIDA LOCAL    /    BOTS")),14,JADE)
		return
	var me:Dictionary=game.net.state[b[8]]
	draw_rect(Rect2(22,20,295,103),DARK)
	label(36,47,"%s   /   Squad %d"%[game.NAMES[me.role],me.team],18,GOLD)
	for i in 3:
		var val:int=[me.hp,me.stamina,me.mana][i]
		draw_rect(Rect2(36,59+18*i,220,10),Color("36353e"))
		draw_rect(Rect2(36,59+18*i,2.2*val,10),[RED,JADE,Color("819df5")][i])
		label(268,69+18*i,str(val),13)
	draw_rect(Rect2(950,20,308,89),DARK)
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
	elif game.net.pos.length()>b.decode_u16(16)/100.0:label(526,216,"Volte ao centro da zona",20,RED)
	if game.hint!="":label(408,566,game.hint,20,GOLD)
	if b[24]:draw_rect(Rect2(500,590,b[24]*3,8),JADE)
	draw_rect(Rect2(20,630,1240,68),DARK)
	label(40,656,"WASD  Mover     Shift  Correr     Espaço  Pular     Mouse 1  Atacar / soltar arco     Mouse 2  Guarda     Tab  Trocar arma     Q  Poder",16)
	label(40,683,"E  Coletar     F  Equipar     G  Descartar     C / B  Loja     R  Ritual     Esc  Soltar mouse / sair",15,JADE)
	label(1125,683,"%d FPS"%Engine.get_frames_per_second(),14,GOLD)
	if Time.get_ticks_msec()-game.net.last_received>1500:label(460,164,"Servidor sem resposta",20,RED)
