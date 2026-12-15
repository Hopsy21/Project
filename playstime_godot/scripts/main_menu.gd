extends Node3D
## Hlavní menu PlaysTime – animovaná továrna +Plays Co. v pozadí
const FACTORY := preload("res://assets/models/Menu_Factory_Preview.glb")
const LOGO := preload("res://assets/ui/logo_plays.jpg")
const GAME_SCENE := "res://scenes/game_prototype.tscn"
const VERSION := "Ver. 0.2.0"
const MUSIC := preload("res://assets/audio/plays_theme.mp3")
var music: AudioStreamPlayer
var flicker: Array[OmniLight3D] = []
var beacons: Array[Node3D] = []

var cam: Camera3D
var sun: DirectionalLight3D
var car: Node3D
var t := 0.0
var intro := 0.0
var ui: Control
var main_box: VBoxContainer
var panels := {}
var fade: ColorRect
var fps_label: Label
var chapsel: Node
var world_env: Environment
var settings_layer: CanvasLayer
const SettingsScreen := preload("res://scripts/settings_screen.gd")
var vhs_mat: ShaderMaterial
var vhs_play: Label
var vhs_counter: Label
var credits_counter: Label
var credits_roll: VBoxContainer
var credits_t := 0.0
const VHS_FONT := preload("res://assets/ui/VHSMono.ttf")
const ChapterSelect := preload("res://scripts/chapter_select.gd")

func _ready() -> void:
	_build_world()
	_build_ui()
	get_tree().root.size_changed.connect(_layout)
	_layout()
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 1.2)

# ---------------- 3D SVĚT ----------------
func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#05060f")
	sm.sky_horizon_color = Color("#2a1838")
	sm.ground_horizon_color = Color("#1a1020")
	sm.ground_bottom_color = Color("#050408")
	sm.sun_curve = 0.05
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color("#1c1428")
	e.fog_density = 0.008
	e.glow_intensity = 1.2
	e.glow_bloom = 0.15
	e.glow_enabled = Settings.quality >= 1
	env.environment = e
	world_env = e
	e.adjustment_enabled = true; e.adjustment_brightness = Settings.brightness
	add_child(env)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 160, 0)
	sun.light_energy = 0.6
	sun.light_color = Color("#8fa8ff")  # měsíc
	sun.shadow_enabled = Settings.quality >= 1
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

	var f := FACTORY.instantiate()
	add_child(f)
	# statický kouř z GLB nahradíme animovanými částicemi
	for n in f.find_children("Smoke_Puff*", "", true, false): n.visible = false
	for n in f.find_children("Smoke_FX*", "", true, false): _add_smoke(n)
	for n in f.find_children("Lamp_Light*", "", true, false):
		var l := OmniLight3D.new(); l.light_color = Color("#ffe6b0"); l.omni_range = 14; l.light_energy = 4.0; l.shadow_enabled = false
		n.add_child(l)
	# auto: všechny díly Car_* dáme do jednoho uzlu a necháme ho jezdit po silnici
	car = Node3D.new(); f.add_child(car)
	for n in f.find_children("Car_*", "", true, false):
		if n is MeshInstance3D: n.reparent(car)

	_night_details(f)
	_add_stars()
	var st: AudioStreamMP3 = MUSIC.duplicate(); st.loop = true
	music = AudioStreamPlayer.new(); music.stream = st; music.bus = "Music"
	music.volume_db = 0.0 - 30.0
	add_child(music); music.play()
	create_tween().tween_property(music, "volume_db", 0.0, 3.0)

	cam = Camera3D.new()
	cam.fov = 62
	add_child(cam)
	cam.make_current()

