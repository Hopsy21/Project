extends Control
## Načítací obrazovka: černé pozadí, animovaný domeček s kouřem a "Loading..."; scénu načítá na pozadí
const SHEET := preload("res://assets/ui/loading/factory_sheet.png")
const FRAMES := 36
const COLS := 6
const FW := 320
var target := "res://scenes/main_menu.tscn"
var atlas := AtlasTexture.new()
var label: Label
var t := 0.0
var min_time := 2.5
var done := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if get_tree().has_meta("next_scene"): target = get_tree().get_meta("next_scene")
	var bg := ColorRect.new(); bg.color = Color.BLACK; bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	# vpravo dole: "LOADING..." a hned za ním domeček
	var box := HBoxContainer.new(); box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 4)
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN; box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_right = -40; box.offset_bottom = -26
	add_child(box)
	label = VUI.lab("LOADING", 30, Color("#f2deb2"))
	label.add_theme_color_override("font_shadow_color", VUI.PURPLE)
	label.add_theme_constant_override("shadow_offset_x", 3); label.add_theme_constant_override("shadow_offset_y", 0)
	label.custom_minimum_size.x = 182; label.size_flags_vertical = Control.SIZE_SHRINK_END
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.custom_minimum_size.y = 44
	box.add_child(label)
	atlas.atlas = SHEET; atlas.region = Rect2(0, 0, FW, FW)
	var icon := TextureRect.new(); icon.texture = atlas; icon.custom_minimum_size = Vector2(130, 130)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(icon)
	var vhs := ColorRect.new(); vhs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); vhs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/vhs.gdshader"); m.set_shader_parameter("strength", [0.0, 0.45, 0.9][Settings.vhs])
	vhs.material = m; add_child(vhs)
	ResourceLoader.load_threaded_request(target)
	if OS.get_cmdline_user_args().has("--hold"): min_time = 999.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			var p := a.substr(7); min_time = 99.0
			get_tree().create_timer(1.6).timeout.connect(func(): get_viewport().get_texture().get_image().save_png(p); get_tree().quit())

func _process(dt: float) -> void:
	t += dt
	var f := int(t * 18.0) % FRAMES
	atlas.region = Rect2((f % COLS) * FW, (f / COLS) * FW, FW, FW)
	label.text = "LOADING" + ".".repeat(int(t * 2.5) % 4)
	if done: return
	var st := ResourceLoader.load_threaded_get_status(target)
	if st == ResourceLoader.THREAD_LOAD_LOADED and t >= min_time:
		done = true
		var scene: PackedScene = ResourceLoader.load_threaded_get(target)
		var tw := create_tween(); tw.tween_property(self, "modulate", Color.BLACK, 0.4)
		tw.tween_callback(func(): get_tree().change_scene_to_packed(scene))
	elif st == ResourceLoader.THREAD_LOAD_FAILED:
		done = true; get_tree().change_scene_to_file(target)
