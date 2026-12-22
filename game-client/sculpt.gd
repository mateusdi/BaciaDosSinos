extends RefCounted
# Faceted profiles batched into one mesh per animated joint.
var surface := SurfaceTool.new()
func _init():
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func tri(a:Vector3,b:Vector3,c:Vector3,col:Color):
	var n := (c-a).cross(b-a).normalized()
	surface.set_normal(n)
	surface.set_color(col)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

func rod(a:Vector3,b:Vector3,r:float,s:float,c:Color,n:=8,depth:=1.0):
	var axis := (b-a).normalized()
	var side := Vector3.RIGHT if abs(axis.x)<0.95 else Vector3.FORWARD
	var u := (side-axis*side.dot(axis)).normalized()
	var v := axis.cross(u)*depth
	for i in n:
		var t := TAU*i/n
		var e := TAU*(i+1)/n
		var f := u*cos(t)+v*sin(t)
		var g := u*cos(e)+v*sin(e)
		var shade := c.darkened(0.035*(i%3))
		tri(a+r*f,b+s*f,b+s*g,shade)
		tri(a+r*f,b+s*g,a+r*g,shade)
		tri(b,b+s*g,b+s*f,c)
		tri(a,a+r*f,a+r*g,c)

func band(y:float,h:float,r:float,s:float,c:Color,depth:=0.72,z:=0.0):
	rod(Vector3(0,y,z),Vector3(0,y+h,z),r,s,c,10,depth)

func finish(parent:Node3D,offset:=Vector3.ZERO)->MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=0.82
	mesh.mesh=surface.commit()
	mesh.material_override=mat
	parent.add_child(mesh)
	mesh.position=offset
	return mesh