func _glow_mat(c: Color, e := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e
	return m

func _night_details(f: Node) -> void:
	# svítící okna a vchod
	var warm := _glow_mat(Color("#a86a30"), 0.5)
	for n in f.find_children("Glass_Pane*", "", true, false): n.material_override = _glow_mat(Color("#c88a40"), 0.6)
	for n in f.find_children("Wing_Window_*", "", true, false):
		if n is MeshInstance3D and not String(n.name).contains("Frame"): n.material_override = warm
	var door := OmniLight3D.new(); door.light_color = Color("#ffbf70"); door.omni_range = 16; door.light_energy = 5; door.position = Vector3(0, 3, -3)
	add_child(door)
	# reflektor na ceduli
	var spot := SpotLight3D.new(); spot.position = Vector3(0, 7, -6); spot.light_energy = 12; spot.spot_range = 20; spot.spot_angle = 35
	spot.light_color = Color("#fff0c0"); add_child(spot); spot.look_at(Vector3(0, 14.4, 0))
	# osvětlení fasády ze země (jako v noci u továren)
	for x in [-26.0, -9.0, 9.0, 26.0]:
		var w := SpotLight3D.new(); w.position = Vector3(x, 0.4, -5); w.light_energy = 9; w.spot_range = 26; w.spot_angle = 40
		w.light_color = Color("#ffd9a0"); add_child(w); w.look_at(Vector3(x, 12, 0))
	# světla v pódiu pro maskoty
	var pod := SpotLight3D.new(); pod.position = Vector3(0, 9, -9); pod.light_energy = 10; pod.spot_range = 14; pod.spot_angle = 25; pod.light_color = Color("#ff6040")
	add_child(pod); pod.look_at(Vector3(0, 0, -3.5))
	# výstražná červená světla na komínech + oranžová záře z ústí
	for n in f.find_children("Smoke_FX*", "", true, false):
		var b := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.35; sm.height = 0.7
		b.mesh = sm; b.material_override = _glow_mat(Color("#ff2020"), 6.0); b.position = Vector3(2.3, -1.0, 0)
		n.add_child(b); beacons.append(b)
		var fire := OmniLight3D.new(); fire.light_color = Color("#ff7a2a"); fire.omni_range = 14; fire.light_energy = 6; fire.position = Vector3(0, 1.5, 0)
		n.add_child(fire); flicker.append(fire)
		_add_embers(n)

func _add_stars() -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := SphereMesh.new(); q.radius = 0.6; q.height = 1.2; q.radial_segments = 4; q.rings = 2
	q.material = _glow_mat(Color("#e8ecff"), 3.0); mm.mesh = q; mm.instance_count = 400
	var rng := RandomNumberGenerator.new(); rng.seed = 73
	for i in mm.instance_count:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.15, 1), rng.randf_range(-1, 1)).normalized()
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.4, 1.3)), d * 300.0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; add_child(mi)

func _add_embers(at: Node3D) -> void:
	var p := CPUParticles3D.new(); p.amount = 30 if Settings.quality > 0 else 10; p.lifetime = 3.0; p.preprocess = 3.0
	p.direction = Vector3(0.2, 1, 0); p.spread = 25; p.gravity = Vector3(0.4, 1.2, 0)
	p.initial_velocity_min = 1.5; p.initial_velocity_max = 3.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 1.2
	var m := BoxMesh.new(); m.size = Vector3(0.12, 0.12, 0.12); m.material = _glow_mat(Color("#ff8a2a"), 5.0); p.mesh = m
	var g := Gradient.new(); g.set_color(0, Color(1,1,1,1)); g.set_color(1, Color(1,0.3,0,0)); p.color_ramp = g
	at.add_child(p)

func _add_smoke(at: Node3D) -> void:
	var p := CPUParticles3D.new()
	var tower := String(at.name).contains("Tower")
	p.amount = 40 if Settings.quality > 0 else 16
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.direction = Vector3(0.35, 1, 0)
	p.spread = 12
	p.gravity = Vector3(0.6, 0.9, 0)
	p.initial_velocity_min = 1.5; p.initial_velocity_max = 2.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 3.0 if tower else 1.2
	var m := SphereMesh.new(); m.radius = 1.0; m.height = 2.0; m.radial_segments = 10; m.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.5, 0.6, 0.45) if tower else Color(0.35, 0.3, 0.32, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	p.mesh = m
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.6)); sc.add_point(Vector2(1, 3.2 if tower else 2.4))
	p.scale_amount_curve = sc
	var g := Gradient.new(); g.set_color(0, Color(1,1,1,0.9)); g.set_color(1, Color(1,1,1,0))
	p.color_ramp = g
	at.add_child(p)

