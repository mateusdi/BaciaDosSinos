extends Node3D
const Sculpt=preload("res://sculpt.gd")
const PALETTE=[0,0xa53926ff,0x258f87ff,0x397365ff,0x77344dff,0x484ba0ff]
const GOLD=Color("e5ac58")
const IRON=Color("495269")
const INK=Color("151626")
const BONE=Color("f6dfad")
const LEATHER=Color("623b32")
static var shared_material:StandardMaterial3D
var role:int
var body:Node3D
var arms:Array[Node3D]=[]
var legs:Array[Node3D]=[]
var disks:Array[Node3D]=[]
var shield:Node3D
var weapon:Node3D
var second:Node3D
var phase:=0.0
var run_blend:=0.0
var jump_blend:=0.0
var strike_time:=1.0
var in_recovery:=false
var guard_blend:=0.0
var landing:=0.0
var last_vertical:=0.0

func build(id:int):
	role=id
	var cloth:=Color.hex(PALETTE[id])
	var trim:=cloth.lightened(0.32)
	var m=Sculpt.new()
	# Tunic, gorget, layered sash and overlapping breastplate
	m.band(-0.23,0.32,0.30,0.19,cloth)
	m.band(-0.23,0.024,0.304,0.30,GOLD)
	m.band(0,0.41,0.19,0.302,INK)
	for i in 3:
		m.band(0.11+i*0.091,0.112,0.224+i*0.023,0.26+i*0.023,IRON if id==1 else cloth)
	m.band(0.38,0.11,0.304,0.17,LEATHER)
	m.band(0.44,0.08,0.195,0.19,trim)
	m.band(0.02,0.09,0.237,0.228,LEATHER)
	m.band(0.05,0.02,0.24,0.24,GOLD)
	for side in [-1,1]:
		m.rod(Vector3(0,0.23,-0.207),Vector3(side*0.24,0.41,-0.108),0.018,0.024,GOLD,5)
		m.rod(Vector3(side*0.19,0.43,0.15),Vector3(-side*0.17,0.09,0.17),0.032,0.03,LEATHER,5)
	# Hood, brow, mask and cheek guards
	m.band(0.515,0.24,0.128,0.172,INK,0.96,-0.016)
	m.band(0.66,0.145,0.185,0.127,IRON if id==1 else cloth,1.06)
	m.band(0.8,0.07,0.128,0.025,cloth,1.05)
	m.band(0.65,0.029,0.187,0.19,GOLD,1.05)
	m.band(0.485,0.098,0.133,0.159,cloth.darkened(0.25),1.09,-0.027)
	for side in [-1,1]:
		m.rod(Vector3(side*0.02,0.606,-0.179),Vector3(side*0.106,0.632,-0.147),0.014,0.008,Color("fff2b2"),5)
		m.rod(Vector3(side*0.14,0.66,-0.11),Vector3(side*0.129,0.49,-0.08),0.046,0.018,GOLD,5)
		m.rod(Vector3(side*0.025,0.65,-0.183),Vector3(side*0.13,0.68,-0.14),0.021,0.011,IRON,4)
		if id==1:
			var horn:=Vector3(side*0.27,0.77,0)
			m.rod(Vector3(side*0.13,0.70,0),horn,0.06,0.044,GOLD,6)
			m.rod(horn,Vector3(side*(0.32 if id==1 else 0.19),1.0,-0.02),0.044,0.002,BONE,6)
		elif id==2:
			for feather in 3:
				var tip:=Vector3(side*(0.33-feather*0.045),0.78+feather*0.105,0.12)
				m.rod(Vector3(side*0.14,0.65,0),tip,0.055,0.002,BONE if feather==1 else trim,5)
		elif id==4:
			var tail:=Vector3(side*0.42,0.1+side*0.15,0.68)
			m.tri(Vector3(0,0.48,0.14),Vector3(side*0.17,0.44,0.11),tail,trim)
			m.rod(Vector3(side*0.12,0.73,0.06),Vector3(side*0.22,0.8,0.31),0.051,0.002,INK,4)
		elif id==5:
			m.rod(Vector3(side*0.22,0.36,0),Vector3(side*0.34,0.66,0.16),0.088,0.008,GOLD,4)
	m.rod(Vector3(0,0.68,-0.19),Vector3(0,0.567,-0.201),0.033,0.008,GOLD,4)
	m.rod(Vector3(0,0.724,-0.158),Vector3(0,0.676,-0.202),0.014,0.033,trim,4)
	if id==1:
		m.band(0.504,0.071,0.143,0.173,IRON,1.16,-0.02)
	elif id==4:
		m.rod(Vector3(0,0.74,0.01),Vector3(0,0.927,0.238),0.159,0.003,cloth,7)
	if id==3:
		m.rod(Vector3(0.16,0.08,0.29),Vector3(-0.24,0.64,0.26),0.074,0.093,LEATHER,7)
		for i in 3:
			var arrow:=Vector3(-0.24,0.64,0.225+i*0.037)
			m.rod(arrow,arrow+Vector3(-0.125,0.168,0),0.012,0.012,BONE,4)
			m.rod(arrow+Vector3(-0.081,0.11,0),arrow+Vector3(-0.136,0.18,0),0.019,0.027,trim,4)
		for i in 3:
			m.rod(Vector3(0.12,0.72,0.06),Vector3(0.165,0.98-i*0.055,0.27+i*0.045),0.036,0.001,Color("dc7045"),5)
	if id==5:
		m.band(0.735,0.052,0.37,0.197,GOLD,0.91)
		m.rod(Vector3(0,0.758,0),Vector3(0,1.122,0.126),0.214,0.075,cloth,9)
		m.rod(Vector3(0,1.122,0.126),Vector3(0.08,1.18,0.34),0.078,0.001,trim,7)
		m.band(-0.79,0.72,0.365,0.215,cloth,0.85)
		m.band(-0.79,0.04,0.37,0.365,GOLD,0.85)
	# Split mantle, woven borders and sun insignia
	for side in [-1,1]:
		var a:=Vector3(0,0.44,0.208)
		var b:=Vector3(side*0.26,0.4,0.145)
		var c:=Vector3(side*0.34,-0.49,0.41)
		var e:=Vector3(side*0.018,-0.31,0.41)
		m.tri(a,b,c,cloth.darkened(0.28))
		m.tri(a,c,e,cloth.darkened(0.16))
		m.rod(b,c,0.012,0.008,GOLD,4)
		m.rod(c,e,0.01,0.01,GOLD,4)
	for i in 8:
		var t:=i*PI/4
		m.rod(Vector3(0,0.1,0.336),Vector3(0.14*cos(t),0.1+0.16*sin(t),0.336-0.041*sin(t)),0.023,0.004,GOLD,4)
	body=m.finish(self,Vector3.UP*0.96)
	for side in [-1,1]:
		var limb=Sculpt.new()
		limb.band(-0.74,0.74,0.079,0.113,INK)
		limb.band(-0.78,0.37,0.086,0.103,LEATHER)
		limb.band(-0.44,0.069,0.11,0.11,GOLD)
		limb.band(-0.83,0.14,0.106,0.091,INK,1.52,-0.05)
		for k in 3:
			limb.band(-0.69+k*0.075,0.056,0.091,0.095,IRON)
		legs.append(limb.finish(self,Vector3(side*0.134,0.84,0)))
		var arm=Sculpt.new()
		arm.band(-0.62,0.62,0.068,0.105,LEATHER,0.98)
		arm.band(-0.42,0.14,0.088,0.092,IRON,1.0)
		arm.band(-0.52,0.049,0.085,0.09,GOLD,1.0)
		arm.band(-0.685,0.141,0.06,0.08,INK,1.1)
		# Individual plated knuckles and thumb on the grip, batched into the arm.
		for finger in 4:
			var z:float=-0.048+finger*0.031
			arm.rod(Vector3(side*0.049,-0.604,z),Vector3(side*0.036,-0.679,z),0.017,0.013,IRON,5)
			arm.rod(Vector3(side*0.036,-0.679,z),Vector3(-side*0.029,-0.671,z),0.013,0.011,LEATHER,4)
		arm.rod(Vector3(-side*0.045,-0.574,0.014),Vector3(-side*0.054,-0.634,-0.057),0.027,0.02,GOLD,5)
		var w:=0.207 if id==1 else 0.146
		for k in 3:
			arm.band(-0.17+k*0.073,0.092,w-k*0.008,w-0.044,IRON if k!=1 else GOLD,1.0)
		arms.append(arm.finish(body,Vector3(side*0.32,0.39,0)))
	var plate=Sculpt.new()
	var r:=0.49 if id==1 else 0.33
	for j in 3:
		plate.rod(Vector3(0,0,-j*0.035),Vector3(0,0,-j*0.035-0.04),r*(1-j*0.11),r*(1-j*0.11),[GOLD,cloth,IRON][j],10,1.28)
	plate.rod(Vector3(0,0,-0.12),Vector3(0,0,-0.25),0.155,0.01,GOLD,6)
	for i in 10:
		var angle:=i*TAU/10
		var point:=Vector3(cos(angle)*r*0.91,sin(angle)*r*1.16,-0.05)
		plate.rod(point,point+Vector3.FORWARD*0.036,0.026,0.016,BONE,5)
		if i%2==0:
			plate.rod(Vector3(0,0,-0.13),point*0.75+Vector3.FORWARD*0.096,0.042,0.004,GOLD,4)
	shield=plate.finish(arms[0],Vector3(0,-0.58,0))
	shield.rotation.x=-1.1
	weapon=make_weapon(id,false)
	second=make_weapon(id,true) if id in [3,4] else null
	if id==2:
		for j in 3:
			var disk=Sculpt.new()
			disk.band(0,0.035,0.22,0.159,GOLD,1.0)
			disk.band(0.035,0.044,0.143,0.001,Color("70efda"),1.0)
			disks.append(disk.finish(self))
	if id==1:body.scale.x=1.15

	share_material(self)

