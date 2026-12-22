extends Node3D
const Sculpt=preload("res://sculpt.gd")
var blocks:Array[AABB]=[]
var circle:Node3D

func box(p:Vector3,size:Vector3,col:Color)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=size
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=col
	mesh.material=mat
	node.mesh=mesh
	add_child(node)
	node.position=p
	return node

func _ready():
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	var sky:=Sky.new()
	var mat:=ProceduralSkyMaterial.new()
	mat.sky_top_color=Color("224561")
	mat.sky_horizon_color=Color("ffb77b")
	mat.ground_horizon_color=Color("ffb77b")
	mat.ground_bottom_color=Color("51303e")
	sky.sky_material=mat
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("bbc2ed")
	env.ambient_light_energy=0.68
	env.fog_enabled=true
	env.fog_light_color=Color("e19d7b")
	env.fog_density=0.009
	var environment:=WorldEnvironment.new()
	environment.environment=env
	add_child(environment)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-32,143,0)
	sun.light_color=Color("ffdea1")
	sun.light_energy=1.5
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=38
	add_child(sun)
	box(Vector3(0,-0.12,0),Vector3(104,0.24,104),Color("796346"))
	var rng:=RandomNumberGenerator.new()
	rng.seed=41
	var scenery=Sculpt.new()
	for i in 110:
		var a:=TAU*i/110
		var p:=Vector3(sin(a),0,cos(a))*rng.randf_range(55,88)
		scenery.rod(p-Vector3.UP*5,p+Vector3.UP*rng.randf_range(7,34),rng.randf_range(6,19),1,Color("384456"),7)
	for i in 2300:
		var p:=Vector3(rng.randf_range(-48,48),0.006,rng.randf_range(-48,48))
		var color:=Color("465446") if absf(p.x)>12 else Color("ae855e")
		scenery.tri(p,p+Vector3.RIGHT*rng.randf_range(0.12,1.1),p+Vector3.FORWARD*rng.randf_range(0.15,1.3),color.darkened(rng.randf()*0.18))
		if absf(p.x)>12:
			scenery.tri(p,p+Vector3.RIGHT*0.22,p+Vector3(0.18,rng.randf_range(0.11,0.46),0),color)
	var file:=FileAccess.open("res://map.csv",FileAccess.READ)
	while not file.eof_reached():
		var row:=file.get_csv_line()
		if row.size()!=6:continue
		var p:=Vector3(float(row[0]),float(row[1]),float(row[2]))
		var size:=Vector3(float(row[3]),float(row[4]),float(row[5]))
		blocks.append(AABB(p-size*0.5,size))
		if size.x==1:
			scenery.rod(p-Vector3.UP*2,p+Vector3.UP*3,0.65,0.31,Color("463333"))
			for k in 3:
				scenery.rod(p+Vector3.UP*(1+k),p+Vector3.UP*(5+k),2.7-k*0.52,0.05,Color("164347").lightened(k*0.033),8)
		else:
			box(p,size,Color("a57051"))
			for k in [0.12,0.88,1.0]:
				box(p+Vector3.UP*size.y*(k-0.5),Vector3(size.x+0.24,0.23,size.z+0.24),Color("54414a"))
			if size.y>=6:
				box(p+Vector3(0,0,size.z*0.51),Vector3(1.12,4,0.05),Color("8a2933"))
				box(p+Vector3(0,0.6,size.z*0.52),Vector3(0.6,0.6,0.05),Color("f2b655")).rotation.z=PI/4
			if size.y>10:
				scenery.rod(Vector3(0,18,-40),Vector3(0,27,-40),5,0.1,Color("28494b"),4)
	box(Vector3.UP,Vector3(6,2,12),Color("916d55"))
	for i in 16:
		var h:float=(16-i)*0.125
		box(Vector3(0,h/2,-6.25-i*0.5),Vector3(6,h,0.5),Color("ab896a"))
	box(Vector3(0,0.878,10),Vector3(6,0.25,sqrt(68.0)),Color("b08b68")).rotation.x=atan(0.25)
	for s in [-1,1]:
		var p:=Vector3(s*5,0,0)
		var color:=Color("ffc755") if s<0 else Color("45fce2")
		scenery.rod(p,p+Vector3.UP*0.25,1.3,1.1,Color("473748"))
		scenery.rod(p+Vector3.UP*0.25,p+Vector3.UP*0.3,1.11,1.11,color)
		scenery.rod(p+Vector3.UP*0.68,p+Vector3.UP*1.13,0.01,0.31,color,5)
		scenery.rod(p+Vector3.UP*1.13,p+Vector3.UP*1.58,0.31,0.01,color,5)
	scenery.finish(self)
	var ring=Sculpt.new()
	for i in 96:
		var a:=TAU*i/96
		var b:=TAU*(i+1)/96
		var p:=Vector3(sin(a),0.06,cos(a))
		var q:=Vector3(sin(b),0.06,cos(b))
		ring.rod(p,q,0.004,0.004,Color("fe5831"),4)
		ring.rod(p,p+Vector3.UP*2,0.001,0.0001,Color("ffae54"),4)
	circle=ring.finish(self)

func floor_at(p:Vector3)->float:
	if absf(p.x)>3:return 0
	var z:=absf(p.z)
	if z<=6:return 2
	if z>=14:return 0
	return floorf((14-z)*2)/8 if p.z<0 else (14-z)/4

func predict(pos:Vector3,vel:Vector3,cmd:Dictionary)->Array:
	var grounded:=pos.y<=floor_at(pos)+0.001
	if grounded and cmd.jump:vel.y=7
	vel.y-=0.6
	var origin:=pos
	var offset:Vector3=cmd.motion/30.0
	for part in [Vector3(offset.x,0,0),Vector3(0,0,offset.z)]:
		var next:Vector3=(pos+part).clamp(Vector3(-48,0,-48),Vector3(48,60,48))
		if floor_at(next)>pos.y+0.26:continue
		var valid:=true
		for b in blocks:
			if b.intersects(AABB(next-Vector3(0.38,0,0.38),Vector3(0.76,1.8,0.76))):
				valid=false
				break
		if valid:pos=next
	pos.y+=vel.y/30
	if pos.y<=floor_at(pos) or (grounded and not cmd.jump and pos.y-floor_at(pos)<0.26):
		pos.y=floor_at(pos)
		vel.y=0
	vel.x=(pos.x-origin.x)*30
	vel.z=(pos.z-origin.z)*30
	return [pos,vel]

func camera_limit(start:Vector3,end:Vector3)->Vector3:
	var result:=end
	for b in blocks:
		var hit=b.grow(0.21).intersects_segment(start,result)
		if hit!=null:result=hit
	result.y=maxf(result.y,floor_at(result)+0.3)
	return result
