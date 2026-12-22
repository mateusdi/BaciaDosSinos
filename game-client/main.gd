extends Node3D
const Hero=preload("res://hero.gd")
const World=preload("res://world.gd")
const Net=preload("res://net.gd")
const Hud=preload("res://hud.gd")
const NAMES=["Moedas","Selvagem","Curandeira","Atirador","Assassino","Mago"]
const KEYS={KEY_SPACE:1,KEY_Q:8,KEY_TAB:16,KEY_E:32,KEY_B:64,KEY_R:128,KEY_F:256,KEY_G:512,KEY_SHIFT:1024,KEY_V:4096}
var comms:=preload("res://comms.gd").new()
var mode:=0
var net:=Net.new()
var world:=World.new()
var cam:=Camera3D.new()
var hud:=Hud.new()
var actors:Dictionary={}
var pools:Array[MeshInstance3D]=[]
var role:=3
var yaw:=0.0
var pitch:=-0.08
var ready_to_play:=false
var locked:=false
var was_running:=false
var shop:=0
var target:=0
var nearest:=0
var hint:=""
var queued:=0
var pid:=-1
var test:=false
var shot_file:=""
var timer:=0.0
var captures:=0
var preview:Node3D
var first_frame:=true
var samples:=0
var local_port:=7000
var remote:=true

func _ready():
	add_child(world)
	add_child(cam)
	var layer:=CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	add_child(comms)
	comms.setup(layer)
	comms.net=net
	net.communication.connect(comms.receive)
	hud.game=self
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cam.current=true
	cam.fov=65
	var port:=7000
	var external:=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port=int(arg.get_slice("=",1))
			external=true
			remote=false
		if arg=="--test":
			test=true
			remote=false
		if arg=="--online":remote=true
		if arg.begins_with("--shot="):shot_file=arg.get_slice("=",1)
		if arg.begins_with("--role="):role=clampi(int(arg.get_slice("=",1)),1,5)
	local_port=port
	if not external and not remote:launch_local()
	net.connect_game(local_port,world.blocks,remote)
	select_role(role)

func launch_local():
	if pid<=0:
		var exe:=OS.get_executable_path().get_base_dir().path_join("game-server.exe" if OS.get_name()=="Windows" else "game-server")
		if FileAccess.file_exists(exe):
			local_port=randi_range(22000,42000)
			OS.set_environment("GAME_PORT",str(local_port))
			OS.set_environment("GAME_PROTOCOL","2")
			pid=OS.create_process(exe,[])


func _exit_tree():
	if pid>0 and OS.is_process_running(pid):OS.kill(pid)

func select_role(id:int):
	if preview:preview.queue_free()
	role=id
	preview=Hero.new()
	add_child(preview)
	preview.build(id)
	preview.position=Vector3(0,2,3)

func _input(event):
	if comms.line.visible:
		if event is InputEventKey and event.keycode==KEY_ESCAPE:comms.submit("")
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Y:
				comms.line.show()
				comms.line.grab_focus()
				get_viewport().set_input_as_handled()
				return
			KEY_M:comms.toggle_mic()
			KEY_F7,KEY_F8:comms.adjust(event.keycode)
			KEY_P:comms.nearby=not comms.nearby
			KEY_N:
				if not ready_to_play:mode=(mode+1)%3
	if event is InputEventMouseMotion and locked:
		yaw=wrapf(yaw-event.relative.x*0.0025,-PI,PI)
		pitch=clampf(pitch-event.relative.y*0.0022,-1.15,1.12)
	if event is InputEventMouseButton and event.pressed and ready_to_play:
		locked=true
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			if not locked:get_tree().quit()
			locked=false
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		if event.keycode==KEY_L:
			remote=not remote
			if not remote:launch_local()
			net=Net.new()
			comms.net=net
			net.communication.connect(comms.receive)
			net.connect_game(local_port,world.blocks,remote)
			ready_to_play=false
			locked=false
			preview.visible=true
			for unit in actors.values():unit.visible=false
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			return
		if not ready_to_play:
			if event.keycode>=KEY_1 and event.keycode<=KEY_5:select_role(event.keycode-KEY_0)
			if event.keycode==KEY_ENTER:start()
		elif event.keycode==KEY_C:shop=(shop+1)%3
		elif KEYS.has(event.keycode):queued|=KEYS[event.keycode]

func start():
	ready_to_play=true
	locked=true
	if not test:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _physics_process(_dt):
	var axes:=Vector2.ZERO
	var buttons:=2048 if ready_to_play else 0
	if locked and not comms.line.visible:
		axes=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
		for key in KEYS:
			if Input.is_key_pressed(key):buttons|=KEYS[key]
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):buttons|=2
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):buttons|=4
		buttons|=queued
	queued=0
	if test and ready_to_play:
		if timer<1.9:axes.y=-1
		if timer>1.0 and timer<1.12:buttons|=1
		if timer>1.4 and timer<2.1:buttons|=2
	buttons|=mode<<14
	if comms.nearby:buttons|=8192
	net.send(axes,yaw,pitch,buttons,role,target,shop if buttons&64 else nearest)

