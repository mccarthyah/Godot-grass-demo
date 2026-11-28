class_name GrassField
extends Node3D
## Builds and manages a large instanced grass field.
##
## Each blade is a small tapered strip mesh; all blades are drawn in a single
## MultiMesh call. The vertex shader bends every blade along a circular arc
## according to the wind uniforms (strength, direction, speed) plus a
## travelling value-noise gust field.

const SHADER_PATH := "res://shaders/grass.gdshader"

const FIELD_SIZE := 48.0
const DEFAULT_DENSITY := 140000
const MIN_DENSITY := 40000
const MAX_DENSITY := 260000

const BLADE_SEGMENTS := 6
const BLADE_HEIGHT := 1.0
const BLADE_HALF_WIDTH := 0.025
const BLADE_CURVE := 0.05
const BLADE_BOW := 0.05

var _material: ShaderMaterial
var _blade_mesh: ArrayMesh
var _instance_root: MultiMeshInstance3D
var _density := DEFAULT_DENSITY


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = load(SHADER_PATH)
	_blade_mesh = _build_blade_mesh()

	_instance_root = MultiMeshInstance3D.new()
	_instance_root.name = "Blades"
	_instance_root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_instance_root)

	# Sensible defaults before the UI pushes its own values.
	set_wind(0.35, 60.0, 1.0)
	rebuild()


## strength: 0..1, bearing_deg: degrees (0 = north / -Z), speed: 0..3.
func set_wind(strength: float, bearing_deg: float, speed: float) -> void:
	var r := deg_to_rad(bearing_deg)
	var dir := Vector2(sin(r), -cos(r))
	if dir.length_squared() > 0.000001:
		dir = dir.normalized()
	_material.set_shader_parameter("wind_direction", dir)
	_material.set_shader_parameter("wind_strength", clampf(strength, 0.0, 1.0))
	_material.set_shader_parameter("wind_speed", maxf(speed, 0.0))


func set_density(count: int) -> void:
	var c := clampi(count, MIN_DENSITY, MAX_DENSITY)
	if c == _density:
		return
	_density = c
	rebuild()


func rebuild() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261127

	var patch_noise := FastNoiseLite.new()
	patch_noise.seed = 4242
	patch_noise.frequency = 0.05
	patch_noise.fractal_octaves = 3

	var half := FIELD_SIZE * 0.5
	var transforms: Array[Transform3D] = []
	var attempts := 0
	var max_attempts := _density * 6

	while transforms.size() < _density and attempts < max_attempts:
		attempts += 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)

		# Feather the borders of the field so it doesn't end in a hard line.
		var edge := maxf(absf(x), absf(z)) / half
		if edge > 0.8 and rng.randf() < smoothstep(0.8, 1.0, edge):
			continue

		# Noise-driven bare patches for a more natural, uneven meadow.
		var n := patch_noise.get_noise_2d(x, z)
		if n < -0.16 and rng.randf() < 0.9:
			continue

		# Fertility drives height, so patches of taller grass form naturally.
		var fertility := clampf(inverse_lerp(-0.25, 0.45, n), 0.0, 1.0)
		var yaw := rng.randf() * TAU
		var tilt := 0.1
		var euler := Vector3(rng.randf_range(-tilt, tilt), yaw, rng.randf_range(-tilt, tilt))
		var height_scale := rng.randf_range(0.35, 0.72) * (0.8 + 0.45 * fertility)
		var width_scale := rng.randf_range(0.8, 1.35)
		var basis := Basis.from_euler(euler).scaled(Vector3(width_scale, height_scale, width_scale))
		transforms.append(Transform3D(basis, Vector3(x, 0.0, z)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _blade_mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	transforms.clear()

	_instance_root.custom_aabb = AABB(
		Vector3(-half, -0.2, -half), Vector3(FIELD_SIZE, 3.0, FIELD_SIZE)
	)
	_instance_root.multimesh = mm
	_instance_root.material_override = _material


## A single tapered strip: BLADE_SEGMENTS quads climbing a height of 1.0.
func _build_blade_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for i in BLADE_SEGMENTS + 1:
		var t := float(i) / BLADE_SEGMENTS
		var y := t * BLADE_HEIGHT
		var w := BLADE_HALF_WIDTH * pow(1.0 - t, 0.65)
		# Gentle baked lean (randomised per blade by its yaw) and a slight bow
		# out of plane so blades are not perfectly flat cards.
		var x_curve := BLADE_CURVE * t * t
		var z_bow := BLADE_BOW * t * t
		verts.append(Vector3(x_curve - w, y, z_bow))
		verts.append(Vector3(x_curve + w, y, z_bow))
		normals.append(Vector3(0.0, 0.0, 1.0))
		normals.append(Vector3(0.0, 0.0, 1.0))
		uvs.append(Vector2(0.0, t))
		uvs.append(Vector2(1.0, t))

	for i in BLADE_SEGMENTS:
		var b := i * 2
		# Front face (+Z), counter-clockwise winding.
		indices.append(b)
		indices.append(b + 1)
		indices.append(b + 2)
		indices.append(b + 1)
		indices.append(b + 3)
		indices.append(b + 2)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