func _process(dt: float) -> void:
	t += dt
	intro = minf(intro + dt / 4.0, 1.0)
	var k := ease(intro, -2.2)
	# pomalá „filmová“ kamera kolem vchodu, na začátku nájezd z dálky
	var orbit := Vector3(sin(t * 0.12) * 16.0, 3.2 + sin(t * 0.21) * 0.8, -33.0 + cos(t * 0.12) * 3.0)
	var start := Vector3(-6, 14, -62)
	if chapsel and chapsel.is_open(): pass
	else:
		cam.position = start.lerp(orbit, k)
		cam.look_at(Vector3(sin(t * 0.09) * 3.0, 10.5 - (1.0 - k) * 2.0, 6.0))
	# auto jede tam a zpět
	if car: car.position.x = fposmod(t * 9.0 + 40.0, 130.0) - 65.0
	for i in flicker.size(): flicker[i].light_energy = 5.0 + sin(t * 9.0 + i * 2.0) * 1.2 + randf() * 1.5
	var on := fmod(t, 1.6) < 0.5
	for b in beacons: b.visible = on
	if music: music.volume_db = move_toward(music.volume_db, 0.0, dt * 10.0) if intro >= 1.0 else music.volume_db
	var cred_open: bool = panels.has("credits") and panels["credits"].visible
	if vhs_play: vhs_play.visible = fmod(t, 1.4) < 0.9 and not cred_open; vhs_counter.visible = not cred_open; vhs_counter.text = _tape(t)
	if panels.has("credits") and panels["credits"].visible:
		credits_t += dt
		credits_counter.text = _tape(credits_t)
		var h: float = panels["credits"].size.y
		var total := credits_roll.get_combined_minimum_size().y
		credits_roll.size.x = panels["credits"].size.x - 4
		credits_roll.position.y = h - fmod(credits_t * 70.0, h + total + 40.0)
	if fps_label: fps_label.text = "%d fps" % Engine.get_frames_per_second()

# ---------------- UI ----------------
func _build_ui() -> void:
	var layer := CanvasLayer.new(); add_child(layer)
	ui = Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); layer.add_child(ui)

	var shade := TextureRect.new()
	var gt := GradientTexture2D.new(); var gr := Gradient.new()
	gr.set_color(0, Color(0.05,0.04,0.08,0.75)); gr.set_color(1, Color(0,0,0,0))
	gt.gradient = gr; gt.fill_to = Vector2(1, 0); gt.width = 64; gt.height = 8
	shade.texture = gt; shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE); shade.size.x = 620; shade.custom_minimum_size.x = 620
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)

	main_box = VBoxContainer.new()
	main_box.add_theme_constant_override("separation", 14)
	ui.add_child(main_box)
	var logo := TextureRect.new(); logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(340, 170)
	main_box.add_child(logo)
	var title := UIKit.label("PlaysTime", 54, Color("#ffd23f"), 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_box.add_child(title)
	var tw := create_tween().set_loops()
	title.pivot_offset = Vector2(170, 40)
	tw.tween_property(title, "scale", Vector2(1.05, 1.05), 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(title, "scale", Vector2.ONE, 1.2).set_trans(Tween.TRANS_SINE)

	_menu_button("PLAY", Color("#ffe600"), _play_pressed, 40)
	_menu_button("CHAPTERS", Color("#f4f1ea"), _open_chapters)
	_menu_button("SETTINGS", Color("#f4f1ea"), open_settings)
	_menu_button("CREDITS", Color("#f4f1ea"), func(): _open("credits"))
	if not OS.has_feature("web"):
		_menu_button("QUIT", Color("#d8433a"), func(): get_tree().quit(), 34, Color.WHITE)

	var ver := UIKit.label(VERSION, 30, Color("#1c1a24"), 0)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); ver.position = Vector2(-200, -60)
	ver.add_theme_color_override("font_color", Color.WHITE); ver.add_theme_constant_override("outline_size", 8)
	ui.add_child(ver)
	fps_label = UIKit.label("", 22); fps_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); fps_label.position = Vector2(24, -48)
	fps_label.visible = Settings.show_fps
	ui.add_child(fps_label)

	panels["credits"] = _credits_panel()

	chapsel = ChapterSelect.new(); add_child(chapsel); chapsel.setup(self, cam, ui)
	fade = ColorRect.new(); fade.color = Color(0,0,0,0); fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fade)
	_build_vhs()

