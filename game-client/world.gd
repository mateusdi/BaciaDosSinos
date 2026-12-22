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

func tiled_roof(base:Vector3,radius:float):
	var gilt:=Color("efb351")
	for i in 4:
		var frame:=Basis(Vector3.UP,i*PI/2)
		var peak:=base+Vector3.UP*radius*0.56
		for k in 6:
			var u:=k/3.0-1.0
			var v:=(k+1)/3.0-1.0
			var a:=base+frame*Vector3(u,u*u*0.19,1)*radius
			var b:=base+frame*Vector3(v,v*v*0.19,1)*radius
			stone.tri(a,b,peak,Color("123f44") if k%2 else Color("19535b"))
			stone.rod(a,b,radius*0.029,radius*0.029,gilt,4)
			if k==0:
				stone.rod(a,peak,radius*0.042,radius*0.022,gilt,4)
				stone.rod(a,a+frame*Vector3(-0.12,0.21,0.12)*radius,radius*0.055,0.01,gilt,4)
				var lamp:=a-Vector3.UP*radius*0.18
				stone.rod(a,lamp,0.036,0.036,Color("6f3026"),4)
				stone.rod(lamp,lamp-Vector3.UP*0.53,0.19,0.24,Color("ff542b"),6)
				stone.rod(lamp-Vector3.UP*0.53,lamp-Vector3.UP*0.81,0.18,0.025,gilt,5)

func terrace(x:float,z:float)->Color:
	var grass:=smoothstep(5.0,16.0,absf(x)+2.4*sin(z*0.31)+1.8*cos(x*0.58))
	var ground:=Color("967456").lerp(Color("486348"),grass)
	return ground.darkened(0.09+0.06*sin(x*0.58+z*0.26)+0.03*cos(z*0.79))