func share_material(node:Node):
	if node is MeshInstance3D:
		if not shared_material:shared_material=node.material_override
		node.material_override=shared_material
	for child in node.get_children():share_material(child)

func make_weapon(id:int,alt:bool)->Node3D:
	var m=Sculpt.new()
	var h:=Vector3.UP
	m.rod(-h*0.23,h*0.28,0.029,0.029,LEATHER)
	match id:
		1:
			m.rod(h*0.2,h*0.84,0.034,0.042,GOLD)
			for s in [-1,1]:
				m.rod(h*0.65,h*0.65+Vector3(0,0,s*0.28),0.034,0.058,IRON,6,3.8)
				m.rod(h*0.65+Vector3(0,0,s*0.27),h*0.65+Vector3(0,0,s*0.32),0.059,0.028,GOLD,6,4.0)
		3:
			for s in [-1,1]:
				var p:=Vector3.ZERO
				for i in range(1,9):
					var a:=i/8.0
					var q:=Vector3(s*a*0.51 if alt else 0.0,0 if alt else s*a*0.86,a*a*0.34)
					m.rod(p,q,0.038-a*0.019,0.034-a*0.017,GOLD if i%3==0 else LEATHER,6)
					p=q
				m.rod(p,Vector3(0,0,0.38),0.004,0.004,BONE,4)
			m.rod(Vector3(0,0,0.36),Vector3(0,0,-0.56),0.016,0.014,BONE)
			m.rod(Vector3(0,0,-0.56),Vector3(0,0,-0.72),0.046,0.002,IRON,4)
		4:
			m.rod(h*0.12,h*(0.56 if alt else 1.03),0.085,0.001,BONE,4,0.3)
			m.rod(h*0.12+Vector3.LEFT*0.15,h*0.12+Vector3.RIGHT*0.15,0.021,0.021,GOLD)
			if not alt:
				for k in 9:
					m.rod(-h*(0.22+k*0.05),-h*(0.26+k*0.05),0.026,0.023,IRON,5)
		5:
			m.rod(-h*0.68,h,0.032,0.025,GOLD)
			m.band(1.0,0.16,0.001,0.13,Color("92ebff"),1.0)
			m.band(1.16,0.2,0.13,0.001,Color("cfbaff"),1.0)
			for s in [-1,1]:
				m.rod(h*0.88,Vector3(s*0.19,1.31,0),0.042,0.006,GOLD)
	return m.finish(arms[1],Vector3(0,-0.61,0))