func sync():
	var b:=net.header
	var me:Dictionary=net.state[b[8]]
	if b[12]==2:
		ready_to_play=false
		locked=false
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if b[12]==0 and was_running:
		was_running=false
		yaw=0
		first_frame=true
	preview.visible=b[12]==0
	if b[12]==1:
		was_running=true
		if first_frame:
			yaw=atan2(me.pos.x,me.pos.z)
			first_frame=false
	for id in actors.keys():
		if not net.state.has(id) or net.state[id].role!=actors[id].role:
			actors[id].queue_free()
			actors.erase(id)
	target=0
	for id in net.state:
		var p:Dictionary=net.state[id]
		if p.team==me.team and p.life==2 and id!=b[8]:target=id
		if not actors.has(id):
			var unit:=Hero.new()
			add_child(unit)
			unit.build(p.role)
			unit.position=p.pos
			actors[id]=unit
		actors[id].visible=b[12]!=0 and p.life!=2 and (p.life!=1 or id==b[8])
	var radius:=maxf(0.01,b.decode_u16(16)*0.01)
	world.circle.scale=Vector3(radius,1,radius)
	var index:=0
	nearest=0
	var best:=2.5
	hint=""
	for item in net.loot:
		marker(index,item.pos+Vector3.UP*0.43,Color("ffd157") if item.kind==0 else Color("5fffd3"),0.17)
		index+=1
		var dist:=net.pos.distance_to(item.pos)
		if dist<best:
			best=dist
			nearest=item.id
			hint="E   Pegar   %s  ·  %d"%[NAMES[item.kind],item.tier]
	for fx in net.effects:
		marker(index,fx.pos,Color("66eaff") if fx.kind==9 else Color("ff944c"),4.0 if fx.kind>=8 else 0.14)
		index+=1
	for j in range(index,pools.size()):pools[j].visible=false
	if net.pos.distance_to(Vector3(-5,0,0))<2.5:hint="C   Escolher    B   Comprar   ·   %s   /   20 moedas"%["Elo","Cura","Melhoria"][shop]
	if net.pos.distance_to(Vector3(5,0,0))<2.5:hint="R   Ritual   ·   10 moedas" if target else "Altar   ·   Nenhum aliado disponível"

func marker(i:int,p:Vector3,c:Color,r:float):
	if i>=pools.size():
		var node:=MeshInstance3D.new()
		var mesh:=SphereMesh.new()
		mesh.radial_segments=8
		mesh.rings=4
		node.mesh=mesh
		node.material_override=StandardMaterial3D.new()
		node.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		pools.append(node)
		add_child(node)
	var n:=pools[i]
	n.visible=true
	n.position=p
	n.material_override.albedo_color=c
	n.scale=Vector3(2*r,0.03 if r>1 else r*2,2*r)

func _process(dt):
	timer+=dt
	if net.receive():
		samples+=1
		sync()
	if test and timer>0.55 and not was_running:start()
	if net.header.is_empty() or net.header[12]==0:
		preview.rotation.y=PI+0.43*sin(timer*0.72)
		preview.animate(dt,0,1 if role==1 else 0,0)
		cam.position=Vector3(-0.67,3.16,5.75)
		cam.rotation=Vector3(-0.067,0,0)
		cam.fov=51
	else:
		var b:=net.header
		net.smooth_error*=exp(-15*dt)
		for id in actors:
			var actor=actors[id]
			var p:Dictionary=net.state[id]
			var local:bool=id==b[8] and p.life==0
			var a:=1.0-exp(-17*dt)
			var dest:Vector3=net.pos+net.smooth_error if local else p.pos
			actor.position=actor.position.lerp(dest,1.0-exp(-45*dt) if local else a)
			if actor.position.distance_to(dest)>3:actor.position=dest
			actor.rotation.y=yaw if local else lerp_angle(actor.rotation.y,p.yaw,a)
			actor.animate(dt,p.vel.slide(Vector3.UP).length(),p.flags,p.pitch,p.vel.y)
		var focus:Vector3=actors[b[14]].position+Vector3.UP*1.39
		cam.rotation=Vector3(pitch,yaw,0)
		cam.fov=lerpf(cam.fov,65.0,1-exp(-9*dt))
		cam.position=world.camera_limit(focus,focus+cam.basis*Vector3(0.63,0.48,3.25))
	hud.queue_redraw()
	if shot_file!="" and timer>0.45 and captures==0 and DisplayServer.get_name()!="headless":
		captures+=1
		get_viewport().get_texture().get_image().save_png(shot_file+".png")
	if shot_file!="" and timer>2.6 and captures==1:
		captures+=1
		get_viewport().get_texture().get_image().save_png(shot_file+"-play.png")
	if test and timer>4:
		print("smoke snapshots=",samples," actors=",actors.size()," position=",net.pos)
		get_tree().quit(0 if samples>=5 and was_running else 1)
