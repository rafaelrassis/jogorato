extends MeshInstance3D
## Lua 3D de requeijão. bite_map equiretangular: canal R = profundidade comida.

const W := 2048
const H := 1024
const LAYER_EDGES := [0.25, 0.5, 0.75]
const LAYER_COLORS := [
	Color(0.98, 0.95, 0.86), Color(1.0, 0.84, 0.42),
	Color(0.98, 0.58, 0.18), Color(0.78, 0.30, 0.12),
]

var radius := 6.0
var max_depth := 1.6
var _img: Image
var _tex: ImageTexture
var dirty := false # bite_map mudou: sobe pra GPU uma vez por frame
var unsaved := false


func _ready() -> void:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 384
	sm.rings = 192
	mesh = sm
	_img = Image.create(W, H, false, Image.FORMAT_L8)
	_img.fill(Color.BLACK)
	_tex = ImageTexture.create_from_image(_img)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/moon3d.gdshader")
	mat.set_shader_parameter("bite_map", _tex)
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("max_depth", max_depth)
	material_override = mat
	# AABB maior pra não sumir por culling quando a malha deforma
	custom_aabb = AABB(Vector3.ONE * -radius * 1.1, Vector3.ONE * radius * 2.2)


static func dir_to_px(d: Vector3) -> Vector2:
	var u := atan2(d.x, d.z) / TAU + 0.5
	var v := acos(clampf(d.y, -1.0, 1.0)) / PI
	return Vector2(u * W, v * H)


static func px_to_dir(x: float, y: float) -> Vector3:
	var lon := (x / W - 0.5) * TAU
	var lat := y / H * PI
	return Vector3(sin(lat) * sin(lon), cos(lat), sin(lat) * cos(lon))


func depth_at(dir: Vector3) -> float:
	var p := dir_to_px(dir.normalized())
	return _img.get_pixel(posmod(int(p.x), W), clampi(int(p.y), 0, H - 1)).r


## altura da superfície (distância do centro) nessa direção
func surface_r(dir: Vector3) -> float:
	return radius - depth_at(dir) * max_depth


static func layer_of(depth: float) -> int:
	var i := 0
	for e in LAYER_EDGES:
		if depth >= e:
			i += 1
	return i


## Morde na direção dir (do centro). Retorna {eaten, layer, empty}.
## cap: profundidade máxima que esse dente consegue cavar (camadas mais fundas são mais duras).
func bite(dir: Vector3, bite_radius: float, power: float, cap := 1.0) -> Dictionary:
	dir = dir.normalized()
	var before := depth_at(dir)
	var res := {"eaten": 0.0, "layer": layer_of(minf(before, 0.999)), "empty": before >= 0.995, "hard": false}
	if res["empty"]:
		return res
	if before >= cap - 0.02:
		res["hard"] = true
		return res
	var ang_r := bite_radius / radius # raio angular
	var c := dir_to_px(dir)
	var lat := acos(clampf(dir.y, -1.0, 1.0))
	var ry := int(ceil(ang_r / PI * H * 1.2)) + 1
	var sin_lat := maxf(sin(lat), 0.05)
	var rx := mini(W / 2, int(ceil(ang_r / TAU * W / sin_lat * 1.2)) + 1)
	var jitter := randf() * TAU
	# eixo de referência pra medir ângulo em volta do centro da mordida (dentinhos)
	var ref := dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT).normalized()
	var ref2 := dir.cross(ref)
	var total := 0.0
	for y in range(maxi(0, int(c.y) - ry), mini(H - 1, int(c.y) + ry) + 1):
		for xi in range(int(c.x) - rx, int(c.x) + rx + 1):
			var x := posmod(xi, W)
			var pd := px_to_dir(x + 0.5, y + 0.5)
			var a := acos(clampf(pd.dot(dir), -1.0, 1.0))
			if a > ang_r * 1.2:
				continue
			var off := pd - dir
			var theta := atan2(off.dot(ref2), off.dot(ref))
			var r_eff := ang_r * (1.0 + 0.10 * sin(theta * 7.0 + jitter) + 0.05 * sin(theta * 13.0))
			if a > r_eff:
				continue
			var k := 1.0 - smoothstep(r_eff * 0.5, r_eff, a)
			var old := _img.get_pixel(x, y).r
			var nd := minf(cap, old + power * k)
			if nd > old:
				# pixels perto do polo valem menos área
				total += (nd - old) * sin((y + 0.5) / H * PI)
				_img.set_pixel(x, y, Color(nd, nd, nd))
	dirty = true
	res["eaten"] = total * 0.08
	return res


func _process(_delta: float) -> void:
	if dirty:
		dirty = false
		unsaved = true
		_tex.update(_img)


func map_png() -> PackedByteArray:
	unsaved = false
	return _img.save_png_to_buffer()


func load_map_png(bytes: PackedByteArray) -> bool:
	var img := Image.new()
	if bytes.is_empty() or img.load_png_from_buffer(bytes) != OK:
		return false
	if img.get_width() != W or img.get_height() != H:
		return false
	img.convert(Image.FORMAT_L8)
	_img = img
	_tex.update(_img)
	return true