func _build_vhs() -> void:
	var layer := CanvasLayer.new(); layer.layer = 20; add_child(layer)
	var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vhs_mat = ShaderMaterial.new(); vhs_mat.shader = preload("res://shaders/vhs.gdshader"); vhs_mat.set_shader_parameter("strength", _vhs_base())
	r.material = vhs_mat; layer.add_child(r)
	vhs_play = _vhs_label("PLAY ▶", 30); vhs_play.set_anchors_preset(Control.PRESET_TOP_RIGHT); vhs_play.position = Vector2(-330, 30)
	vhs_play.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(vhs_play)
	vhs_counter = _vhs_label("", 22); vhs_counter.set_anchors_preset(Control.PRESET_TOP_RIGHT); vhs_counter.position = Vector2(-330, 68)
	vhs_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(vhs_counter)
	vhs_glitch(1.0)

func _vhs_base() -> float:
	return [0.0, 0.45, 0.9][clampi(Settings.vhs, 0, 2)]

func open_settings() -> void:
	if settings_layer: return
	var lang := Settings.language
	settings_layer = CanvasLayer.new(); settings_layer.layer = 15; add_child(settings_layer)
	ui.visible = false
	var scr: Control = SettingsScreen.new(); settings_layer.add_child(scr)
	vhs_glitch(0.6)
	scr.changed.connect(_settings_changed)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tab="): scr.call_deferred("show_cat", int(a.substr(6)))
	scr.closed.connect(func():
		settings_layer.queue_free(); settings_layer = null; vhs_glitch(0.5); ui.visible = true
		if Settings.language != lang: get_tree().reload_current_scene())

func _settings_changed() -> void:
	if fps_label: fps_label.visible = Settings.show_fps
	if sun: sun.shadow_enabled = Settings.quality >= 1
	if world_env: world_env.adjustment_brightness = Settings.brightness
	if cam: cam.fov = Settings.g("fov") * 0.9
	if sun: sun.shadow_enabled = Settings.quality >= 1 and Settings.g("shadows") == 1
	if vhs_mat: vhs_mat.set_shader_parameter("strength", _vhs_base())

func vhs_glitch(amount := 0.6) -> void:
	if not vhs_mat: return
	Settings.sfx(Settings.SFX_ZAP, -6.0 + amount * 4.0)
	var tw := create_tween(); tw.tween_method(func(v): vhs_mat.set_shader_parameter("glitch", v), amount, 0.0, 0.45)

func _tape(sec: float) -> String:
	var s := int(sec)
	return "SP  %d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]

func _open_chapters() -> void:
	_close_panels(false)
	main_box.visible = false
	chapsel.open()

func chapter_select_closed() -> void:
	vhs_glitch(0.6)
	main_box.visible = true; main_box.modulate.a = 0.0
	create_tween().tween_property(main_box, "modulate:a", 1.0, 0.25)

func _menu_button(text: String, bg: Color, cb: Callable, size := 34, fg := Color("#24223a")) -> Button:
	# stejný styl jako výběr kapitol: tenký rámeček + VHS písmo
	var b := VUI.button(text, 380, 62, 30)
	if bg == Color("#ffe600"):   # PLAY zvýrazněné žlutě
		b.add_theme_color_override("font_color", VUI.YELLOW)
		b.add_theme_stylebox_override("normal", VUI.frame(Color(0.05, 0.05, 0.07, 0.55), VUI.YELLOW))
	b.pressed.connect(func(): Settings.vibrate(); cb.call())
	main_box.add_child(b)
	return b

