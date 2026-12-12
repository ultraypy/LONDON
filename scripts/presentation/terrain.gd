extends Node2D

const MapCamera := preload("res://scripts/presentation/map_camera.gd")
const River := preload("res://scripts/world/river.gd")
const EXTENT := 4096
const SAMPLE := 4

# A single quad gives ground shadows and road caps a feathered circular edge.
static func radial_brush(solid_radius: float) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = 96
	texture.height = 96
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0, solid_radius, 1.0])
	texture.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	return texture

func _ready() -> void:
	# Keep the surface below the reed strokes and all city objects.
	var surface := MeshInstance2D.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://assets/terrain/estuary.gdshader")
	paint.set_shader_parameter("meadow", preload("res://assets/terrain/meadow.png"))
	paint.set_shader_parameter("current", preload("res://assets/terrain/current.png"))
	surface.material = paint
	surface.mesh = _make_strip()
	surface.show_behind_parent = true
	add_child(surface)

func _make_strip() -> ArrayMesh:
	# UV carries both projected bank levels. Interpolate the same cross sections
	# that the world uses, without recomputing trigonometry per pixel.
	var vertices := PackedVector2Array()
	var banks := PackedVector2Array()
	for x in range(-EXTENT, EXTENT + SAMPLE, SAMPLE):
		var north := MapCamera.project(Vector2(x, River.bank(x))).y
		var south := MapCamera.project(Vector2(x, River.south_bank(x))).y
		vertices.append(Vector2(x, -EXTENT))
		vertices.append(Vector2(x, EXTENT))
		banks.append(Vector2(north, south))
		banks.append(Vector2(north, south))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = banks
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	return surface

func _draw() -> void:
	# CanvasItem caches these strokes until the terrain is explicitly redrawn.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1209
	var shade := PackedVector2Array()
	var light := PackedVector2Array()
	var reflections := PackedVector2Array()
	for side in [-1, 1]:
		var x := -float(EXTENT)
		while x < EXTENT:
			x += rng.randf_range(16.0, 132.0)
			var height := rng.randf_range(5.0, 16.0)
			for blade in rng.randi_range(14, 42):
				var pos_x := x + rng.randfn(0.0, 6.0)
				var level := River.bank(pos_x) if side < 0 else River.south_bank(pos_x)
				var foot := MapCamera.project(Vector2(pos_x, level + rng.randf_range(-6, 6)))
				var tip := foot + Vector2(rng.randf_range(-4, 6), -height * rng.randf_range(0.4, 1.1))
				shade.append(foot)
				shade.append(tip)
				if blade % 2 == 0:
					light.append(foot.lerp(tip, 0.35))
					light.append(tip + Vector2.LEFT * 0.5)
					reflections.append(foot)
					reflections.append(foot + (foot - tip) * 0.45)
	# These densely layered, translucent strokes already soften one another.
	draw_multiline(reflections, Color("3f503143"), 1.1)
	draw_multiline(shade, Color("4b502f9d"), 1.35)
	draw_multiline(light, Color("ddd077a8"), 0.80)