func valley():
	# Continuous vertex color across shared edges; no ground textures or extra passes.
	for i in range(-13,13):
		for j in range(-13,13):
			var a:=Vector3(i*4,0,j*4)
			var b:=a+Vector3.RIGHT*4
			var c:=a+Vector3.BACK*4
			var d:=b+Vector3.BACK*4
			stone.surface.set_normal(Vector3.UP)
			for p in [a,b,c,c,b,d]:
				stone.surface.set_color(terrace(p.x,p.z))
				stone.surface.add_vertex(p)
	for i in 5:
		var angle:=TAU*(i+0.12)/5
		var summit:=Vector3(sin(angle)*79,24+6*(i%3),cos(angle)*79)
		stone.rod(summit-Vector3.UP*43,summit,14,5,Color("28374c"),8)
		for level in 3:
			var center:=summit+Vector3.UP*level*3.8
			stone.rod(center,center+Vector3.UP*3.8,3.8-level*0.7,3.5-level*0.7,Color("893731"),8)
			tiled_roof(center+Vector3.UP*3.8,6.4-level)
		stone.rod(summit+Vector3.UP*12,summit+Vector3.UP*19,0.56,0.01,Color("f6b753"),5)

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
	tiled_roof(base+Vector3.UP*6.5,5.5)
	stone.rod(base+Vector3.UP*7.0,base+Vector3.UP*9.8,2.9,2.1,copper,8)
	tiled_roof(base+Vector3.UP*9.8,3.6)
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
	mat.sky_top_color=Color("163557")
	mat.sky_horizon_color=Color("ffc68a")
	mat.sun_angle_max=9.0
	mat.sun_curve=0.12
	mat.ground_horizon_color=Color("ffb77b")
	mat.ground_bottom_color=Color("51303e")
	sky.sky_material=mat
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("aaccef")
	env.ambient_light_energy=0.58
	env.fog_enabled=true
	env.fog_light_color=Color("b5a2a4")
	env.fog_density=0.007
	env.fog_sun_scatter=0.34
	var environment:=WorldEnvironment.new()
	environment.environment=env
	add_child(environment)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-32,143,0)
	sun.light_color=Color("ffdea1")
	sun.light_energy=1.5
	sun.shadow_enabled=false
	sun.directional_shadow_max_distance=38
	add_child(sun)
	valley()
	var rng:=RandomNumberGenerator.new()
	rng.seed=41
	var scenery=Sculpt.new()
	for i in 110:
		var a:=TAU*i/110
		var p:=Vector3(sin(a),0,cos(a))*rng.randf_range(72,98)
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
			var grove:=Sculpt.new()
			var crown:=rng.randf_range(3.7,5.6)
			grove.rod(Vector3.DOWN*2,Vector3.UP*crown,0.58,0.19,Color("493337"))
			for k in 6:
				var axis:=Vector3.RIGHT.rotated(Vector3.UP,k*TAU/6+rng.randf()*0.4)
				var end:=axis*rng.randf_range(1.0,2.2)+Vector3.UP*(crown-1.4+k*0.35)
				grove.rod(Vector3.UP*0.35,axis*1.22-Vector3.UP*1.96,0.28,0.05,Color("553935"),5)
				grove.rod(Vector3.UP*1.63,end,0.17,0.07,Color("50353a"),5)
				var leaves:=Color("17504a").lightened(k*0.036)
				grove.rod(end-Vector3.UP*0.64,end,0.27,1.96,leaves.darkened(0.28),7)
				grove.rod(end,end+Vector3.UP*1.55,1.96,0.24,leaves,7)
				for j in 3:
					var base:=axis*(0.75+j*0.37)-Vector3.UP*1.98
					var tip:=base+axis*0.74+Vector3.UP*rng.randf_range(0.29,0.97)
					var mid:=(tip+base)*0.5+Vector3.UP*0.23
					for signum in [-1,1]:
						grove.tri(base,mid+axis.cross(Vector3.UP)*signum*0.24,tip,leaves)
			var tree:=grove.finish(self,p)
			tree.visibility_range_end=48
			tree.visibility_range_end_margin=3
		else:
			box(p,size,Color("a57051"))
			for k in [0.12,0.88,1.0]:
				box(p+Vector3.UP*size.y*(k-0.5),Vector3(size.x+0.24,0.23,size.z+0.24),Color("54414a"))
			if size.y>=6:
				box(p+Vector3(0,0,size.z*0.51),Vector3(1.12,4,0.05),Color("8a2933"))
				box(p+Vector3(0,0.6,size.z*0.52),Vector3(0.6,0.6,0.05),Color("f2b655"),Basis(Vector3.BACK,PI/4))
			if size.y==6:
				var guardian:=preload("res://guardiao.glb").instantiate() as Node3D
				add_child(guardian)
				guardian.position=p+Vector3.UP*3
				guardian.scale=Vector3.ONE*2.6
				guardian.rotation.y=PI if p.z>0 else 0.0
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
		# Broken aureole and a recessed eight-point seal, sharing the scenery mesh.
		for i in 24:
			var a:=TAU*i/24
			var b:=TAU*(i+1)/24
			var u:=Vector3(cos(a),0,sin(a))
			var v:=Vector3(cos(b),0,sin(b))
			var foot:=p+Vector3.UP*0.324
			scenery.rod(foot+u*0.98,foot+v*0.98,0.024,0.024,Color("543342"),4)
			if i%3==0:
				scenery.tri(foot+u*0.92,foot+v*0.49,foot+u.rotated(Vector3.UP,PI/12)*0.49,Color("543342"))
			if i%6!=0:
				var pivot:=p+Vector3.UP*1.13
				var left:=pivot+Vector3(0,sin(a),cos(a))*0.76
				var right:=pivot+Vector3(0,sin(b),cos(b))*0.76
				scenery.rod(left,right,0.053,0.053,Color("e2a158"),5)
				if i%3==0:
					scenery.rod(left,pivot+(left-pivot)*1.24,0.073,0.006,color,5)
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
