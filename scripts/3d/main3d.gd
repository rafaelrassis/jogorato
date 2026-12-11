extends Node3D
## Protótipo 3D da mordida: lua-planetinha + rato + som + migalhas + tremidinha.

const NHAC := [
	preload("res://audio/nhac_1.wav"), preload("res://audio/nhac_2.wav"),
	preload("res://audio/nhac_3.wav"), preload("res://audio/nhac_4.wav"),
]
const CLACK := preload("res://audio/clack.wav")
const CRUNCH := [preload("res://audio/crunch_1.wav"), preload("res://audio/crunch_2.wav")]
const CREAM := [preload("res://audio/cream_1.wav"), preload("res://audio/cream_2.wav")]
const STEPS := [preload("res://audio/step_1.wav"), preload("res://audio/step_2.wav")]
# camada da mordida -> textura do som: casquinha crocante, depois cada vez mais cremoso
const LAYER_CRUNCH := [0.0, -8.0, -30.0, -60.0]
const LAYER_CREAM := [-60.0, -10.0, -4.0, -1.0]
const AMBIENT := preload("res://audio/ambient.wav")
const LAYER_PITCH := [1.08, 1.0, 0.92, 0.84]
const TEST_SECONDS := 60.0
# 5 níveis de dente. cap = até que profundidade ele cava (0.5 = só as 2 primeiras camadas).
const TOOTH := [
	{"name": "Dente de leite", "radius": 0.34, "power": 0.22, "cap": 0.5, "cost": 0},
	{"name": "Dente de ratinho", "radius": 0.41, "power": 0.30, "cap": 0.75, "cost": 300},
	{"name": "Dente afiado", "radius": 0.49, "power": 0.40, "cap": 1.0, "cost": 900},
	{"name": "Dente de aço", "radius": 0.58, "power": 0.55, "cap": 1.0, "cost": 2500},
	{"name": "Dente de diamante", "radius": 0.70, "power": 0.75, "cap": 1.0, "cost": 6000},
]
const UPGRADE := preload("res://audio/upgrade.wav")
const GLUP := preload("res://audio/glup.wav")
const BITES_PER_GLUP := 5

var moon: MeshInstance3D
var rat: Node3D
var cam: Camera3D
var crumbs: CPUParticles3D
var hud: Label
var test_label: Label
var players: Array[AudioStreamPlayer] = []
var eaten := 0.0
var cheese := 0.0 # queijo na bolsa, gasta em dente
var toast: Label
var toast_t := 0.0
var flash: ColorRect
var upgrade_btn: Button
var tooth := 0
var elapsed := 0.0
var shake := 0.0
var bites := 0
# ratinhos idle
const MAX_MICE := 8
const MOUSE_COST_BASE := 150.0
const MOUSE_COST_MULT := 1.7
const OFFLINE_RATE := 0.25 # g/s por ratinho com o jogo fechado (bem menos que jogando)
const OFFLINE_CAP := 2 * 3600.0
const SAVE_JSON := "user://save.json"
const SAVE_MAP := "user://moon.b64"
const MOUSE_FURS := [Color(0.85, 0.82, 0.78), Color(0.45, 0.35, 0.3), Color(0.7, 0.6, 0.5), Color(0.3, 0.3, 0.33)]
var mice: Array = []
var mouse_btn: Button
var _save_t := 0.0
var _map_save_t := 0.0
var news: Control
var deepest_layer := 0
var _news_t := 0.0
var _step_t := 0.0
var step_player: AudioStreamPlayer