func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	var need := main_box.get_combined_minimum_size().y
	var k := minf(1.0, (s.y - 30.0) / need)
	main_box.scale = Vector2(k, k)
	main_box.position = Vector2(maxf(40, s.x * 0.05), maxf(20, (s.y - need * k) * 0.5))
	for key in panels:
		var p: Control = panels[key]
		if key == "credits": p.size = s; p.position = Vector2.ZERO; continue
		p.size = Vector2(minf(760, s.x - 80), minf(620, s.y - 60))
		p.position = (s - p.size) / 2

func _panel(title: String) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(0.1, 0.09, 0.14, 0.94), 22, Color("#ffe600"), 3))
	p.visible = false
	ui.add_child(p)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); p.add_child(v)
	var h := UIKit.label(title, 42, Color("#ffe600")); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(h)
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var body := VBoxContainer.new(); body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16); sc.add_child(body)
	var back := UIKit.button("BACK", Color("#ffe600"))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_close_panels)
	v.add_child(back)
	return [p, body]

func _row(body: Control, text: String, ctrl: Control) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 20)
	var l := UIKit.label(text, 28); l.custom_minimum_size.x = 280; h.add_child(l)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl.custom_minimum_size.y = 56
	h.add_child(ctrl); body.add_child(h)

func _slider(v: float, min_v: float, max_v: float, cb: Callable) -> HSlider:
	var s := HSlider.new(); s.min_value = min_v; s.max_value = max_v; s.step = 0.05; s.value = v
	var grab := PlaceholderTexture2D.new(); grab.size = Vector2(36, 36)
	s.add_theme_icon_override("grabber", grab); s.add_theme_icon_override("grabber_highlight", grab)
	var tr := StyleBoxFlat.new(); tr.bg_color = Color("#3a3650"); tr.content_margin_top = 8; tr.content_margin_bottom = 8; tr.set_corner_radius_all(6)
	var fill := tr.duplicate(); fill.bg_color = Color("#ffe600")
	s.add_theme_stylebox_override("slider", tr); s.add_theme_stylebox_override("grabber_area", fill); s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.value_changed.connect(cb)
	return s

