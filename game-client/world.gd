extends Node3D
const Sculpt=preload("res://sculpt.gd")
var blocks:Array[AABB]=[]
var circle:Node3D
var stone=Sculpt.new()

# Static masonry shares a single vertex-colored surface.
func box(p:Vector3,size:Vector3,col:Color,rotation_basis:=Basis.IDENTITY):
	var h:=size*0.5
	for axis in 3:
		var u:=rotation_basis[(axis+1)%3]*h[(axis+1)%3]
		var v:=rotation_basis[(axis+2)%3]*h[(axis+2)%3]
		for signum in [-1,1]:
			var center:Vector3=p+rotation_basis[axis]*h[axis]*signum
			var side:Vector3=u*signum
			stone.tri(center-side-v,center-side+v,center+side+v,col)
			stone.tri(center-side-v,center+side+v,center+side-v,col)

func bell_tower():
	var base:=Vector3(0,18,-40)
	var copper:=Color("26716c")
	var bronze:=Color("e79c45")
	var stonework:=Color("76443a")
	for corner in [Vector3(-3,0,3),Vector3(3,0,3),Vector3(-3,0,-3),Vector3(3,0,-3)]:
		var foot:Vector3=base+corner
		stone.rod(foot,foot+Vector3.UP*6,0.64,0.43,stonework,8)
		for h in [0.24,5.55]:
			box(foot+Vector3.UP*h,Vector3(1.35,0.45,1.35),bronze)
	for i in 4:
		var facing:=Basis(Vector3.UP,i*PI/2)
		var origin:=base+facing.z*3
		for j in 11:
			var t:float=(j+0.5)*PI/11
			var pivot:=origin+facing.x*cos(t)*2.98+Vector3.UP*(2.9+sin(t)*2.98)
			box(pivot,Vector3(0.82,0.89,0.8),bronze if j==5 else stonework,facing*Basis(Vector3.BACK,t))
		for j in 6:
			var stripe:=base+facing.z*3.52-Vector3.UP*(1+j*2.8)
			box(stripe,Vector3(7.1,0.14,0.09),stonework,facing)
	stone.rod(base+Vector3.UP*1.55,base+Vector3.UP*5.0,1.72,0.66,bronze,12)
	stone.rod(base+Vector3.UP*1.43,base+Vector3.UP*1.9,1.9,1.6,Color("ffcc79"),12)
	stone.rod(base+Vector3.UP*0.89,base+Vector3.UP*5.9,0.26,0.16,stonework)
	box(base+Vector3.UP*6.24,Vector3(8.5,0.55,8.5),stonework)
	stone.rod(base+Vector3.UP*6.5,base+Vector3.UP*11.6,6.1,0.39,copper,8)
	stone.rod(base+Vector3.UP*11.5,base+Vector3.UP*13.3,0.51,0.02,bronze,6)

func paving(rng:RandomNumberGenerator):
	for row in range(-34,35):
		for column in range(-2,3):
			var x:=column*1.08+0.21*(row%2)
			var z:=float(row)
			if absf(z)<15 and z < -5:continue
			var p:=Vector3(x,0,z)
			p.y=floor_at(p)+0.014
			var tint:=Color("ab805c").darkened(rng.randf_range(0.02,0.24))
			if z>=6 and z<=14:continue
			if absf(z)>14 and rng.randf()<0.23:continue
			box(p,Vector3(1.048,0.025,0.964),tint)
	for signum in [-1,1]:
		for j in 12:
			box(Vector3(signum*2.87,1.96,j-5.5),Vector3(0.24,0.15,0.95),Color("755449"))
		for j in 8:
			var center:=Vector3(signum*3.012,0.99,-5.25+1.5*j)
			box(center,Vector3(0.035,1.9,1.45),Color("704441").lightened(0.03*(j%2)))
	for j in 24:
		var t:=TAU*j/24
		var radial:=Vector3(cos(t),0,sin(t))
		box(radial*1.75+Vector3.UP*2.039,Vector3(0.12,0.012,0.43),Color("e9b367"),Basis(Vector3.UP,-t))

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
	var file:=FileAccess.open("res://map.txt",FileAccess.READ)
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
				box(p+Vector3(0,0.6,size.z*0.52),Vector3(0.6,0.6,0.05),Color("f2b655"),Basis(Vector3.BACK,PI/4))
			if size.y>10:
				bell_tower()
	box(Vector3.UP,Vector3(6,2,12),Color("916d55"))
	for i in 16:
		var h:float=(16-i)*0.125
		box(Vector3(0,h/2,-6.25-i*0.5),Vector3(6,h,0.5),Color("ab896a"))
	box(Vector3(0,0.878,10),Vector3(6,0.25,sqrt(68.0)),Color("b08b68"),Basis(Vector3.RIGHT,atan(0.25)))
	for s in [-1,1]:
		var p:=Vector3(s*5,0,0)
		var color:=Color("ffc755") if s<0 else Color("45fce2")
		scenery.rod(p,p+Vector3.UP*0.25,1.3,1.1,Color("473748"))
		scenery.rod(p+Vector3.UP*0.25,p+Vector3.UP*0.3,1.11,1.11,color)
		scenery.rod(p+Vector3.UP*0.68,p+Vector3.UP*1.13,0.01,0.31,color,5)
		scenery.rod(p+Vector3.UP*1.13,p+Vector3.UP*1.58,0.31,0.01,color,5)
	paving(rng)
	stone.finish(self)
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

func camera_limit(start:Vector3,end:Vector3)->Vector3:
	var result:=end
	for b in blocks:
		var hit=b.grow(0.21).intersects_segment(start,result)
		if hit!=null:result=hit
	result.y=maxf(result.y,floor_at(result)+0.3)
	return result