func _ready() -> void:
	randomize()
	_make_world()
	moon = preload("res://scripts/3d/moon3d.gd").new()
	add_child(moon)

	rat = preload("res://scripts/3d/rat3d.gd").new()
	rat.moon = moon
	add_child(rat)
	rat.place(Vector3(0.0, 0.9, 0.45), Vector3(0, 0.45, -0.9))
	rat.bit.connect(_on_bit)

	cam = Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	_update_camera(1.0)

	crumbs = CPUParticles3D.new()
	crumbs.emitting = false
	crumbs.one_shot = true
	crumbs.amount = 16
	crumbs.lifetime = 0.6
	crumbs.explosiveness = 1.0
	crumbs.direction = Vector3.UP
	crumbs.spread = 70.0
	crumbs.initial_velocity_min = 1.0
	crumbs.initial_velocity_max = 2.4
	crumbs.scale_amount_min = 0.5
	crumbs.scale_amount_max = 1.2
	crumbs.local_coords = false
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.06
	var cm := StandardMaterial3D.new()
	cm.vertex_color_use_as_albedo = true
	bm.material = cm
	crumbs.mesh = bm
	add_child(crumbs)

	for i in 8:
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
	hud = _label(Vector2(16, 12), 22, Color.WHITE)
	ui.add_child(hud)
	test_label = _label(Vector2(16, 660), 20, Color(1, 0.9, 0.6))
	ui.add_child(test_label)
	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 0.95, 0.7, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(flash)
	toast = _label(Vector2(0, 250), 34, Color(1, 0.95, 0.75))
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast.offset_top = 200.0
	toast.offset_bottom = 250.0
	ui.add_child(toast)
	upgrade_btn = Button.new()
	upgrade_btn.add_theme_font_size_override("font_size", 24)
	upgrade_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	upgrade_btn.offset_left = -330.0
	upgrade_btn.offset_right = -16.0
	upgrade_btn.offset_top = 12.0
	upgrade_btn.offset_bottom = 76.0
	upgrade_btn.focus_mode = Control.FOCUS_NONE
	upgrade_btn.pressed.connect(_try_upgrade)
	ui.add_child(upgrade_btn)
	mouse_btn = Button.new()
	mouse_btn.add_theme_font_size_override("font_size", 24)
	mouse_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mouse_btn.offset_left = -330.0
	mouse_btn.offset_right = -16.0
	mouse_btn.offset_top = 84.0
	mouse_btn.offset_bottom = 148.0
	mouse_btn.focus_mode = Control.FOCUS_NONE
	mouse_btn.pressed.connect(_try_buy_mouse)
	ui.add_child(mouse_btn)
	step_player = AudioStreamPlayer.new()
	step_player.volume_db = -16.0
	add_child(step_player)
	news = preload("res://scripts/3d/news.gd").new()
	ui.add_child(news)
	_load_game()
	var touch := preload("res://scripts/touch.gd").new()
	touch.rat = rat
	ui.add_child(touch)


func _label(pos: Vector2, size: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.15))
	l.modulate = col
	return l


func _make_world() -> void:
	# céu estrelado gerado (panorama)
	var img := Image.create(2048, 1024, false, Image.FORMAT_RGB8)
	img.fill(Color(0.02, 0.02, 0.06))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 2500:
		var b := rng.randf_range(0.3, 1.0)
		img.set_pixel(rng.randi_range(0, 2047), rng.randi_range(0, 1023), Color(b, b, b * 1.05))
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = ImageTexture.create_from_image(img)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.42, 0.55)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(30), 0)
	add_child(sun)

	# a Terra lá longe (as manchetes vêm dela depois)
	var earth := MeshInstance3D.new()
	var es := SphereMesh.new()
	es.radius = 4.0
	es.height = 8.0
	earth.mesh = es
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(0.25, 0.5, 0.95)
	em.emission_enabled = true
	em.emission = Color(0.1, 0.25, 0.6)
	earth.material_override = em
	earth.position = Vector3(-30, 22, -45)
	add_child(earth)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_U:
			_try_upgrade()
		elif event.physical_keycode == KEY_R:
			_try_buy_mouse()
		elif event.physical_keycode == KEY_DELETE and event.shift_pressed:
			_reset_game()


func _update_camera(t: float) -> void:
	var zoom: float = 1.0 + (rat.fat - 1.0) * 0.6
	# câmera nunca entra no buraco: fica acima da superfície original
	var base: Vector3 = moon.global_position + rat.up * moon.radius
	var target_pos: Vector3 = base + rat.up * 2.4 * zoom - rat.fwd * 2.4 * zoom
	cam.global_position = cam.global_position.lerp(target_pos, t)
	var shake_v := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.01
	cam.look_at(rat.global_position + rat.fwd * 0.9 + rat.up * 0.3 + shake_v, rat.up)


