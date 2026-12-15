extends Node
## Globální nastavení – ukládá se do user://settings.cfg
const PATH := "user://settings.cfg"
var master_volume := 0.8
var music_volume := 0.7
var sensitivity := 1.0
var quality := 1          # 0 nízká, 1 střední, 2 vysoká
var show_fps := true
var vibration := true
const LANGS := ["en", "cs", "de", "ru", "es"]
var language := "en"
var vhs := 1               # VHS efekt: 0 vyp, 1 jemný, 2 silný
var brightness := 1.0
## další nastavení (uložená pod [extra])
const EXTRA_DEFAULTS := {
	"invert_y": 0, "gyro": 0, "gyro_sens": 0.5, "joy_size": 1.0, "joy_opacity": 0.6, "left_handed": 0, "crouch_toggle": 1,
	"res_scale": 0.8, "fps_limit": 1, "fov": 70.0, "shadows": 1, "head_bob": 1, "film_grain": 1, "colorblind": 0,
	"sfx_volume": 0.8, "voice_volume": 0.9, "ambience_volume": 0.7, "mute_background": 1,
	"subtitles": 1, "subtitle_size": 1, "subtitle_bg": 1,
	"difficulty": 1, "jumpscare": 2, "hints": 1, "crosshair": 1, "autosave": 1, "camera_shake": 1.0,
}
var extra := EXTRA_DEFAULTS.duplicate()
func g(k: String): return extra.get(k, EXTRA_DEFAULTS.get(k))
func s(k: String, v) -> void: extra[k] = v; apply()

const SFX_KLIK := preload("res://assets/audio/sfx/vhs_klik.wav")
const SFX_ZAP := preload("res://assets/audio/sfx/vhs_zap.mp3")
const SFX_PLAY := preload("res://assets/audio/sfx/vhs_pustena.mp3")
var _sfx: Array[AudioStreamPlayer] = []

func _ready() -> void:
	load_settings()
	apply()
	for a in OS.get_cmdline_user_args(): if a.begins_with("--lang="): set_language(a.trim_prefix("--lang="))
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 4:
		var p := AudioStreamPlayer.new(); p.bus = "SFX"; add_child(p); _sfx.append(p)
	# VHS cvaknutí na všechna tlačítka ve hře
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("no_sfx"):
		n.pressed.connect(func(): sfx(SFX_KLIK))

## přehraje UI zvuk (klik / zap / puštění kazety)
func sfx(stream: AudioStream, vol_db := 0.0) -> void:
	for p in _sfx:
		if not p.playing:
			p.stream = stream; p.volume_db = vol_db; p.play(); return
	_sfx[0].stream = stream; _sfx[0].volume_db = vol_db; _sfx[0].play()

func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK: return
	master_volume = c.get_value("audio", "master", master_volume)
	music_volume = c.get_value("audio", "music", music_volume)
	sensitivity = c.get_value("controls", "sensitivity", sensitivity)
	vibration = c.get_value("controls", "vibration", vibration)
	quality = c.get_value("video", "quality", quality)
	show_fps = c.get_value("video", "show_fps", show_fps)
	language = c.get_value("game", "language", language)
	TranslationServer.set_locale(language)
	vhs = c.get_value("video", "vhs", vhs)
	brightness = c.get_value("video", "brightness", brightness)
	for k in EXTRA_DEFAULTS: extra[k] = c.get_value("extra", k, EXTRA_DEFAULTS[k])

func save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "master", master_volume)
	c.set_value("audio", "music", music_volume)
	c.set_value("controls", "sensitivity", sensitivity)
	c.set_value("controls", "vibration", vibration)
	c.set_value("video", "quality", quality)
	c.set_value("video", "show_fps", show_fps)
	c.set_value("game", "language", language)
	c.set_value("video", "vhs", vhs)
	c.set_value("video", "brightness", brightness)
	for k in extra: c.set_value("extra", k, extra[k])
	c.save(PATH)

func _bus(name: String, vol: float) -> void:
	var i := AudioServer.get_bus_index(name)
	if i == -1:
		AudioServer.add_bus(); i = AudioServer.bus_count - 1; AudioServer.set_bus_name(i, name); AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(vol, 0.0001)))

func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	_bus("Music", music_volume); _bus("SFX", g("sfx_volume")); _bus("Voice", g("voice_volume")); _bus("Ambience", g("ambience_volume"))
	var vp := get_tree().root
	vp.scaling_3d_scale = clampf(g("res_scale") * (0.75 if quality == 0 else 1.0), 0.4, 1.0)
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(quality, 0, 2)]
	Engine.max_fps = [30, 60, 90, 120][clampi(g("fps_limit"), 0, 3)]

func _notification(what: int) -> void:
	if g("mute_background") == 1:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT: AudioServer.set_bus_mute(0, true)
		elif what == NOTIFICATION_APPLICATION_FOCUS_IN: AudioServer.set_bus_mute(0, false)

func vibrate(ms := 30) -> void:
	if vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

func tr_text(cs: String, en: String) -> String:
	return cs if language == "cs" else tr(en)

func set_language(l: String) -> void:
	language = l; TranslationServer.set_locale(l)

func reset_defaults() -> void:
	master_volume = 0.8; music_volume = 0.7; sensitivity = 1.0; quality = 1
	show_fps = true; vibration = true; vhs = 1; brightness = 1.0; extra = EXTRA_DEFAULTS.duplicate()
	apply(); save_settings()
