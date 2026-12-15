extends Control
## Úvod: WARNING (fotosenzitivita) -> GAME SAVING s VHS kazetou -> hlavní menu. Klepnutím se přeskočí.
var step := 0
var busy := false
var box: VBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Settings.sfx(Settings.SFX_PLAY)
	var bg := ColorRect.new(); bg.color = Color("#0b0b0e"); bg.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var vhs := ColorRect.new(); vhs.set_anchors_preset(Control.PRESET_FULL_RECT); vhs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/vhs.gdshader"); m.set_shader_parameter("strength", [0.0, 0.45, 0.9][Settings.vhs])
	box = VBoxContainer.new(); box.alignment = BoxContainer.ALIGNMENT_CENTER; box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 26); add_child(box)
	vhs.material = m; add_child(vhs)
	_show_warning()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			var p := a.substr(7)
			get_tree().create_timer(2.0).timeout.connect(func(): get_viewport().get_texture().get_image().save_png(p + "_warn.png"))
			get_tree().create_timer(9.5).timeout.connect(func(): get_viewport().get_texture().get_image().save_png(p + "_save.png"); get_tree().quit())

func _clear() -> void:
	for c in box.get_children(): c.queue_free()

func _center(l: Label, wrap_w := 0.0) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if wrap_w > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = wrap_w
	return l

func _show_warning() -> void:
	_clear(); step = 0
	box.add_child(_center(VUI.title("WARNING", 64)))
	var txt := "This game contains flashing lights, sudden loud sounds, jumpscares and VHS-style visual distortion that may affect players with photosensitive epilepsy or other sensitivities.\n\nIf you feel dizzy, sick or uncomfortable, stop playing and take a break. Play in a well-lit room, keep a healthy distance from the screen and take regular breaks.\n\nThe VHS effect can be turned off in SETTINGS > GRAPHICS."
	var l := _center(VUI.lab(txt, 22, Color("#d4d4dc"), VUI.bold), 1000.0); box.add_child(l)
	_fade_in(); _auto(7.0)

func _show_saving() -> void:
	_clear(); step = 1
	box.add_child(_center(VUI.title("GAME SAVING", 60)))
	var l := _center(VUI.lab("This game uses an Autosave feature to save your progress.\nDo not close the application or turn off your device while the tape icon is displayed.", 22, Color("#d4d4dc"), VUI.bold), 1000.0)
	box.add_child(l)
	var tape := TextureRect.new(); tape.texture = preload("res://assets/ui/icons/vhs_tape.png")
	tape.custom_minimum_size = Vector2(165, 95); tape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tape.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tape.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; box.add_child(tape)
	var tw := create_tween().set_loops(); tw.tween_property(tape, "modulate", Color(VUI.YELLOW, 1), 0.6); tw.tween_property(tape, "modulate", Color(VUI.ACCENT, 0.5), 0.6)
	_fade_in(); _auto(4.0)

func _fade_in() -> void:
	box.modulate.a = 0.0; create_tween().tween_property(box, "modulate:a", 1.0, 0.6)

func _auto(sec: float) -> void:
	var my := step
	get_tree().create_timer(sec).timeout.connect(func(): if step == my: _next())

func _next() -> void:
	if busy: return
	busy = true
	var tw := create_tween(); tw.tween_property(box, "modulate:a", 0.0, 0.4)
	await tw.finished
	busy = false
	if step == 0: _show_saving()
	else:
		get_tree().set_meta("next_scene", "res://scenes/main_menu.tscn")
		get_tree().change_scene_to_file("res://scenes/loading.tscn")

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed: _next()
