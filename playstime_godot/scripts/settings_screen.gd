extends Control
## Nastavení přes celou obrazovku: ikony kategorií, řádky „< hodnota >“, popis vpravo, BACK / RESET
signal closed
signal changed

var cat_title: Label
var rows_box: VBoxContainer
var info_t: Label
var info_d: Label
var tab_btns: Array[Button] = []
var cat := 0
var rows: Array = []
var sel := 0
var scroll: ScrollContainer

const CATS := [
	{"name": "CONTROLS", "icon": "controls"},
	{"name": "GRAPHICS", "icon": "graphics"},
	{"name": "AUDIO", "icon": "audio"},
	{"name": "GAMEPLAY", "icon": "gameplay"},
	{"name": "LANGUAGE", "icon": "language"},
]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# rozmazané ztmavené pozadí (3D scéna prosvítá)
	var blur := ColorRect.new(); blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new(); var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D s : hint_screen_texture, filter_linear_mipmap;
void fragment(){ vec3 c = textureLod(s, SCREEN_UV, 3.5).rgb; COLOR = vec4(c * 0.35 + vec3(0.02,0.025,0.04), 1.0); }"""
	sm.shader = sh; blur.material = sm
	var dark := ColorRect.new(); dark.color = Color(0.03, 0.035, 0.05, 0.9); dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dark); blur.queue_free()
	var root := Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(root)
	# ikony kategorií
	var tabs := HBoxContainer.new(); tabs.position = Vector2(90, 34); tabs.add_theme_constant_override("separation", 18); root.add_child(tabs)
	for i in CATS.size():
		var b := Button.new(); b.custom_minimum_size = Vector2(86, 86); b.expand_icon = true
		b.icon = load("res://assets/ui/icons/%s.png" % CATS[i].icon)
		b.add_theme_constant_override("icon_max_width", 60)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_stylebox_override("normal", VUI.frame(Color(0.05,0.05,0.08,0.5), Color(0.6,0.6,0.65,0.7)))
		b.add_theme_stylebox_override("hover", VUI.frame(Color(1,0.88,0.29,0.12), VUI.YELLOW))
		b.add_theme_stylebox_override("pressed", VUI.frame(Color(0.85,0.31,0.69,0.3), VUI.PURPLE))
		b.add_theme_stylebox_override("focus", VUI.frame(Color(0,0,0,0), VUI.YELLOW))
		var idx := i
		b.pressed.connect(func(): Settings.vibrate(); show_cat(idx))
		tabs.add_child(b); tab_btns.append(b)
	cat_title = VUI.title("CONTROLS", 70); cat_title.position = Vector2(110, 136); root.add_child(cat_title)
	var ln := VUI.line(560); ln.position = Vector2(0, 222); root.add_child(ln)
	var sc := ScrollContainer.new(); sc.position = Vector2(80, 244); sc.size = Vector2(740, 360)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; root.add_child(sc)
	rows_box = VBoxContainer.new(); rows_box.add_theme_constant_override("separation", 8); sc.add_child(rows_box)
	scroll = sc
	info_t = VUI.title("", 30); info_t.position = Vector2(830, 262); root.add_child(info_t)
	info_d = VUI.lab("", 22, Color("#c8c8d2"), VUI.bold); info_d.position = Vector2(830, 310)
	info_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; info_d.custom_minimum_size = Vector2(380, 120); root.add_child(info_d)
	# spodní lišta
	var bl := ColorRect.new(); bl.color = Color(1,1,1,0.25); bl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bl.position.y = -104; bl.size.y = 2; bl.offset_left = 40; bl.offset_right = -40; bl.offset_top = -104; bl.offset_bottom = -102; root.add_child(bl)
	var back := VUI.button("< BACK", 190, 62, 30); back.alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); back.position = Vector2(40, -88)
	back.pressed.connect(func(): Settings.vibrate(); Settings.save_settings(); closed.emit()); root.add_child(back)
	var rst := VUI.button("RESET TO DEFAULTS", 360, 62, 28); rst.alignment = HORIZONTAL_ALIGNMENT_CENTER
	rst.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); rst.position = Vector2(-400, -88)
	rst.pressed.connect(func(): Settings.vibrate(); Settings.reset_defaults(); changed.emit(); show_cat(cat)); root.add_child(rst)
	show_cat(0)

func show_cat(i: int) -> void:
	cat = i
	for k in tab_btns.size():
		tab_btns[k].modulate = Color(1,1,1,1) if k == i else Color(1,1,1,0.55)
	cat_title.text = CATS[i].name
	for c in rows_box.get_children(): c.queue_free()
	rows.clear()
	var OO := ["OFF", "ON"]
	match i:
		0:
			_slider("CAMERA SENSITIVITY", "Adjust how fast the camera turns when you drag the screen.", 0.2, 3.0,
				func(): return Settings.sensitivity, func(v): Settings.sensitivity = v)
			_ex_choice("INVERT CAMERA Y", "Invert up/down camera movement.", OO, "invert_y")
			_ex_choice("ENABLE GYROSCOPE", "Aim and look around by tilting your phone.", OO, "gyro")
			_ex_slider("GYROSCOPE SENSITIVITY", "How strongly tilting the phone moves the camera.", 0.1, 1.0, "gyro_sens")
			_ex_slider("JOYSTICK SIZE", "Size of the on-screen movement joystick.", 0.6, 1.6, "joy_size")
			_ex_slider("BUTTON OPACITY", "Transparency of the on-screen buttons.", 0.2, 1.0, "joy_opacity")
			_ex_choice("LEFT-HANDED LAYOUT", "Swap the joystick and the action buttons.", OO, "left_handed")
			_ex_choice("CROUCH MODE", "Hold the button to crouch, or tap to toggle.", ["HOLD", "TOGGLE"], "crouch_toggle")
			_choice("VIBRATION", "Short vibration when pressing buttons and during jumpscares.", OO,
				func(): return 1 if Settings.vibration else 0, func(v): Settings.vibration = v == 1)
		1:
			_choice("GRAPHICS QUALITY", "Overall quality preset. Lower runs smoother on older phones.", ["LOW", "MEDIUM", "HIGH"],
				func(): return Settings.quality, func(v): Settings.quality = v; Settings.apply())
			_ex_slider("RESOLUTION SCALE", "Render resolution of the 3D world. Lower = faster, blurrier.", 0.4, 1.0, "res_scale")
			_ex_choice("FPS LIMIT", "Maximum frames per second. Higher uses more battery.", ["30", "60", "90", "120"], "fps_limit")
			_ex_slider("FIELD OF VIEW", "How wide the camera sees (in degrees).", 55.0, 95.0, "fov", true)
			_ex_choice("SHADOWS", "Real-time shadows from lamps and the moon.", OO, "shadows")
			_choice("VHS EFFECT", "Strength of the old VHS tape look (scanlines, noise, colour bleed).", ["OFF", "SOFT", "STRONG"],
				func(): return Settings.vhs, func(v): Settings.vhs = v)
			_ex_choice("FILM GRAIN", "Subtle noise over the picture.", OO, "film_grain")
			_ex_choice("HEAD BOB", "Camera moves slightly while walking.", OO, "head_bob")
			_ex_slider("CAMERA SHAKE", "Strength of camera shake during chases and jumpscares.", 0.0, 1.0, "camera_shake")
			_slider("BRIGHTNESS", "Make the dark factory easier – or harder – to see.", 0.5, 1.5,
				func(): return Settings.brightness, func(v): Settings.brightness = v)
			_ex_choice("COLOURBLIND MODE", "Adjust colours for colour vision deficiency.", ["OFF", "PROTANOPIA", "DEUTERANOPIA", "TRITANOPIA"], "colorblind")
			_choice("SHOW FPS", "Show the frame counter in the corner.", OO,
				func(): return 1 if Settings.show_fps else 0, func(v): Settings.show_fps = v == 1)
		2:
			_slider("MASTER VOLUME", "Volume of everything in the game.", 0.0, 1.0,
				func(): return Settings.master_volume, func(v): Settings.master_volume = v; Settings.apply())
			_slider("MUSIC VOLUME", "Volume of the menu and game music.", 0.0, 1.0,
				func(): return Settings.music_volume, func(v): Settings.music_volume = v; Settings.apply())
			_ex_slider("SOUND EFFECTS", "Footsteps, doors, machines and weapons.", 0.0, 1.0, "sfx_volume")
			_ex_slider("VOICES", "Tapes, announcements and characters.", 0.0, 1.0, "voice_volume")
			_ex_slider("AMBIENCE", "Background hum, wind and factory noises.", 0.0, 1.0, "ambience_volume")
			_ex_choice("MUTE IN BACKGROUND", "Silence the game when you switch to another app.", OO, "mute_background")
		3:
			_ex_choice("DIFFICULTY", "How aggressive the toys are and how much help you get.", ["EASY", "NORMAL", "HARD"], "difficulty")
			_ex_choice("JUMPSCARE INTENSITY", "Tone down the loud sounds and flashes of jumpscares.", ["LOW", "MEDIUM", "FULL"], "jumpscare")
			_ex_choice("HINTS", "Show objective hints when you are stuck.", OO, "hints")
			_ex_choice("CROSSHAIR", "Small dot in the middle of the screen.", ["OFF", "DOT", "CROSS"], "crosshair")
			_ex_choice("AUTOSAVE", "Save automatically at checkpoints (tape icon).", OO, "autosave")
		4:
			_choice("LANGUAGE", "Language of menus and subtitles.", ["ENGLISH", "ČEŠTINA", "DEUTSCH", "РУССКИЙ", "ESPAÑOL"],
				func(): return maxi(0, Settings.LANGS.find(Settings.language)), func(v): Settings.set_language(Settings.LANGS[v]))
			_ex_choice("SUBTITLES", "Show subtitles for voices and tapes.", OO, "subtitles")
			_ex_choice("SUBTITLE SIZE", "Size of the subtitle text.", ["SMALL", "MEDIUM", "LARGE"], "subtitle_size")
			_ex_choice("SUBTITLE BACKGROUND", "Dark box behind subtitles for readability.", OO, "subtitle_bg")
	_select(0)

func _ex_choice(name: String, desc: String, opts: Array, key: String) -> void:
	_choice(name, desc, opts, func(): return int(Settings.g(key)), func(v): Settings.s(key, v))

func _ex_slider(name: String, desc: String, mn: float, mx: float, key: String, raw := false) -> void:
	_slider(name, desc, mn, mx, func(): return float(Settings.g(key)), func(v): Settings.s(key, v), raw)

func _row_base(name: String, desc: String) -> Array:
	var idx := rows.size()
	var wrap := HBoxContainer.new(); wrap.add_theme_constant_override("separation", 0)
	var bar := ColorRect.new(); bar.custom_minimum_size = Vector2(8, 62); bar.color = VUI.PURPLE; wrap.add_child(bar)
	var p := PanelContainer.new(); p.custom_minimum_size = Vector2(680, 62); wrap.add_child(p)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); p.add_child(h)
	var l := VUI.lab(name, 21); l.custom_minimum_size.x = 300; l.clip_text = true; l.size_flags_horizontal = 0; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; h.add_child(l)
	rows_box.add_child(wrap)
	var r := {"wrap": wrap, "bar": bar, "panel": p, "h": h, "label": l, "name": name, "desc": desc}
	rows.append(r)
	p.gui_input.connect(func(e): if (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed): _select(idx))
	p.mouse_entered.connect(func(): _select(idx))
	return [r, h]

func _arrow(txt: String, cb: Callable, idx: int) -> Button:
	var b := Button.new(); b.text = txt; b.flat = true; b.custom_minimum_size = Vector2(52, 52)
	b.add_theme_font_override("font", VUI.bold); b.add_theme_font_size_override("font_size", 34)
	b.add_theme_color_override("font_color", Color.WHITE); b.add_theme_color_override("font_hover_color", VUI.YELLOW)
	b.add_theme_color_override("font_pressed_color", VUI.ACCENT)
	b.pressed.connect(func(): Settings.vibrate(15); _select(idx); cb.call())
	return b

func _slider(name: String, desc: String, mn: float, mx: float, getter: Callable, setter: Callable, raw := false) -> void:
	var r: Array = _row_base(name, desc); var h: HBoxContainer = r[1]; var idx := rows.size() - 1
	var s := HSlider.new(); s.min_value = mn; s.max_value = mx; s.step = (mx - mn) / 20.0; s.value = getter.call()
	s.custom_minimum_size = Vector2(170, 40); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tr := StyleBoxFlat.new(); tr.bg_color = Color(1,1,1,0.25); tr.content_margin_top = 3; tr.content_margin_bottom = 3
	var fill := StyleBoxFlat.new(); fill.bg_color = VUI.ACCENT; fill.content_margin_top = 3; fill.content_margin_bottom = 3
	var g := GradientTexture2D.new(); var gr := Gradient.new(); gr.set_color(0, VUI.YELLOW); gr.set_color(1, VUI.YELLOW); g.gradient = gr
	g.width = 26; g.height = 26; g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1, 0.5)
	gr.set_offset(1, 0.98); gr.add_point(0.99, Color(1,1,1,0))
	s.add_theme_stylebox_override("slider", tr); s.add_theme_stylebox_override("grabber_area", fill); s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.add_theme_icon_override("grabber", g); s.add_theme_icon_override("grabber_highlight", g)
	var pct := VUI.lab("", 24); pct.custom_minimum_size.x = 72; pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var upd := func(v: float): pct.text = ("%d°" % roundi(v)) if raw else ("%d%%" % roundi(v * 100.0))
	upd.call(s.value)
	s.value_changed.connect(func(v): setter.call(v); upd.call(v); _select(idx); changed.emit())
	h.add_child(_arrow("<", func(): s.value -= s.step, idx)); h.add_child(s); h.add_child(pct); h.add_child(_arrow(">", func(): s.value += s.step, idx))

func _choice(name: String, desc: String, opts: Array, getter: Callable, setter: Callable) -> void:
	var r: Array = _row_base(name, desc); var h: HBoxContainer = r[1]; var idx := rows.size() - 1
	var val := VUI.lab(opts[getter.call()], 24); val.custom_minimum_size.x = 230; val.clip_text = true; val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var step := func(d: int):
		var v: int = (int(getter.call()) + d + opts.size()) % opts.size()
		setter.call(v); val.text = opts[v]; changed.emit()
	h.add_child(_arrow("<", func(): step.call(-1), idx)); h.add_child(val); h.add_child(_arrow(">", func(): step.call(1), idx))

func _select(i: int) -> void:
	sel = i
	for k in rows.size():
		var r: Dictionary = rows[k]; var on := k == i
		r.bar.color = VUI.PURPLE if on else Color(0,0,0,0)
		r.panel.add_theme_stylebox_override("panel", VUI.frame(Color(1,1,1,0.10), VUI.YELLOW) if on else VUI.frame(Color(0,0,0,0), Color(0,0,0,0)))
		r.label.add_theme_color_override("font_color", Color.WHITE if on else VUI.TXT)
	if rows.size() > 0:
		info_t.text = rows[i].name; info_d.text = rows[i].desc
