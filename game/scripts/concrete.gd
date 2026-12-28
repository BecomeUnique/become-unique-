class_name Concrete
## Builds rough-edged concrete blocks and their shared material.

const STEP := 0.45
const LIP := 0.28

static var _grain: ImageTexture
static var _shader: Shader = preload("res://shaders/concrete.gdshader")


static func grain() -> ImageTexture:
	if _grain == null:
		var layers: Array[Image] = []
		for spec: Array in [[FastNoiseLite.TYPE_SIMPLEX, 0.09, 5], [FastNoiseLite.TYPE_SIMPLEX, 0.012, 4], [FastNoiseLite.TYPE_CELLULAR, 0.07, 1]]:
			var noise := FastNoiseLite.new()
			noise.noise_type = spec[0]
			noise.frequency = spec[1]
			noise.fractal_octaves = spec[2]
			noise.seed = layers.size() + 7
			layers.append(noise.get_seamless_image(512, 512))
		var data := PackedByteArray()
		data.resize(512 * 512 * 3)
		var bytes: Array[PackedByteArray] = []
		for layer: Image in layers:
			layer.convert(Image.FORMAT_L8)
			bytes.append(layer.get_data())
		for i: int in 512 * 512:
			data[i * 3] = bytes[0][i]
			data[i * 3 + 1] = bytes[1][i]
			data[i * 3 + 2] = bytes[2][i]
		var image := Image.create_from_data(512, 512, false, Image.FORMAT_RGB8, data)
		image.generate_mipmaps()
		_grain = ImageTexture.create_from_image(image)
	return _grain


static func material(tint: Color, offset: Vector3) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("grain", grain())
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("offset", offset)
	return mat


## A box centred on the origin whose edges are chipped inwards.
static func block(size: Vector3, seed_value: int, chip: float = 0.13) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := size * 0.5
	for axis: int in 3:
		for dir: float in [-1.0, 1.0]:
			_face(st, half, axis, dir, seed_value, chip)
	st.generate_normals()
	return st.commit()


static func _face(st: SurfaceTool, half: Vector3, axis: int, dir: float, seed_value: int, chip: float) -> void:
	var u := (axis + 1) % 3
	var v := (axis + 2) % 3
	var normal := Vector3.ZERO
	normal[axis] = dir
	var at := func(a: float, b: float) -> Vector3:
		var p := Vector3.ZERO
		p[axis] = half[axis] * dir
		p[u] = a
		p[v] = b
		return p
	var iu := half[u] - LIP
	var iv := half[v] - LIP
	# The centre overlaps the lip a little: it hides cracks where the subdivisions differ.
	var ou := iu + LIP * 0.3
	var ov := iv + LIP * 0.3
	_quad(st, at.call(-ou, -ov), at.call(ou, -ov), at.call(ou, ov), at.call(-ou, ov), normal)
	for side: float in [-1.0, 1.0]:
		var n := maxi(2, int(half[u] * 2.0 / STEP))
		for i: int in n:
			var a := lerpf(-1.0, 1.0, float(i) / n)
			var b := lerpf(-1.0, 1.0, float(i + 1) / n)
			_quad(st, at.call(a * iu, side * iv), at.call(b * iu, side * iv),
				_chip(at.call(b * half[u], side * half[v]), half, seed_value, chip),
				_chip(at.call(a * half[u], side * half[v]), half, seed_value, chip), normal)
		n = maxi(2, int(half[v] * 2.0 / STEP))
		for i: int in n:
			var a := lerpf(-1.0, 1.0, float(i) / n)
			var b := lerpf(-1.0, 1.0, float(i + 1) / n)
			_quad(st, at.call(side * iu, a * iv), at.call(side * iu, b * iv),
				_chip(at.call(side * half[u], b * half[v]), half, seed_value, chip),
				_chip(at.call(side * half[u], a * half[v]), half, seed_value, chip), normal)


## Same input point gives the same output, so neighbouring faces stay joined.
static func _chip(p: Vector3, half: Vector3, seed_value: int, chip: float) -> Vector3:
	var key := Vector3i((p * 50.0).round())
	var h := absi(hash([key.x, key.y, key.z, seed_value]))
	var amount := float(h % 1000) / 1000.0
	amount = amount * amount * chip + 0.015
	for i: int in 3:
		if absf(p[i]) > half[i] - 0.001:
			p[i] -= signf(p[i]) * amount
	return p


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	st.set_smooth_group(-1)
	# Godot front faces are clockwise.
	var points: Array[Vector3] = [a, b, c, a, c, d]
	if (b - a).cross(c - a).dot(normal) > 0.0:
		points = [a, c, b, a, d, c]
	for p: Vector3 in points:
		st.add_vertex(p)