func _process(delta: float) -> void:
	elapsed += delta
	shake = maxf(0.0, shake - delta * 30.0)
	_update_camera(1.0 - exp(-6.0 * delta))
	hud.text = "Queijo: %d g   %s (nv %d)   Mordidas %d   %d:%02d" % [
		int(cheese), TOOTH[tooth].name, tooth + 1, bites, int(elapsed) / 60, int(elapsed) % 60]
	if tooth + 1 < TOOTH.size():
		var nxt: Dictionary = TOOTH[tooth + 1]
		upgrade_btn.text = "%s  %d g  [U]" % [nxt.name, nxt.cost]
		upgrade_btn.disabled = cheese < nxt.cost
		# pisca quando dá pra comprar
		upgrade_btn.modulate = Color(1, 1, 0.6) if cheese >= nxt.cost and int(elapsed * 3.0) % 2 == 0 else Color.WHITE
	else:
		upgrade_btn.text = "Dente máximo!"
		upgrade_btn.disabled = true
	if mice.size() < MAX_MICE:
		var mc := _mouse_cost()
		mouse_btn.text = "Ratinho %d/%d  %d g  [R]" % [mice.size() + 1, MAX_MICE, int(mc)]
		mouse_btn.disabled = cheese < mc
	else:
		mouse_btn.text = "Ratinhos: %d (máx)" % MAX_MICE
		mouse_btn.disabled = true
	# JSON a cada 3 s (barato); PNG da lua só a cada 12 s (mais pesado)
	_save_t += delta
	_map_save_t += delta
	if _save_t >= 3.0:
		_save_game(_map_save_t >= 12.0)
	# passinhos: ritmo acompanha a velocidade
	if rat.speed_now > 0.05:
		_step_t += delta * (3.0 + rat.speed_now * 6.0)
		if _step_t >= 1.0:
			_step_t = 0.0
			step_player.stream = STEPS.pick_random()
			step_player.pitch_scale = randf_range(0.9, 1.15) / sqrt(rat.fat)
			step_player.play()
	_news_t += delta
	if _news_t > 0.5:
		_news_t = 0.0
		news.check(eaten, tooth, mice.size(), deepest_layer)
	toast_t = maxf(0.0, toast_t - delta)
	toast.modulate.a = clampf(toast_t * 2.0, 0.0, 1.0)
	flash.color.a = maxf(0.0, flash.color.a - delta * 2.5)
	if elapsed >= TEST_SECONDS:
		test_label.text = "60 s! Ainda quer morder? Anota o que sentiu antes de fechar."
	else:
		test_label.text = "W/S anda  A/D gira  ESPAÇO morde  U dente  R ratinho   |   celular: joystick esq., NHAC dir."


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
	players[0].volume_db = vol
	players[0].play()


func _on_bit(dir: Vector3) -> void:
	var t: Dictionary = TOOTH[tooth]
	var res: Dictionary = moon.bite(dir, t.radius * rat.fat * 0.8, t.power, t.cap)
	if res["empty"] or res["hard"]:
		_play(CLACK, randf_range(0.95, 1.1), -6.0)
		shake = 1.5
		if res["hard"] and toast_t <= 0.0:
			_toast("Duro demais! Precisa de dente melhor", 1.4)
		return
	bites += 1
	var layer: int = res["layer"]
	deepest_layer = maxi(deepest_layer, layer)
	_play(NHAC.pick_random(), LAYER_PITCH[layer] * randf_range(0.93, 1.07), 0.0)
	if LAYER_CRUNCH[layer] > -50.0:
		_play(CRUNCH.pick_random(), randf_range(0.9, 1.2), LAYER_CRUNCH[layer])
	if LAYER_CREAM[layer] > -50.0:
		_play(CREAM.pick_random(), randf_range(0.85, 1.1), LAYER_CREAM[layer])
	eaten += res["eaten"]
	cheese += res["eaten"]
	rat.grow(res["eaten"])
	rat.lunge()
	if bites % BITES_PER_GLUP == 0:
		# engole: "glup" + rato incha um tiquinho
		get_tree().create_timer(0.22).timeout.connect(func():
			_play(GLUP, randf_range(0.92, 1.08) / sqrt(rat.fat), -2.0)
			rat.gulp())
	shake = 3.0 + layer * 1.5
	crumbs.global_position = moon.global_position + dir * moon.surface_r(dir)
	crumbs.direction = Vector3.ZERO
	crumbs.gravity = -dir * 6.0
	# migalhas saem pra "cima" local (pra fora da lua)
	crumbs.global_basis = Basis(Quaternion(Vector3.UP, dir))
	crumbs.direction = Vector3.UP
	crumbs.color = moon.LAYER_COLORS[layer]
	crumbs.restart()


func _toast(msg: String, secs: float) -> void:
	toast.text = msg
	toast_t = secs


func _try_upgrade() -> void:
	if tooth + 1 >= TOOTH.size():
		return
	var nxt: Dictionary = TOOTH[tooth + 1]
	if cheese < nxt.cost:
		_toast("Falta queijo: %d g" % int(nxt.cost - cheese), 1.0)
		return
	cheese -= nxt.cost
	tooth += 1
	_play(UPGRADE, 1.0, -2.0)
	flash.color.a = 0.55
	shake = 6.0
	rat.lunge()
	_toast("%s!" % nxt.name, 2.0)


# ---------- ratinhos idle ----------

func _mouse_cost() -> float:
	return MOUSE_COST_BASE * pow(MOUSE_COST_MULT, mice.size())


func _spawn_mouse(up_dir: Vector3, fwd_dir: Vector3) -> void:
	var m = preload("res://scripts/3d/rat3d.gd").new()
	m.ai = true
	m.fat = 0.5
	m.fur_color = MOUSE_FURS[mice.size() % MOUSE_FURS.size()]
	m.moon = moon
	add_child(m)
	m.place(up_dir, fwd_dir)
	m.bit.connect(_on_mouse_bit.bind(m))
	var sp := AudioStreamPlayer3D.new()
	sp.name = "Voice"
	sp.unit_size = 2.5
	sp.max_db = -6.0
	sp.volume_db = -8.0
	m.add_child(sp)
	mice.append(m)


