extends Control
## Death screen: černá obrazovka, na které k hráči mluví ten, kdo ho zabil (titulky se píšou postupně)
const LINES := {
	"meow": ["MEOW", Color("#ffe14a"), [
		"Shhh... don't cry. The show is over now.",
		"You came back after all these years... just to see me?",
		"Stay. Forever. On my stage. Everyone stays."], ["15-meow-death-1", "16-meow-death-2", "17-meow-death-3"]],
	"twiny": ["TWINY", Color("#d94fb0"), [
		"Hehe... hehehe... did you hear the furnace singing?",
		"We were thrown into the fire too, you know.",
		"Now we are both broken. Isn't that fun?",
		"Come play again... we'll be waiting. Both of us."], ["18-ch2-21", "18-ch2-22", "18-ch2-23", "18-ch2-24"]],
	"electro_dog": ["ELECTRO DOG", Color("#5fdcef"), [
		"Good boy... good boy... GOOD BOY.",
		"Master said: guard the door. Nobody gets past.",
		"Bzzt... you should not have run, friend."]],
	"prototype": ["THE PROTOTYPE", Color("#e04a3a"), [
		"You think you are the first to come back here?",
		"They all thought they could save this place.",
		"I made them part of something bigger.",
		"Try again. I enjoy watching you fail."]],
	"prototype_system": ["PROTOTYPE'S SYSTEM", Color("#b07cff"), [
		"> ERROR. INTRUDER TERMINATED.",
		"> Subject returned in 2006. Subject should not have returned.",
		"> Restarting experiment...",
		"> Please remain calm. You are being recycled."]],
}
var killer := "meow"
var spk: Label
var sub: Label
var btns: VBoxContainer
var vhs_mat: ShaderMaterial
var idx := 0
var chars := 0.0
var hold := 0.0
var finished := false
var t := 0.0
var vp: AudioStreamPlayer
var voiced := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if get_tree().has_meta("killer"): killer = get_tree().get_meta("killer")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--death="): killer = a.substr(8)
	if not LINES.has(killer): killer = "meow"
	var bg := ColorRect.new(); bg.color = Color.BLACK; bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var d: Array = LINES[killer]
	spk = VUI.lab(d[0], 30, d[1]); spk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spk.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); spk.offset_left = -500; spk.offset_right = 500
	spk.offset_top = -250; spk.offset_bottom = -205; spk.modulate.a = 0.0; add_child(spk)
	sub = VUI.lab("", 34, Color("#f2deb2")); sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0)); sub.add_theme_constant_override("shadow_offset_y", 2)
	sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); sub.offset_left = -520; sub.offset_right = 520
	sub.offset_top = -200; sub.offset_bottom = -110; add_child(sub)
	btns = VBoxContainer.new(); btns.add_theme_constant_override("separation", 14)
	btns.set_anchors_and_offsets_preset(Control.PRESET_CENTER); btns.offset_left = -190; btns.offset_right = 190
	btns.offset_top = -90; btns.offset_bottom = 70; btns.modulate.a = 0.0; btns.visible = false; add_child(btns)
	var again := VUI.button("TRY AGAIN", 380, 66, 30); again.pressed.connect(_retry); btns.add_child(again)
	var menu := VUI.button("QUIT TO MENU", 380, 66, 30); menu.pressed.connect(_back); btns.add_child(menu)
	var vhs := ColorRect.new(); vhs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); vhs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vhs_mat = ShaderMaterial.new(); vhs_mat.shader = preload("res://shaders/vhs.gdshader")
	vhs_mat.set_shader_parameter("strength", [0.0, 0.45, 0.9][Settings.vhs]); vhs.material = vhs_mat; add_child(vhs)
	create_tween().tween_property(spk, "modulate:a", 1.0, 0.8).set_delay(1.0)
	Settings.vibrate(); Settings.sfx(Settings.SFX_ZAP)
	# test: --shot=PATH [--line=N | --end]
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--shot="):
			var n := 1
			for b in args: if b.begins_with("--line="): n = int(b.substr(7))
			if args.has("--end"): _finish(); btns.modulate.a = 1.0; spk.modulate.a = 0.0
			else: idx = n; chars = 999.0; spk.modulate.a = 1.0; t = 2.0
			await get_tree().create_timer(0.6).timeout
			get_viewport().get_texture().get_image().save_png(a.substr(7)); get_tree().quit()

func _process(delta: float) -> void:
	t += delta
	# lehký glitch v rytmu řeči
	vhs_mat.set_shader_parameter("glitch", 0.25 if fmod(t, 3.1) < 0.12 else 0.0)
	if finished or t < 1.6: return
	var lines: Array = LINES[killer][2]
	var line: String = tr(lines[idx])
	var d: Array = LINES[killer]
	if d.size() > 3 and voiced != idx and idx < d[3].size():
		voiced = idx
		if not vp: vp = AudioStreamPlayer.new(); vp.bus = "Voice"; add_child(vp)
		vp.stream = load("res://assets/audio/voice/" + d[3][idx] + ".mp3"); vp.play()
	if vp and vp.playing: hold = 0.0
	if chars < line.length():
		chars += delta * 28.0
	else:
		hold += delta
		if hold > 1.8: _next(); return
	sub.text = line.substr(0, int(chars))
	sub.visible_ratio = 1.0

func _next() -> void:
	hold = 0.0; chars = 0.0; idx += 1
	if vp: vp.stop()
	if idx >= LINES[killer][2].size(): _finish()

func _input(e: InputEvent) -> void:
	if finished: return
	if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
		var line: String = tr(LINES[killer][2][idx])
		if chars < line.length(): chars = line.length()
		else: _next()

func _finish() -> void:
	finished = true; sub.text = ""
	var tw := create_tween(); tw.tween_property(spk, "modulate:a", 0.0, 0.5)
	Settings.sfx(Settings.SFX_ZAP, -8.0); btns.visible = true; tw.tween_property(btns, "modulate:a", 1.0, 0.8)

func _back() -> void:
	if get_tree().has_meta("ch1_continue"): get_tree().remove_meta("ch1_continue")
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _retry() -> void:
	if get_tree().has_meta("retry_scene"):
		get_tree().change_scene_to_file(get_tree().get_meta("retry_scene"))
	else: _back()