func animate(dt:float,speed:float,flags:int,aim:float,vertical_velocity:=0.0):
	var blend:=1.0-exp(-16.0*dt)
	var guarding:=bool(flags&1)
	var recovery:=bool(flags&32)
	if recovery and not in_recovery:strike_time=0.0
	in_recovery=recovery
	strike_time+=dt
	var swing_duration:=0.21 if role==4 and flags&2 else 0.42
	var swing:=sin(PI*minf(1.0,strike_time/swing_duration))
	if last_vertical < -2.5 and is_zero_approx(vertical_velocity):landing=0.12
	last_vertical=vertical_velocity
	landing*=exp(-12.0*dt)
	jump_blend=lerpf(jump_blend,0.0 if is_zero_approx(vertical_velocity) else 1.0,blend)
	guard_blend=lerpf(guard_blend,1.0 if guarding else 0.0,blend)
	run_blend=lerpf(run_blend,minf(speed/6.0,1.0),blend)
	if not visible:return
	phase+=dt*maxf(1.7,speed*2.1)
	var stride:=sin(phase)*run_blend*0.56
	body.position.y=0.96+abs(stride)*0.06+sin(phase)*0.008-landing
	body.rotation.y=-stride*0.21+swing*0.23
	body.rotation.x=-0.08*run_blend-landing-0.14*jump_blend
	legs[0].rotation.x=lerpf(stride,0.74,jump_blend)
	legs[1].rotation.x=lerpf(-stride,-0.53,jump_blend)
	shield.visible=guard_blend>0.08
	arms[0].rotation.x=lerpf(0.19-stride*0.65+0.41*jump_blend,1.05,guard_blend)
	arms[0].rotation.y=0.52*guard_blend
	arms[0].rotation.z=-0.28*jump_blend
	var bow:=role==3
	var pose:=1.54+aim if bow else 0.38+stride*0.6
	arms[1].rotation.x=lerpf(arms[1].rotation.x,pose+swing*(0.22 if bow else 1.24),blend)
	arms[1].rotation.z=0.19*jump_blend+0.16*swing
	weapon.rotation.x=-arms[1].rotation.x+(aim if bow else -0.25-1.03*swing)
	if second:
		second.rotation.x=weapon.rotation.x
		second.visible=flags&2!=0
		weapon.visible=not second.visible
	for i in disks.size():
		var angle:=Time.get_ticks_msec()*0.002+i*TAU/3
		disks[i].position=Vector3(cos(angle)*0.83,1.23+sin(angle)*0.3,sin(angle)*0.83)