func _option(items: Array, sel: int, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	for it in items: o.add_item(it)
	o.selected = sel
	o.add_theme_font_override("font", UIKit.font); o.add_theme_font_size_override("font_size", 26)
	o.get_popup().add_theme_font_size_override("font_size", 30)
	o.item_selected.connect(cb)
	return o

func _check(on: bool, cb: Callable) -> CheckButton:
	var c := CheckButton.new(); c.button_pressed = on; c.toggled.connect(cb)
	return c

func _settings_panel() -> PanelContainer:
	var r := _panel("SETTINGS"); var body: Control = r[1]
	_row(body, "Volume", _slider(Settings.master_volume, 0, 1, func(v): Settings.master_volume = v; Settings.apply()))
	_row(body, "Music", _slider(Settings.music_volume, 0, 1, func(v): Settings.music_volume = v))
	_row(body, "Sensitivity", _slider(Settings.sensitivity, 0.2, 3, func(v): Settings.sensitivity = v))
	_row(body, "Graphics", _option(["Low", "Medium", "High"], Settings.quality,
		func(i): Settings.quality = i; Settings.apply(); sun.shadow_enabled = i >= 1))
	_row(body, "Show FPS", _check(Settings.show_fps, func(on): Settings.show_fps = on; fps_label.visible = on))
	_row(body, "Vibration", _check(Settings.vibration, func(on): Settings.vibration = on))
	_row(body, "Language", _option(["English", "Čeština", "Deutsch", "Русский", "Español"], maxi(0, Settings.LANGS.find(Settings.language)),
		func(i): Settings.set_language(Settings.LANGS[i]); Settings.save_settings(); get_tree().reload_current_scene()))
	return r[0]

func _chapters_panel() -> PanelContainer:
	var r := _panel("CHAPTERS"); var body: Control = r[1]
	var names := ["Chapter 1 – The Meow", "Chapter 2 – The Broken Twiny", "Chapter 3 – Sublevel Hopsy", "Chapter 4"]
	var soon := UIKit.label("All chapters coming soon", 26, Color("#ffe600")); soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; body.add_child(soon)
	for i in names.size():
		var b := UIKit.button(names[i], Color("#77748a"), Color("#24223a"), 28)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = true
		body.add_child(b)
	return r[0]

func _credits_panel() -> PanelContainer:
	# VHS kazeta s titulky: černý obraz, bílé písmo s rozjetými barvami, titulky jedou nahoru
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.02, 0.02, 0.05, 0.97); sb.border_color = Color("#3a3a46"); sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb); p.visible = false; ui.add_child(p)
	var root := Control.new(); root.clip_contents = true; p.add_child(root)
	var head := _vhs_label("▶ PLAY        CREDITS.VHS", 32); head.position = Vector2(28, 18); root.add_child(head)
	var ctr := _vhs_label("SP  0:00:00", 24); ctr.set_anchors_preset(Control.PRESET_TOP_RIGHT); ctr.position = Vector2(-210, 18); root.add_child(ctr)
	credits_counter = ctr
	var roll := VBoxContainer.new(); roll.add_theme_constant_override("separation", 14); root.add_child(roll)
	for line in [["+PLAYS CO.  PRESENTS", 40], ["", 20], ["P L A Y S T I M E", 86], ["", 60],
			["— CREATED BY —", 34], ["SELESTIA", 78], ["", 60],
			["— ORIGINAL BY —", 34], ["UNI", 72], ["&", 40], ["CREATE AND BUILD", 56], ["(UnnicPlay)", 42], ["", 60],
			["— CHARACTERS —", 34], ["MEOW", 50], ["TWINY", 50], ["HOPSY", 50], ["ROBO DOG", 50], ["THE PROTOTYPE", 50], ["", 60],
			["— CHAPTERS —", 34], ["CHAPTER 1 – THE MEOW", 40], ["CHAPTER 2 – THE BROKEN TWINY", 40], ["CHAPTER 3 – SUBLEVEL HOPSY", 40], ["CHAPTER 4 – COMING SOON", 40], ["", 60],
			["— MUSIC —", 34], ["+PLAYS THEME", 46], ["", 60],
			["— SPECIAL THANKS —", 34], ["EVERYONE WHO PLAYED", 42], ["AND SUPPORTED THE GAME", 42], ["", 60],
			["MADE WITH GODOT ENGINE", 36], ["", 30], ["© 1979 +PLAYS CO.", 34], ["ALL RIGHTS RESERVED", 28], ["", 90], ["THANK YOU FOR PLAYING", 54], ["", 40], ["■ END OF TAPE", 30]]:
		var l := _vhs_label(line[0], line[1]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; roll.add_child(l)
	credits_roll = roll
	var back := VUI.button("■ STOP", 180, 58, 28); back.alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); back.position = Vector2(-210, -78)
	back.pressed.connect(_close_panels); root.add_child(back)
	return p

func _vhs_label(text: String, size: int) -> Label:
	var l := Label.new(); l.text = text
	l.add_theme_font_override("font", VHS_FONT); l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("#f2f2f2"))
	l.add_theme_color_override("font_shadow_color", Color(1.0, 0.1, 0.3, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 3); l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.6, 1.0, 0.45)); l.add_theme_constant_override("outline_size", 2)
	return l

func _toast(msg: String) -> void:
	var l := UIKit.label(msg, 34, Color("#ffe600"), 10)
	ui.add_child(l)
	var s := get_viewport().get_visible_rect().size
	l.position = Vector2((s.x - l.get_combined_minimum_size().x) / 2 + 160, s.y * 0.78)
	var tw := create_tween(); tw.tween_interval(1.6); tw.tween_property(l, "modulate:a", 0.0, 0.5); tw.tween_callback(l.queue_free)

