extends Node3D
const Sculpt=preload("res://sculpt.gd")
const PALETTE=[0,0xa53926ff,0x258f87ff,0x397365ff,0x77344dff,0x484ba0ff]
const GOLD=Color("e5ac58")
const IRON=Color("495269")
const INK=Color("151626")
const BONE=Color("f6dfad")
const LEATHER=Color("623b32")
static var shared_material:StandardMaterial3D
const MODELS={
	1:preload("res://selvagem.glb"),
	2:preload("res://curandeira.glb"),
	3:preload("res://atirador.glb"),
	4:preload("res://assassino.glb"),
	5:preload("res://mago.glb")
}
var rig:Skeleton3D
var joints:Dictionary={}
var model:Node3D
var role:int
var arms:Array[Node3D]=[]
var disks:Array[Node3D]=[]
var shield:Node3D
var weapon:Node3D
var dagger:Node3D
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
	model=MODELS[id].instantiate()
	add_child(model)
	model.rotation.y=PI/2
	model.scale=Vector3.ONE*(2.0 if id==1 else 1.85)
	rig=model.find_children("*","Skeleton3D",true,false)[0]
	for side in ["Left","Right"]:
		for limb in ["Arm","Hand","UpLeg","Leg"]:
			var key:String=side+limb
			var idx:=rig.find_bone(key)
			var rest:=rig.get_bone_global_rest(idx)
			var parent:=rig.get_bone_global_rest(rig.get_bone_parent(idx))
			joints[key]=[idx,parent.basis.inverse(),rest]
		var socket:=Node3D.new()
		add_child(socket)
		arms.append(socket)
	setup_gear(id,cloth)

func setup_gear(id:int,cloth:Color):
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
	shield.position=Vector3(0,0,-0.11)
	weapon.position=Vector3.ZERO
	if second:second.position=Vector3.ZERO
	if id==4:
		dagger=make_weapon(4,true)
		dagger.reparent(arms[0],false)
		dagger.position=Vector3.ZERO

	share_material(self)

func share_material(node:Node):
	if node==model:return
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
			m.rod(h*0.15,h*1.08,0.103,0.075,Color("d0e8f5"),4,0.38)
			m.rod(h*1.08,h*1.32,0.075,0.001,BONE,4,0.38)
			m.rod(-h*0.24,-h*0.15,0.055,0.03,GOLD)
			for s in [-1,1]:
				m.rod(h*0.16,h*0.22+Vector3(s*0.23,0,0),0.052,0.024,GOLD,6)
				m.rod(h*0.23+Vector3(0,0,s*0.04),h*0.98+Vector3(0,0,s*0.03),0.014,0.003,GOLD,4)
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
			var last:=h*0.12
			for j in 9:
				var t:float=(j+1)/9.0
				var tip:=Vector3(0,0.12+t*(0.51 if alt else 0.86),0.26*t*t*t-0.11*t)
				m.rod(last,tip,0.075,0.001 if j==8 else 0.075,Color("cce6ee"),4,0.43)
				m.rod(last+Vector3.FORWARD*0.043,tip+Vector3.FORWARD*0.043,0.012,0.008,Color("ff854c"),4)
				last=tip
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

func turn(key:String,delta:Basis):
	var joint:Array=joints[key]
	var local:Basis=joint[1]*delta*joint[2].basis
	rig.set_bone_pose_rotation(joint[0],local.orthonormalized().get_rotation_quaternion())

func animate_rig(stride:float,swing:float,alternate:int,aim:float):
	model.position.y=absf(stride)*0.05+sin(phase)*0.008-landing
	model.rotation.y=PI/2+swing*0.28-stride*0.13
	for i in 2:
		var side:String=["Left","Right"][i]
		var step:=stride*(1.0 if i==0 else -1.0)
		turn(side+"UpLeg",Basis(Vector3.BACK,step+0.4*jump_blend))
		turn(side+"Leg",Basis(Vector3.BACK,-maxf(0.0,-step)*0.85))
		var rest:Vector3=joints[side+"Hand"][2].origin-joints[side+"Arm"][2].origin
		var reach:=0.48+step*0.46+swing*(1.1 if i==1 else 0.48)
		if role==3:reach=1.36+aim if i==1 else 0.81+aim
		if i==0:reach=lerpf(reach,1.7,guard_blend)
		var goal:=Vector3(sin(reach),-cos(reach),(-1.0 if i==0 else 1.0)*0.28)
		turn(side+"Arm",Basis(Quaternion(rest.normalized(),goal.normalized())))
		arms[i].position=model.transform*rig.get_bone_global_pose(joints[side+"Hand"][0]).origin
	shield.visible=role==1 or guard_blend>0.1
	shield.rotation.x=0
	shield.rotation.y=0.45*(1.0-guard_blend)
	weapon.rotation=Vector3(-0.42-1.55*swing,0,-0.36+0.7*swing)
	if role==3:weapon.rotation=Vector3(aim-0.18*swing,0,0)
	if dagger:
		dagger.visible=not shield.visible
		dagger.rotation=Vector3(-0.78-1.05*swing,0,0.52)

	if second:
		second.rotation=weapon.rotation
		second.visible=bool(alternate)
		weapon.visible=not second.visible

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
	animate_rig(stride,swing,flags&2,aim)
	for i in disks.size():
		var angle:=Time.get_ticks_msec()*0.002+i*TAU/3
		disks[i].position=Vector3(cos(angle)*0.83,1.23+sin(angle)*0.3,sin(angle)*0.83)