func _try_buy_mouse() -> void:
	if mice.size() >= MAX_MICE:
		return
	var c := _mouse_cost()
	if cheese < c:
		_toast("Falta queijo: %d g" % int(c - cheese), 1.0)
		return
	cheese -= c
	# nasce do lado do rato
	_spawn_mouse((rat.up + rat.fwd.cross(rat.up) * 0.15).normalized(), rat.fwd)
	_play(UPGRADE, 1.4, -6.0)
	_toast("Um ratinho veio ajudar!", 1.6)
	_save_game()


func _on_mouse_bit(dir: Vector3, m: Node3D) -> void:
	var cap: float = TOOTH[tooth].cap
	var res: Dictionary = moon.bite(dir, 0.22, 0.25, cap)
	if res["empty"] or res["hard"]:
		return
	m.lunge()
	cheese += res["eaten"]
	eaten += res["eaten"]
	# som 3D: agudinho, vem do lado onde o ratinho está
	var sp: AudioStreamPlayer3D = m.get_node("Voice")
	sp.stream = NHAC.pick_random()
	sp.pitch_scale = 1.45 * randf_range(0.93, 1.07)
	sp.play()


# ---------- save local ----------

func _save_game(with_map := true) -> void:
	_save_t = 0.0
	var data := {
		"version": 1,
		"cheese": cheese, "eaten": eaten, "tooth": tooth, "bites": bites,
		"rat": rat.state(),
		"mice": mice.map(func(m): return m.state()),
		"saved_at": Time.get_unix_time_from_system(),
		"deepest_layer": deepest_layer,
		"news_seen": news.seen.keys(),
	}
	_store_write(SAVE_JSON, JSON.stringify(data, "\t"))
	if with_map and moon.unsaved:
		_map_save_t = 0.0
		_store_write(SAVE_MAP, Marshalls.raw_to_base64(moon.map_png()))


func _v3(a) -> Vector3:
	return Vector3(a[0], a[1], a[2]) if a is Array and a.size() == 3 else Vector3.UP


func _load_game() -> void:
	var txt := _store_read(SAVE_JSON)
	if txt == "":
		return
	var data = JSON.parse_string(txt)
	if not data is Dictionary:
		return
	cheese = float(data.get("cheese", 0.0))
	eaten = float(data.get("eaten", 0.0))
	tooth = clampi(int(data.get("tooth", 0)), 0, TOOTH.size() - 1)
	bites = int(data.get("bites", 0))
	deepest_layer = int(data.get("deepest_layer", 0))
	for id in data.get("news_seen", []):
		news.seen[str(id)] = true
	var map_b64 := _store_read(SAVE_MAP)
	if map_b64 != "":
		moon.load_map_png(Marshalls.base64_to_raw(map_b64))
	var r = data.get("rat", {})
	if r is Dictionary:
		rat.fat = float(r.get("fat", 1.0))
		rat.place(_v3(r.get("up")), _v3(r.get("fwd")))
	for md in data.get("mice", []):
		if md is Dictionary and mice.size() < MAX_MICE:
			_spawn_mouse(_v3(md.get("up")), _v3(md.get("fwd")))
	# ganho offline dos ratinhos
	var away := clampf(Time.get_unix_time_from_system() - float(data.get("saved_at", 0.0)), 0.0, OFFLINE_CAP)
	var gain := away * OFFLINE_RATE * mice.size()
	if gain >= 1.0:
		cheese += gain
		_toast("Seus ratinhos juntaram %d g enquanto você estava fora" % int(gain), 3.5)
	_update_camera(1.0)


func _reset_game() -> void:
	_store_write(SAVE_JSON, "")
	_store_write(SAVE_MAP, "")
	get_tree().reload_current_scene()


func _notification(what: int) -> void:
	# fechar a janela, trocar de app no celular ou de aba no navegador: salva
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if is_node_ready():
			_save_game()


# No navegador o sistema de arquivos do Godot nem sempre grava no IndexedDB antes de fechar a aba,
# então lá usamos localStorage (síncrono). PC/Android: arquivo em user://.
func _store_write(key: String, text: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{localStorage.setItem(%s,%s)}catch(e){}" % [JSON.stringify("moonch:" + key), JSON.stringify(text)], true)
		return
	var f := FileAccess.open(key, FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()


func _store_read(key: String) -> String:
	if OS.has_feature("web"):
		var v = JavaScriptBridge.eval("(function(){try{return localStorage.getItem(%s)||''}catch(e){return ''}})()" % JSON.stringify("moonch:" + key), true)
		return v if v is String else ""
	if not FileAccess.file_exists(key):
		return ""
	return FileAccess.get_file_as_string(key)