func _open(name: String) -> void:
	_close_panels(false)
	var p: Control = panels[name]
	p.visible = true; p.modulate.a = 0.0; p.scale = Vector2(0.9, 0.9); p.pivot_offset = p.size / 2
	var tw := create_tween().set_parallel()
	tw.tween_property(p, "modulate:a", 1.0, 0.2); tw.tween_property(p, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	main_box.visible = false
	vhs_glitch(0.5)
	if name == "credits":
		credits_t = 0.0
		vhs_mat.set_shader_parameter("strength", 0.0 if Settings.vhs == 0 else 1.1)

func _close_panels(show_main := true) -> void:
	for p in panels.values(): p.visible = false
	Settings.save_settings()
	if vhs_mat: vhs_mat.set_shader_parameter("strength", _vhs_base())
	if show_main and not (chapsel and chapsel.is_open()):
		main_box.visible = true; main_box.modulate.a = 0.0
		create_tween().tween_property(main_box, "modulate:a", 1.0, 0.2)

func _any_panel_open() -> bool:
	for p in panels.values():
		if p.visible: return true
	return false

func _start_game(chapter: int) -> void:
	get_tree().set_meta("chapter", chapter)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween(); tw.tween_property(fade, "color:a", 1.0, 0.6)
	tw.parallel().tween_property(music, "volume_db", -40.0, 0.6)
	tw.tween_callback(func(): get_tree().change_scene_to_file(GAME_SCENE))

# tlačítko Zpět na Androidu
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if settings_layer: settings_layer.queue_free(); settings_layer = null; ui.visible = true
		elif _any_panel_open(): _close_panels()
		elif chapsel.is_open(): chapsel.close()
		else: get_tree().quit()

# vývojářská pomůcka: godot --path . -- --shot=/cesta.png [--credits] [--chapter=1..4]
func _enter_tree() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--shot="):
			var p := a.substr(7)
			get_tree().create_timer(3.0).timeout.connect(func():
				if args.has("--credits"): _open("credits")
				if args.has("--settings"): open_settings()
				for b in args:
					if b.begins_with("--chapter="):
						_open_chapters(); chapsel.show_chapter(int(b.substr(10)) - 1)
				await get_tree().create_timer(5.0).timeout
				get_viewport().get_texture().get_image().save_png(p); get_tree().quit())

## spustí kapitolu přes loading screen
func start_chapter(n: int, mode := "new") -> void:
	if n > 2: _toast("Not available yet – coming soon!"); return
	if n == 2:
		var cfg := ConfigFile.new(); cfg.load("user://save.cfg")
		if mode == "continue":
			if not cfg.has_section("ch2"): _toast("No saved game yet"); return
			get_tree().set_meta("ch1_continue", true)
		elif cfg.has_section("ch2"): cfg.erase_section("ch2"); cfg.save("user://save.cfg")
	else:
		var C := preload("res://scripts/chapter1.gd")
		if mode == "continue":
			if not C.has_save(): _toast("No saved game yet"); return
			get_tree().set_meta("ch1_continue", true)
		else:
			C.clear_save()
	vhs_glitch(0.8)
	get_tree().set_meta("next_scene", "res://scenes/chapter%d.tscn" % n)
	var tw := create_tween(); tw.tween_property(music, "volume_db", -40.0, 0.5)
	tw.tween_callback(func(): get_tree().change_scene_to_file("res://scenes/loading.tscn"))


func _play_pressed() -> void:
	var cfg := ConfigFile.new(); cfg.load("user://save.cfg")
	if cfg.has_section("ch2"): start_chapter(2, "continue")
	elif cfg.get_value("progress", "chapter1_done", false) and not cfg.has_section("ch1"): start_chapter(2)
	else: start_chapter(1, "continue" if preload("res://scripts/chapter1.gd").has_save() else "new")
