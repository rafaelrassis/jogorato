extends Sprite2D
## Lua de requeijão. A "comida" vive numa imagem (bite_map): canal R = profundidade.

const MAP_SIZE := 1024
const LAYER_EDGES := [0.25, 0.5, 0.75] # profundidade onde começa cada camada
const LAYER_COLORS := [
	Color(0.98, 0.95, 0.86), Color(0.99, 0.90, 0.66),
	Color(0.97, 0.80, 0.42), Color(0.92, 0.62, 0.25),
]

var radius := 700.0 # raio em pixels de mundo
var _img: Image
var _tex: ImageTexture


func _ready() -> void:
	_img = Image.create(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_L8)
	_img.fill(Color.BLACK)
	_tex = ImageTexture.create_from_image(_img)
	texture = _tex
	scale = Vector2.ONE * (radius * 2.0 / MAP_SIZE)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/moon.gdshader")
	mat.set_shader_parameter("bite_map", _tex)
	mat.set_shader_parameter("texel", Vector2.ONE / MAP_SIZE)
	material = mat


func _to_px(world_pos: Vector2) -> Vector2:
	var local := (world_pos - global_position) / (radius * 2.0) + Vector2(0.5, 0.5)
	return local * MAP_SIZE


func is_on_moon(world_pos: Vector2) -> bool:
	return world_pos.distance_to(global_position) <= radius


func depth_at(world_pos: Vector2) -> float:
	if not is_on_moon(world_pos):
		return 1.0
	var p := _to_px(world_pos)
	var x := clampi(int(p.x), 0, MAP_SIZE - 1)
	var y := clampi(int(p.y), 0, MAP_SIZE - 1)
	return _img.get_pixel(x, y).r


static func layer_of(depth: float) -> int:
	var i := 0
	for e in LAYER_EDGES:
		if depth >= e:
			i += 1
	return i


## Morde no ponto. Retorna {eaten: float (gramas), layer: int, empty: bool}.
func bite(world_pos: Vector2, bite_radius: float, power: float, facing: float) -> Dictionary:
	var before := depth_at(world_pos)
	var result := {"eaten": 0.0, "layer": layer_of(before), "empty": before >= 0.98}
	if result["empty"]:
		return result
	var c := _to_px(world_pos)
	var r_px := bite_radius / (radius * 2.0) * MAP_SIZE
	var jitter := randf() * TAU
	var total := 0.0
	var x0 := maxi(0, int(c.x - r_px * 1.2))
	var x1 := mini(MAP_SIZE - 1, int(c.x + r_px * 1.2))
	var y0 := maxi(0, int(c.y - r_px * 1.2))
	var y1 := mini(MAP_SIZE - 1, int(c.y + r_px * 1.2))
	var center := Vector2(MAP_SIZE, MAP_SIZE) * 0.5
	var moon_r_px := MAP_SIZE * 0.5
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(x, y)
			if p.distance_to(center) > moon_r_px:
				continue
			var off := p - c
			var ang := off.angle() - facing
			# bordinha recortada de dentes: raio varia com o ângulo
			var r_eff := r_px * (1.0 + 0.10 * sin(ang * 7.0 + jitter) + 0.05 * sin(ang * 13.0))
			var dist := off.length()
			if dist > r_eff:
				continue
			var k := 1.0 - smoothstep(r_eff * 0.55, r_eff, dist)
			var old := _img.get_pixel(x, y).r
			var nd := minf(1.0, old + power * k)
			if nd > old:
				total += nd - old
				_img.set_pixel(x, y, Color(nd, nd, nd))
	_tex.update(_img)
	# 1 texel totalmente comido ~ 0.05 g. Número só pra dar sensação.
	result["eaten"] = total * 0.05
	return result
