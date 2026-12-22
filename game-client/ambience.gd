extends Node3D

# One draw call for a small cloud of falling leaves around the camera.
const COUNT := 24
const SPAN := Vector3(22.0, 10.0, 22.0)
var leaves := MultiMesh.new()
var seeds := PackedVector3Array()
var elapsed := 0.0
var pending := 0.0

func _ready() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0.086, 0.008, 0)
	var stem := Vector3(-0.06, 0, 0)
	for flank in [-1.0, 1.0]:
		surface.set_color(Color("ffd486") if flank > 0 else Color("d88439"))
		surface.add_vertex(stem)
		surface.add_vertex(Vector3(0, 0.016, flank * 0.034))
		surface.add_vertex(tip)
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	gold.vertex_color_use_as_albedo = true
	surface.set_material(gold)
	leaves.transform_format = MultiMesh.TRANSFORM_3D
	leaves.mesh = surface.commit()
	leaves.instance_count = COUNT
	leaves.visible_instance_count = 0
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = leaves
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	var rng := RandomNumberGenerator.new()
	rng.seed = 141
	for i in COUNT:
		seeds.append(Vector3(rng.randf(), rng.randf(), rng.randf()) * SPAN)

func _process(delta: float) -> void:
	pending += delta
	if pending < 1.0 / 30.0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	elapsed += pending
	pending = 0.0
	var eye := camera.global_position
	for i in COUNT:
		var phase := elapsed * (1.3 + 0.13 * (i % 6)) + i * 2.4
		var drift := Vector3(0.54 * elapsed + 0.36 * sin(phase),
			-0.65 * elapsed + 0.09 * cos(phase), 0.34 * sin(phase * 0.77))
		# Wrap outside the view's center while keeping motion in world space.
		var offset := seeds[i] + drift - eye + SPAN * 0.5
		offset -= (offset / SPAN).floor() * SPAN + SPAN * 0.5
		var fade := clampf((offset.length_squared() - 4.0) * 0.2, 0.0, 1.0)
		fade *= clampf(5.0 - absf(offset.y), 0.0, 1.0)
		fade *= clampf(11.0 - maxf(absf(offset.x), absf(offset.z)), 0.0, 1.0)
		var tilt := Basis.from_euler(Vector3(phase, phase * 0.61, sin(phase)))
		leaves.set_instance_transform(i, Transform3D(tilt.scaled(Vector3.ONE * fade), eye + offset))
	leaves.visible_instance_count = COUNT
