extends Node2D
## Protótipo da mordida: lua + rato + som + migalhas + tremidinha.

const NHAC := [
	preload("res://audio/nhac_1.wav"), preload("res://audio/nhac_2.wav"),
	preload("res://audio/nhac_3.wav"), preload("res://audio/nhac_4.wav"),
]
const CLACK := preload("res://audio/clack.wav")
const AMBIENT := preload("res://audio/ambient.wav")
# mais fundo = som mais grave
const LAYER_PITCH := [1.08, 1.0, 0.92, 0.84]
const TEST_SECONDS := 60.0

# nível de dente (1..5): raio e força da mordida. Teclas 1-5 pra testar.
const TOOTH := [
	{"radius": 34.0, "power": 0.22},
	{"radius": 42.0, "power": 0.30},
	{"radius": 50.0, "power": 0.40},
	{"radius": 60.0, "power": 0.55},
	{"radius": 72.0, "power": 0.75},
]

var moon: Sprite2D
var rat: Node2D
var cam: Camera2D
var crumbs: CPUParticles2D
var hud: Label
var test_label: Label
var players: Array[AudioStreamPlayer] = []
var eaten := 0.0
var tooth := 0
var elapsed := 0.0
var shake := 0.0
var bites := 0


func _ready() -> void:
	randomize()
	_make_stars()
	moon = preload("res://scripts/moon.gd").new()
	add_child(moon)

	rat = preload("res://scripts/rat.gd").new()
	rat.moon = moon
	rat.position = Vector2(0, 300)
	rat.rotation = -PI / 2.0
	add_child(rat)
	rat.bit.connect(_on_bit)

	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	cam.zoom = Vector2.ONE * 1.3
	rat.add_child(cam)
	cam.ignore_rotation = true

	crumbs = CPUParticles2D.new()
	crumbs.emitting = false
	crumbs.one_shot = true
	crumbs.amount = 14
	crumbs.lifetime = 0.45
	crumbs.explosiveness = 1.0
	crumbs.spread = 180.0
	crumbs.initial_velocity_min = 60.0
	crumbs.initial_velocity_max = 160.0
	crumbs.gravity = Vector2.ZERO
	crumbs.damping_min = 200.0
	crumbs.damping_max = 300.0
	crumbs.scale_amount_min = 2.0
	crumbs.scale_amount_max = 5.0
	crumbs.z_index = 5
	add_child(crumbs)

	for i in 4:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	var amb := AudioStreamPlayer.new()
	amb.stream = AMBIENT
	amb.volume_db = -14.0
	add_child(amb)
	amb.finished.connect(amb.play)
	amb.play()

	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Label.new()
	hud.position = Vector2(16, 12)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_constant_override("outline_size", 6)
	hud.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.2))
	ui.add_child(hud)
	test_label = Label.new()
	test_label.position = Vector2(16, 660)
	test_label.add_theme_font_size_override("font_size", 20)
	test_label.add_theme_constant_override("outline_size", 6)
	test_label.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.2))
	test_label.modulate = Color(1, 0.9, 0.6)
	ui.add_child(test_label)
	var touch := preload("res://scripts/touch.gd").new()
	touch.rat = rat
	ui.add_child(touch)


func _make_stars() -> void:
	var stars := Node2D.new()
	stars.z_index = -10
	stars.draw.connect(func():
		var rng := RandomNumberGenerator.new()
		rng.seed = 42
		for i in 700:
			var p := Vector2(rng.randf_range(-2200, 2200), rng.randf_range(-2200, 2200))
			stars.draw_circle(p, rng.randf_range(0.6, 2.2), Color(1, 1, 1, rng.randf_range(0.2, 0.9)))
	)
	add_child(stars)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_5:
			tooth = event.physical_keycode - KEY_1


func _process(delta: float) -> void:
	elapsed += delta
	shake = maxf(0.0, shake - delta * 30.0)
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	# quanto mais gordo, mais a câmera abre: a lua parece menor
	var z := 1.25 / sqrt(rat.fat)
	cam.zoom = cam.zoom.lerp(Vector2(z, z), 1.0 - exp(-2.0 * delta))
	hud.text = "Comido: %.1f g   Dente nv %d   Mordidas %d   %d:%02d" % [
		eaten, tooth + 1, bites, int(elapsed) / 60, int(elapsed) % 60]
	if elapsed >= TEST_SECONDS:
		test_label.text = "60 s! Ainda quer morder? Anota o que sentiu antes de fechar."
	else:
		test_label.text = "W/S anda  A/D gira  ESPAÇO morde  1-5 dente   |   celular: joystick esq., NHAC dir."


func _play(stream: AudioStream, pitch: float, vol: float) -> void:
	for p in players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = pitch
			p.volume_db = vol
			p.play()
			return
	players[0].stop()
	players[0].stream = stream
	players[0].pitch_scale = pitch
	players[0].play()


func _on_bit(mouth: Vector2) -> void:
	var t: Dictionary = TOOTH[tooth]
	var res: Dictionary = moon.bite(mouth, t.radius * rat.fat * 0.8, t.power, rat.rotation)
	if res["empty"]:
		_play(CLACK, randf_range(0.95, 1.1), -6.0)
		return
	bites += 1
	var layer: int = res["layer"]
	_play(NHAC.pick_random(), LAYER_PITCH[layer] * randf_range(0.93, 1.07), 0.0)
	eaten += res["eaten"]
	rat.grow(res["eaten"])
	shake = 3.0 + layer * 1.5
	crumbs.position = mouth
	crumbs.color = moon.LAYER_COLORS[layer]
	crumbs.restart()
