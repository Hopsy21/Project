extends "res://scripts/chapter1.gd"
## KAPITOLA 2 – THE BROKEN TWINY
## Intro: z generátorovny kapitoly 1 projdeme dveřmi do výrobního křídla,
## seberem Flare MK (prohlídka), novinka: 2 zbraně + tlačítko ⇄ SWITCH (animované přepnutí).

const SAVE2 := "user://save.cfg"
var weapon := "electro"          # aktuální zbraň: electro / flare
var has_flare := false
var flare_ammo := 0
var flare_gun: Node3D
var electro_gun: Node3D
var switch_btn: Button
var ammo_label: Label
var switching := false
var flares := []                 # [node, light, vel, ttl, landed]
var flare_pickup: Node3D
var gen_room: Node3D
var gen_door: Node3D
var twiny_glimpse: Node3D

const VOICES2 := {
	"The generators are running again... the door is open.": "18-ch2-01",
	"Smells like burnt plastic in here.": "18-ch2-02",
	"Wait... I know you! You were here before... in 1990!": "18-ch2-03",
	"Everyone else is gone. But you came back. I'll help you!": "18-ch2-04",
	"The train at the station still works. Go, I'll meet you there!": "18-ch2-05",
	"No... NO! Get away from me! Not the fire!": "18-ch2-06",
	"You were never supposed to help it.": "18-ch2-07",
	"Twiny?! I have to get to that train!": "18-ch2-08",
	"The door slammed shut behind me!": "18-ch2-09",
	"It's locked.": "18-ch2-10",
	"You left me... He burned me... because of YOU!": "18-ch2-11",
	"Now we are both broken. Isn't that fun?": "18-ch2-12",
	"AAAH! It burns again!": "18-ch2-13",
	"Stop it! STOP IT!": "18-ch2-14",
	"Why are you doing this?!": "18-ch2-15",
	"I wanted to help you!": "18-ch2-16",
	"I... just... wanted... a friend...": "18-ch2-17",
	"It's moving... where does this tunnel even go?": "18-ch2-18",
	"It's going faster... too fast!": "18-ch2-19",
	"The brakes don't work! HOLD ON!": "18-ch2-20"
}

func _init() -> void:
	voices = VOICES.merged(VOICES2, true)
	map_path = "res://assets/models/Chapter2_merged.glb"
	markers_path = "res://assets/models/chapter2_markers.json"

func _ready() -> void:
	super._ready()
	ammo_label = VUI.lab("", 22, Color("#ff8a2a")); ammo_label.visible = false
	_corner(ammo_label, Settings.g("left_handed") != 1, Vector2(-250, -64)); hud.get_child(0).add_child(ammo_label)
	_build_switch_btn()
	for l in hud.get_child(0).get_children(): if l is Label and l.text.contains("CH.1"): l.text = "PLAY ▶   CH.2"
	for n in ["Twiny_Greet"]:
		twiny_glimpse = load("res://assets/models/%s.glb" % n).instantiate(); add_child(twiny_glimpse)
		twiny_glimpse.position = _mpos("Playroom_Enemy_Spawn", Vector3(6, 0, 128)); twiny_glimpse.scale = Vector3.ONE * 0.62
		twiny_glimpse.rotation.y = PI; twiny_glimpse.visible = false

# ---------------------------------------------------------------- svět
func _scan_map() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(markers_path))
	for k in data.markers: var v: Array = data.markers[k]; mk[k] = Vector3(v[0], v[1], v[2])
	for n in map.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name)
		if nm.begins_with("Col_"): n.create_trimesh_collision(); n.visible = false
		elif nm.begins_with("FlareMK") or nm.begins_with("FlareAmmo_"): pass
		elif nm.begins_with("M_"): pass
		elif nm.begins_with("ClosingDoor_") and nm.contains("Shutter"):
			n.position.y += 4.2          # rolety začínají nahoře (otevřené)
		else: n.create_trimesh_collision()
	# Flare MK z podstavce v laboratoři bereme už na začátku → schovat originál
	for n in map.find_children("FlareMK*", "MeshInstance3D", true, false):
		if not String(n.name).begins_with("FlareMK_Pedestal") and not String(n.name).begins_with("FlareMK_Sign"): n.visible = false
	# noční světla po trase (mapa má málo lamp)
	for z in range(6, 216, 14):
		var l := OmniLight3D.new(); add_child(l); l.global_position = Vector3(randf_range(-3, 3), 4.6, z)
		l.light_color = Color("#ffcf9a") if z < 108 or z > 140 else Color("#ff9ad8"); l.omni_range = 7.0; l.light_energy = 0.35; lamp_lights.append(l)
	var inc := OmniLight3D.new(); add_child(inc); inc.global_position = Vector3(0, 2, 30); inc.light_color = Color("#ff6a20"); inc.omni_range = 12; inc.light_energy = 0.8

func _meow() -> void:
	meow = null   # v kapitole 2 Meow není

func _setup_interacts() -> void:
	# Flare MK na bedně hned za dveřmi
	var fp := Vector3(1.6, 0.0, 7.0)
	var crate := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.0, 0.9, 0.8); crate.mesh = bm
	var cm := StandardMaterial3D.new(); cm.albedo_color = Color("#6b4a2a"); cm.roughness = 1.0; crate.material_override = cm
	add_child(crate); crate.position = fp + Vector3(0, 0.45, 0); crate.create_trimesh_collision()
	flare_pickup = load("res://assets/models/W2_FlareMK.glb").instantiate(); add_child(flare_pickup)
	flare_pickup.position = fp + Vector3(0, 0.95, 0); flare_pickup.rotation = Vector3(0, 0.6, PI / 2); flare_pickup.scale = Vector3.ONE * 2.2
	var gl := OmniLight3D.new(); gl.light_color = Color("#ff7a2a"); gl.light_energy = 0.9; gl.omni_range = 2.2; flare_pickup.add_child(gl); gl.position.y = 0.3
	_add_interact(fp + Vector3(0, 1.0, 0), "TAKE FLARE MK", func(): _give_flare(true), 3.0)
	for i in [1, 2, 3]:
		var k := "FlareAmmo_%d_Pickup" % i
		if mk.has(k):
			var idx: int = i
			_add_interact(mk[k] + Vector3(0, 0.3, 0), "PICK UP", func(): _ammo_pickup(idx), 2.4)
	# pojistka: východ z herny je zamčený, dokud nevložíme pojistku
	_add_interact(_mpos("Fuse_Box_Interact", Vector3(4.6, 1.5, 139.4)), "LOCKED", func(): _fuse_box(), 2.6, false); fuse_it = interacts.back()
	_add_interact(_mpos("Fuse_Pickup", Vector3(-17.4, 0.9, 122.2)), "PICK UP", func(): _take_fuse(), 2.4)
	_add_interact(_mpos("VHS2_Pickup", Vector3(9, 0.85, 97.3)), "PLAY TAPE", func(): _play_tape2(), 2.4)
	for k in mk.keys():
		if String(k).begins_with("FakeDoor_Locked_"):
			_add_interact(mk[k] + Vector3(0, 0.3, 0), "LOCKED", func(): _subtitle("", "It's locked.", 1.5), 2.2, false)

func _ammo_pickup(i: int) -> void:
	for n in map.find_children("FlareAmmo_%d_*" % i, "MeshInstance3D", true, false): n.visible = false
	flare_ammo += 2; _update_ammo(); _toast("+2 FLARE")

var fuse_it
var has_fuse := false
var fuse_done := false
func _take_fuse() -> void:
	has_fuse = true
	for n in map.find_children("Fuse_Item*", "MeshInstance3D", true, false): n.visible = false
	inv_items.append(["FUSE", "A big old fuse. There is a fuse box by the exit of the playroom.", Color("#ffe14a")])
	_toast("NEW ITEM:  FUSE"); _objective("Put the fuse into the fuse box.")
	if fuse_it: fuse_it.text = "INSERT FUSE"

func _fuse_box() -> void:
	if fuse_done: return
	if not has_fuse:
		_subtitle("", "No power... the fuse is missing.", 2.5); _objective("Find a fuse in the playroom."); return
	fuse_done = true; if fuse_it: fuse_it.on = false
	inv_items = inv_items.filter(func(it): return it[0] != "FUSE")
	Settings.sfx(Settings.SFX_ZAP, -4.0); _sparks(_mpos("Fuse_Box_Interact", Vector3(4.6, 1.5, 139.4)), Color("#ffe14a"), 30, 0.3); shake = 0.3
	for n in map.find_children("Fuse_Door*", "MeshInstance3D", true, false):
		for c in n.get_children(): if c is StaticBody3D: c.queue_free()
		create_tween().tween_property(n, "position:y", n.position.y + 3.2, 2.0).set_trans(Tween.TRANS_QUAD)
	_objective("Reach the train station.")
	_save_checkpoint("fuse")

func _play_tape2() -> void:
	for n in map.find_children("VHS2_*", "MeshInstance3D", true, false): n.visible = false
	inv_items.append(["VHS TAPE #2", "\"Twiny test, 1990. Twiny loves the visitors. Do NOT let the Prototype near it.\"", Color("#d94fb0")])
	_toast("NEW ITEM:  VHS TAPE #2")
	_subtitle("TAPE", "Twiny test, 1990. Visitor group B. Twiny loves the kids... both heads agree, for once.", 5.0)
	_subtitle("TAPE", "Note: do NOT let the Prototype near it. It keeps asking about Twiny.", 4.5, 5.3)

# ---------------------------------------------------------------- intro: generátorovna z kapitoly 1 → dveře → kapitola 2
func _build_gen_room() -> void:
	gen_room = Node3D.new(); add_child(gen_room); gen_room.position = Vector3(0, 0, -9)
	var concrete := StandardMaterial3D.new(); concrete.albedo_color = Color("#3a3a40"); concrete.roughness = 1.0
	var metal := StandardMaterial3D.new(); metal.albedo_color = Color("#5a5f52"); metal.metallic = 0.6; metal.roughness = 0.5
	var yel := StandardMaterial3D.new(); yel.albedo_color = Color("#e0b020")
	var box := func(sz: Vector3, p: Vector3, m: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = sz; mi.mesh = b; mi.material_override = m; mi.position = p; gen_room.add_child(mi); return mi
	box.call(Vector3(8, 0.2, 9), Vector3(0, -0.1, 0), concrete)            # podlaha
	box.call(Vector3(8, 0.2, 9), Vector3(0, 4.6, 0), concrete)             # strop
	box.call(Vector3(0.3, 4.6, 9), Vector3(-4, 2.3, 0), concrete)
	box.call(Vector3(0.3, 4.6, 9), Vector3(4, 2.3, 0), concrete)
	box.call(Vector3(8, 4.6, 0.3), Vector3(0, 2.3, -4.5), concrete)
	box.call(Vector3(3, 4.6, 0.3), Vector3(-2.6, 2.3, 4.5), concrete)      # přední stěna s otvorem
	box.call(Vector3(3, 4.6, 0.3), Vector3(2.6, 2.3, 4.5), concrete)
	box.call(Vector3(2.2, 1.4, 0.3), Vector3(0, 3.9, 4.5), concrete)
	for x in [-2.6, 2.6]:                                                  # generátory
		for zz in [-2.6, -0.2]:
			box.call(Vector3(1.6, 1.5, 1.8), Vector3(x, 0.75, zz), metal)
			box.call(Vector3(1.62, 0.12, 1.82), Vector3(x, 1.2, zz), yel)
			var led := OmniLight3D.new(); led.light_color = Color("#60ff70"); led.omni_range = 2.0; led.light_energy = 0.8; gen_room.add_child(led); led.position = Vector3(x * 0.7, 1.7, zz)
	var sign := Label3D.new(); sign.text = "GENERATORS  ⚡  B-2"; sign.font_size = 64; sign.modulate = Color("#ffe14a"); sign.position = Vector3(0, 3.9, 4.32); sign.rotation.y = PI; gen_room.add_child(sign)
	var lamp := OmniLight3D.new(); lamp.light_color = Color("#ffcf9a"); lamp.omni_range = 8; lamp.light_energy = 0.6; gen_room.add_child(lamp); lamp.position = Vector3(0, 4, 0)
	gen_door = box.call(Vector3(2.2, 3.2, 0.12), Vector3(0, 1.6, 4.5), metal)
	var stripe: MeshInstance3D = box.call(Vector3(2.22, 0.25, 0.14), Vector3(0, 0.0, 0), yel); stripe.reparent(gen_door, false); stripe.position = Vector3(0, -0.6, 0)
	for c in gen_room.get_children(): if c is MeshInstance3D and c != gen_door: c.create_trimesh_collision()
	gen_door.create_trimesh_collision()

func _intro() -> void:
	controls_on = false; state = "cutscene"
	_build_gen_room()
	for b in [0, 1]:
		var r := ColorRect.new(); r.color = Color.BLACK; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.anchor_right = 1; r.anchor_top = b; r.anchor_bottom = b
		r.offset_top = -90 if b == 1 else 0; r.offset_bottom = 0 if b == 1 else 90
		hud.add_child(r); bars.append(r)
	_show_controls(false); _give_electro_silent()
	_place_player(Vector3(0, 0, -11.5), PI); pitch = 0.05
	intro_tw = create_tween()
	intro_tw.tween_interval(1.0)
	intro_tw.tween_callback(func(): _subtitle("", "The generators are running again... the door is open.", 3.5))
	intro_tw.tween_property(player, "global_position", Vector3(0, 0.05, -6.2), 4.0).set_trans(Tween.TRANS_SINE)
	intro_tw.tween_callback(func(): _toast("CHAPTER 2 – THE BROKEN TWINY"))
	intro_tw.tween_callback(func():
		Settings.sfx(Settings.SFX_ZAP, -10.0); shake = 0.25
		var dt := create_tween(); dt.tween_property(gen_door, "position:y", 4.6, 1.6).set_trans(Tween.TRANS_QUAD)
		for c in gen_door.get_children(): if c is StaticBody3D: c.queue_free())
	intro_tw.tween_interval(1.7)
	intro_tw.tween_property(player, "global_position", Vector3(0, 0.05, -1.0), 2.4).set_trans(Tween.TRANS_SINE)
	intro_tw.tween_callback(func(): _subtitle("", "Smells like burnt plastic in here.", 3.0))
	intro_tw.tween_property(player, "global_position", Vector3(0.5, 0.05, 4.6), 2.6).set_trans(Tween.TRANS_SINE)
	intro_tw.parallel().tween_property(self, "yaw", PI + 0.35, 2.6)          # pohled na bednu s Flare MK
	intro_tw.parallel().tween_property(self, "pitch", -0.25, 2.6)
	intro_tw.tween_callback(_intro_end)

func _intro_end() -> void:
	if state != "cutscene": return
	if intro_tw and intro_tw.is_valid(): intro_tw.kill()
	if gen_door: gen_door.position.y = 4.6; for c in gen_door.get_children(): if c is StaticBody3D: c.queue_free()
	if not has_electro: _give_electro_silent()
	_place_player(Vector3(0.5, 0, 4.6), PI + 0.35); pitch = -0.25
	for b in bars: create_tween().tween_property(b, "modulate:a", 0.0, 0.6).finished.connect(b.queue_free)
	bars.clear(); _show_controls(true)
	state = "start"; controls_on = true
	_objective("Take the Flare MK.")
	_save_checkpoint("start")

func _give_electro_silent() -> void:
	if has_electro: return
	_give_electro(false); electro_gun = gun

# ---------------------------------------------------------------- Flare MK + 2 zbraně
func _give_flare(announce: bool) -> void:
	has_flare = true; flare_ammo = maxi(flare_ammo, 4)
	if is_instance_valid(flare_pickup): flare_pickup.queue_free()
	_disable_interact("TAKE FLARE MK")
	flare_gun = load("res://assets/models/W2_FlareMK.glb").instantiate(); cam.add_child(flare_gun)
	flare_gun.scale = Vector3.ONE * 0.75; flare_gun.rotation = Vector3(0, PI, 0); flare_gun.visible = false
	var fl := OmniLight3D.new(); fl.light_color = Color("#ff7a2a"); fl.light_energy = 0.35; fl.omni_range = 0.8; flare_gun.add_child(fl)
	inv_items.append(["FLARE MK", "Old signal pistol, modified. Fires burning flares that light up the dark and scare broken toys away. Limited ammo – look for flare shells. Drag to rotate.", Color("#ff8a2a"), "res://assets/models/W2_FlareMK.glb"])
	if announce:
		_vhs_glitch(0.6); _toast("NEW ITEM:  FLARE MK")
		_switch_to("flare", true)
		state = "flare"
		_objective("Find a way deeper into the factory.")
		# prohlídka zbraně v inventáři, po zavření novinka + nápověda k ⇄ SWITCH
		get_tree().create_timer(1.2).timeout.connect(func():
			inv_sel = inv_items.size() - 1; _open_pause(true); inv_sel = 0
			_wait_close_then_hint())
		get_tree().create_timer(4.0).timeout.connect(func(): _save_checkpoint("flare"))
	else:
		_switch_to("flare", true)
	switch_btn.visible = true; _update_ammo()

func _wait_close_then_hint() -> void:
	while pause_layer: await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	_switch_hint()

func _build_switch_btn() -> void:
	var right: bool = Settings.g("left_handed") != 1
	switch_btn = _round_btn("⇄ SWITCH", 112, Color("#ff8a2a")); _corner(switch_btn, right, Vector2(-430, -230))
	switch_btn.pressed.connect(func(): _switch_to("electro" if weapon == "flare" else "flare"))
	hud.get_child(0).add_child(switch_btn); switch_btn.visible = false

## animované přepnutí: zbraň jede dolů s otočkou, druhá vyjede nahoru
func _switch_to(w: String, instant := false) -> void:
	if switching or (w == "flare" and not has_flare) or not electro_gun: return
	var old: Node3D = electro_gun if weapon == "electro" else flare_gun
	var nw: Node3D = flare_gun if w == "flare" else electro_gun
	weapon = w
	if instant or old == nw:
		if old: old.visible = false
		nw.visible = true; gun = nw; _style_weapon(); return
	switching = true; Settings.sfx(Settings.SFX_KLIK, -2.0); Settings.vibrate(15)
	var tw := create_tween(); var g0 := gun; gun = null   # _process gun sway pozastavit
	tw.tween_property(g0, "position", g0.position + Vector3(0.05, -0.35, 0.1), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(g0, "rotation:x", -0.9, 0.18)
	tw.tween_callback(func():
		g0.visible = false; g0.rotation.x = 0.0
		nw.visible = true; nw.position = Vector3(0.3, -0.6, -0.35); nw.rotation.x = 0.9)
	tw.tween_property(nw, "position", Vector3(0.24, -0.22, -0.42), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(nw, "rotation:x", 0.0, 0.24)
	tw.tween_callback(func(): gun = nw; switching = false; _style_weapon(); kick = 0.03)

func _style_weapon() -> void:
	fire_btn.text = tr("✹ FLARE") if weapon == "flare" else tr("⚡ FIRE")
	fire_btn.add_theme_color_override("font_color", Color("#ff8a2a") if weapon == "flare" else VUI.ACCENT)
	charge_bar.color = Color("#ff8a2a") if weapon == "flare" else VUI.ACCENT
	_update_ammo()

func _update_ammo() -> void:
	if not ammo_label: return
	ammo_label.visible = has_flare and weapon == "flare"
	ammo_label.text = "✹ × %d" % flare_ammo

## velká animovaná novinka „2 zbraně“
func _switch_hint() -> void:
	var root: Control = hud.get_child(0)
	var p := PanelContainer.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.02, 0.02, 0.05, 0.92)
	sb.border_color = VUI.YELLOW; sb.set_border_width_all(3); sb.shadow_color = Color(VUI.PURPLE, 0.7); sb.shadow_offset = Vector2(6, 5)
	sb.content_margin_left = 28; sb.content_margin_right = 28; sb.content_margin_top = 18; sb.content_margin_bottom = 18
	p.add_theme_stylebox_override("panel", sb); p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); p.add_child(v)
	var t1 := VUI.lab("★ NEW!", 30, VUI.YELLOW); v.add_child(t1)
	var t2 := VUI.lab("You can now carry 2 weapons.", 24, VUI.TXT); v.add_child(t2)
	var t3 := VUI.lab("Tap ⇄ SWITCH to change between ELECTRO and FLARE MK.", 20, Color("#ff8a2a")); v.add_child(t3)
	t3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t3.custom_minimum_size.x = 460
	root.add_child(p); p.position = Vector2(-560, 150)
	var tw := create_tween()
	tw.tween_property(p, "position:x", 40.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# tlačítko SWITCH pulzuje + šipka
	var arrow := VUI.lab("➜", 46, VUI.YELLOW); root.add_child(arrow)
	arrow.global_position = switch_btn.global_position + Vector2(-64, switch_btn.size.y / 2 - 30)
	var pulse := create_tween().set_loops(8)
	pulse.tween_property(switch_btn, "scale", Vector2(1.12, 1.12), 0.3); pulse.parallel().tween_property(arrow, "position:x", arrow.position.x - 14, 0.3)
	pulse.tween_property(switch_btn, "scale", Vector2.ONE, 0.3); pulse.parallel().tween_property(arrow, "position:x", arrow.position.x, 0.3)
	switch_btn.pivot_offset = switch_btn.size / 2
	Settings.sfx(Settings.SFX_ZAP, -12.0)
	await get_tree().create_timer(6.5).timeout
	var out := create_tween(); out.tween_property(p, "position:x", -620.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	out.parallel().tween_property(arrow, "modulate:a", 0.0, 0.4)
	out.finished.connect(func(): p.queue_free(); arrow.queue_free())
	set_meta("hint_done", true)

func _fire() -> void:
	if switching: return
	if weapon == "electro": super._fire(); return
	if shot_cd > 0.0 or not controls_on: return
	if flare_ammo <= 0: _toast("NO FLARES"); return
	flare_ammo -= 1; shot_cd = 1.0; _update_ammo()
	Settings.vibrate(50); kick = 0.09; shake = maxf(shake, 0.3)
	var from := cam.global_position + cam.global_transform.basis * Vector3(0.22, -0.16, -0.7)
	var f := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.07; sm.height = 0.14; f.mesh = sm
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color("#ffb060"); f.material_override = m
	add_child(f); f.global_position = from
	var l := OmniLight3D.new(); l.light_color = Color("#ff6a20"); l.light_energy = 4.0; l.omni_range = 9.0; f.add_child(l)
	var tr3 := CPUParticles3D.new(); tr3.amount = 40; tr3.lifetime = 0.8; tr3.local_coords = false
	var pm := QuadMesh.new(); pm.size = Vector2(0.12, 0.12); var pmm := StandardMaterial3D.new(); pmm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; pmm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; pmm.albedo_texture = _puff_tex(); pmm.vertex_color_use_as_albedo = true; pm.material = pmm
	tr3.mesh = pm; tr3.gravity = Vector3(0, 0.8, 0); tr3.initial_velocity_max = 0.3; tr3.color = Color(1, 0.5, 0.15, 0.8)
	var ramp := Gradient.new(); ramp.set_color(0, Color(1, 0.7, 0.3, 0.9)); ramp.set_color(1, Color(0.2, 0.2, 0.2, 0)); tr3.color_ramp = ramp
	f.add_child(tr3)
	flares.append([f, l, -cam.global_transform.basis.z * 26.0 + Vector3(0, 2.0, 0), 9.0, false])
	_sparks(from, Color("#ffb060"), 14, 0.2)
	var mf := OmniLight3D.new(); mf.light_color = Color("#ff8a2a"); mf.light_energy = 5; mf.omni_range = 6; add_child(mf); mf.global_position = from
	create_tween().tween_property(mf, "light_energy", 0.0, 0.2).finished.connect(mf.queue_free)

func _process(dt: float) -> void:
	super._process(dt)
	if gun and gun == flare_gun:   # Flare MK držet natočený bokem, ať je vidět hlaveň i rukojeť
		gun.position += Vector3(0.0, 0.02, 0.0)
		gun.rotation = Vector3(0.12, PI + 0.3, -0.05)
	if charge_bar and weapon == "flare": charge_bar.scale.x = 1.0 - shot_cd / 1.0
	for fl in flares.duplicate():
		var n: MeshInstance3D = fl[0]
		fl[3] -= dt
		if not fl[4]:
			var nv: Vector3 = fl[2] + Vector3(0, -9.8, 0) * dt
			var q := PhysicsRayQueryParameters3D.create(n.global_position, n.global_position + nv * dt, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				n.global_position = hit.position + hit.normal * 0.07; fl[4] = true; _sparks(n.global_position, Color("#ffb060"), 18, 0.3)
			else:
				n.global_position += nv * dt; fl[2] = nv
			if _flare_hit_check(n.global_position): fl[4] = true; fl[3] = minf(fl[3], 1.5)
		(fl[1] as OmniLight3D).light_energy = (3.0 + randf() * 1.6) * clampf(fl[3] / 2.0, 0.0, 1.0)
		if fl[3] <= 0.0: n.queue_free(); flares.erase(fl)

# ---------------------------------------------------------------- události kapitoly 2
func _events(_dt: float) -> void:
	var p := player.global_position
	if state == "flare" and has_meta("hint_done") and twiny_glimpse and not twiny_glimpse.visible:
		_twiny_friend()
	if state == "twiny_gone" and p.z > 142 and not has_meta("burn"):
		set_meta("burn", true); _twiny_burn_offscreen()
	if state in ["twiny_gone", "twiny_seen"] and p.z > 190: _start_boss2()
	for i in [1, 2, 3]:
		var k := "ClosingDoor_%d_Trigger" % i
		if mk.has(k) and not has_meta(k) and p.distance_to(mk[k]) < 2.5:
			set_meta(k, true); _close_door(i)

func _close_door(i: int) -> void:
	# zavírací roleta za hráčem (cesta zpět se uzavře)
	for n in map.find_children("ClosingDoor_%d_Shutter*" % i, "MeshInstance3D", true, false):
		var tw := create_tween(); tw.tween_property(n, "position:y", n.position.y - 4.2, 1.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): n.create_trimesh_collision())
	for n in map.find_children("ClosingDoor_%d_Light*" % i, "MeshInstance3D", true, false):
		var l := OmniLight3D.new(); l.light_color = Color("#ff2020"); l.omni_range = 5; l.light_energy = 1.5; n.add_child(l)
	Settings.sfx(Settings.SFX_ZAP, -6.0); shake = 0.4; _subtitle("", "The door slammed shut behind me!", 2.5)

# ---------------------------------------------------------------- příběh: Twiny si nás pamatuje z roku 1990
func _twiny_friend() -> void:
	state = "twiny_seen"
	twiny_glimpse.visible = true; twiny_glimpse.position = Vector3(-1.5, 0, 14.0); twiny_glimpse.rotation.y = 0.0   # u Flare MK, čelem k hráči
	twiny_glimpse.scale = Vector3.ONE * 0.01; create_tween().tween_property(twiny_glimpse, "scale", Vector3.ONE * 0.62, 0.5).set_trans(Tween.TRANS_BACK)
	var tl := OmniLight3D.new(); tl.light_color = Color("#ff9ad8"); tl.light_energy = 1.2; tl.omni_range = 5; twiny_glimpse.add_child(tl); tl.position = Vector3(0, 2.5, 1)
	_vhs_glitch(0.5)
	_subtitle("TWINY", "Wait... I know you! You were here before... in 1990!", 4.0)
	_subtitle("TWINY", "Everyone else is gone. But you came back. I'll help you!", 4.0, 4.2)
	_subtitle("TWINY", "The train at the station still works. Go, I'll meet you there!", 4.0, 8.6)
	_objective("Reach the train station.")
	await get_tree().create_timer(12.5).timeout
	var tw := create_tween(); tw.tween_property(twiny_glimpse, "position:z", 40.0, 3.0); tw.parallel().tween_property(twiny_glimpse, "rotation:y", PI, 0.4)
	await tw.finished
	twiny_glimpse.visible = false; state = "twiny_gone"

func _twiny_burn_offscreen() -> void:
	# Prototyp ho napadne mimo obraz – slyšíme jen křik a vidíme záblesk ohně
	sfx_players.stinger.play(); shake = 0.6; _vhs_glitch(1.0)
	var fl := OmniLight3D.new(); fl.light_color = Color("#ff5a10"); fl.light_energy = 6; fl.omni_range = 18; add_child(fl); fl.global_position = Vector3(0, 3, 166)
	create_tween().tween_property(fl, "light_energy", 0.0, 3.0).finished.connect(fl.queue_free)
	_subtitle("TWINY", "No... NO! Get away from me! Not the fire!", 3.0)
	_subtitle("???", "You were never supposed to help it.", 3.5, 3.4)
	_subtitle("", "Twiny?! I have to get to that train!", 3.0, 7.4)

# ---------------------------------------------------------------- BOSS u vlaku: lezoucí Twiny, 20 zásahů Flare MK
const TWINY_HITS := 20
var twiny: Node3D
var twiny_hits := 0
var twiny_stun := 0.0
var twiny_vel := Vector3.ZERO
var hit_bar: ColorRect
var ammo_crate_pos := Vector3(8, 0, 192)
func _start_boss2() -> void:
	state = "boss"; twiny_hits = 0
	if weapon != "flare": _switch_to("flare")
	_close_door(3)
	twiny = load("res://assets/models/Twiny_Crawl_OneLeg.glb").instantiate(); add_child(twiny)
	twiny.scale = Vector3.ONE * 0.62; twiny.position = Vector3(-14, 0, 194)
	var el := OmniLight3D.new(); el.light_color = Color("#ff3a10"); el.light_energy = 0.9; el.omni_range = 3.5; twiny.add_child(el); el.position = Vector3(0, 1, 0)
	twiny_stun = 2.5; sfx_players.stinger.play(); _vhs_glitch(1.0); shake = 0.8
	_subtitle("TWINY", "You left me... He burned me... because of YOU!", 3.5)
	_subtitle("TWINY", "Now we are both broken. Isn't that fun?", 3.0, 3.8)
	flare_ammo = maxi(flare_ammo, 8); _update_ammo()
	# bedna s náboji – nekonečné doplňování během boje
	var crate := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.2, 0.8, 0.9); crate.mesh = bm
	var cm := StandardMaterial3D.new(); cm.albedo_color = Color("#a03a18"); crate.material_override = cm; add_child(crate); crate.position = ammo_crate_pos + Vector3(0, 0.4, 0)
	var cl := OmniLight3D.new(); cl.light_color = Color("#ff8a2a"); cl.omni_range = 3; cl.light_energy = 0.8; crate.add_child(cl); cl.position.y = 0.8
	_add_interact(ammo_crate_pos + Vector3(0, 0.8, 0), "TAKE FLARES", func(): flare_ammo = mini(flare_ammo + 6, 12); _update_ammo(); _toast("+6 FLARE"), 2.6, false)
	# ukazatel zásahů
	var root: Control = hud.get_child(0)
	var bg := ColorRect.new(); bg.color = Color(0, 0, 0, 0.6); bg.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); bg.offset_left = -260; bg.offset_right = 260; bg.offset_top = 150; bg.offset_bottom = 164; root.add_child(bg)
	hit_bar = ColorRect.new(); hit_bar.color = Color("#d94fb0"); hit_bar.size = Vector2(520, 14); bg.add_child(hit_bar)
	var nl := VUI.lab("TWINY", 22, Color("#d94fb0")); nl.position = Vector2(0, -30); bg.add_child(nl)
	_obj_boss()

func _obj_boss() -> void:
	_objective_raw(tr("Hit Twiny with the FLARE MK!  (%d/%d)") % [twiny_hits, TWINY_HITS])
	if hit_bar: hit_bar.size.x = 520.0 * (1.0 - float(twiny_hits) / TWINY_HITS)

func _boss(dt: float) -> void:
	if state != "boss" or not twiny: return
	# plazení: trhavý pohyb + kymácení
	var crawl := absf(sin(t * 5.0))
	twiny.position.y = crawl * 0.08
	twiny.rotation.z = sin(t * 5.0) * 0.12
	if twiny_stun > 0.0:
		twiny_stun -= dt; twiny.position += twiny_vel * dt; twiny_vel = twiny_vel.lerp(Vector3.ZERO, dt * 4.0); return
	var to := player.global_position - twiny.global_position; to.y = 0
	twiny.rotation.y = atan2(to.x, to.z)
	var spd := (1.6 + twiny_hits * 0.08) * (0.4 + crawl)
	twiny.position += to.normalized() * spd * dt
	twiny.position.x = clampf(twiny.position.x, -24, 24); twiny.position.z = clampf(twiny.position.z, 187.5, 198.0)
	if to.length() < 1.3: _jumpscare2()

func _flare_hit_check(pos: Vector3) -> bool:
	if state != "boss" or not twiny or twiny_stun > 0.6: return false
	if pos.distance_to(twiny.global_position + Vector3(0, 0.5, 0)) > 1.6: return false
	twiny_hits += 1; twiny_stun = 1.1
	var push := (twiny.global_position - player.global_position); push.y = 0; twiny_vel = push.normalized() * 3.0
	_sparks(pos, Color("#ffb060"), 34, 0.5); Settings.vibrate(60); _vhs_glitch(0.4)
	var lines := ["AAAH! It burns again!", "Stop it! STOP IT!", "Why are you doing this?!", "I wanted to help you!"]
	if twiny_hits % 4 == 0: _subtitle("TWINY", lines[(twiny_hits / 4) % lines.size()], 2.0)
	_obj_boss()
	if twiny_hits >= TWINY_HITS: _boss2_win()
	return true

func _boss2_win() -> void:
	state = "won"; controls_on = false
	if hit_bar: hit_bar.get_parent().queue_free()
	var tw := create_tween(); tw.tween_property(twiny, "rotation:z", 1.4, 0.8).set_trans(Tween.TRANS_BOUNCE)
	_smoke(twiny.global_position + Vector3(0, 0.4, 0))
	_subtitle("TWINY", "I... just... wanted... a friend...", 3.5)
	await get_tree().create_timer(3.8).timeout
	controls_on = true; state = "board"
	_objective("Board the train.")
	_add_interact(_mpos("Train_Car_2_Door_R", Vector3(3.5, 2, 198.8)) - Vector3(0, 0.8, 0.4), "BOARD TRAIN", _train_ending, 3.0)
	_save_checkpoint("train")

func _jumpscare2() -> void:
	state = "dead"; controls_on = false; _show_controls(false)
	var fwd := -cam.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
	twiny.global_position = player.global_position + fwd * 0.7 - Vector3(0, 0.6, 0); twiny.rotation.y = atan2(-fwd.x, -fwd.z)
	var tw0 := create_tween(); tw0.tween_property(twiny, "position:y", 0.4, 0.15)
	sfx_players.meow_scream.play(); Settings.vibrate(400); _vhs_glitch(1.0); _flash_screen(Color(1, 0.1, 0.1, 0.55)); shake = 2.0; pitch = -0.3
	var tw := create_tween()
	for i in 14:
		tw.tween_callback(func(): cam.h_offset = randf_range(-0.05, 0.05); cam.v_offset = randf_range(-0.05, 0.05))
		tw.tween_interval(0.07)
	tw.tween_callback(func(): fade.color = Color.BLACK)
	tw.tween_interval(0.6)
	tw.tween_callback(func():
		get_tree().set_meta("killer", "twiny"); get_tree().set_meta("retry_scene", "res://scenes/chapter2.tscn")
		get_tree().set_meta("ch1_continue", true); get_tree().change_scene_to_file("res://scenes/death_screen.tscn"))

# ---------------------------------------------------------------- KONEC: vlak, nekonečný tunel, zrychlování, vykolejení, pád
var tunnel_rings := []
var train_speed := 0.0
var cabin: Node3D
func _train_ending() -> void:
	state = "end"; controls_on = false; _show_controls(false)
	for b in [0, 1]:
		var r := ColorRect.new(); r.color = Color.BLACK; r.anchor_right = 1; r.anchor_top = b; r.anchor_bottom = b
		r.offset_top = -90 if b == 1 else 0; r.offset_bottom = 0 if b == 1 else 90; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(r)
	var f1 := create_tween(); f1.tween_property(fade, "color:a", 1.0, 0.8); await f1.finished
	_build_tunnel_set()
	player.global_position = cabin.global_position + Vector3(0, 0.05, 0); yaw = -PI / 2; pitch = 0.0
	cam.rotation = Vector3.ZERO; flash.visible = false
	if gun: gun.visible = false
	var f2 := create_tween(); f2.tween_property(fade, "color:a", 0.0, 1.0)
	_subtitle("", "It's moving... where does this tunnel even go?", 3.5, 1.0)
	var tw := create_tween()
	tw.tween_property(self, "train_speed", 12.0, 5.0)
	tw.tween_callback(func(): _subtitle("", "It's going faster... too fast!", 3.0))
	tw.tween_property(self, "train_speed", 45.0, 7.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): _subtitle("", "The brakes don't work! HOLD ON!", 2.5))
	tw.tween_property(self, "train_speed", 90.0, 4.0).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_callback(_derail)

func _build_tunnel_set() -> void:
	var base := Vector3(0, -400, 0)
	cabin = Node3D.new(); add_child(cabin); cabin.global_position = base
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#4a3a30"); mat.roughness = 0.9
	var seat := StandardMaterial3D.new(); seat.albedo_color = Color("#7a1f2a")
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color(0.4, 0.6, 0.7, 0.15); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var box := func(sz: Vector3, p: Vector3, m: Material):
		var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = sz; mi.mesh = b; mi.material_override = m; mi.position = p; cabin.add_child(mi)
	box.call(Vector3(14, 0.2, 3.2), Vector3(0, -0.1, 0), mat); box.call(Vector3(14, 0.2, 3.2), Vector3(0, 3.0, 0), mat)
	for zz in [-1.6, 1.6]:
		box.call(Vector3(14, 1.0, 0.1), Vector3(0, 0.5, zz), mat); box.call(Vector3(14, 0.6, 0.1), Vector3(0, 2.7, zz), mat)
		box.call(Vector3(14, 1.4, 0.05), Vector3(0, 1.7, zz), glass)
		for x in range(-6, 7, 3): box.call(Vector3(1.2, 0.5, 0.6), Vector3(x, 0.45, zz * 0.7), seat)
	var cl := OmniLight3D.new(); cl.light_color = Color("#ffe6b0"); cl.light_energy = 0.8; cl.omni_range = 9; cabin.add_child(cl); cl.position = Vector3(0, 2.7, 0); cabin.set_meta("lamp", cl)
	var ring_m := StandardMaterial3D.new(); ring_m.albedo_color = Color("#2a2a30"); ring_m.roughness = 1.0
	var lamp_m := StandardMaterial3D.new(); lamp_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lamp_m.albedo_color = Color("#ffcf70")
	for i in 24:   # segmenty tunelu, které ubíhají kolem (nekonečný tunel)
		var r := Node3D.new(); add_child(r); r.global_position = base + Vector3(-60 + i * 5.0, 0, 0)
		for side in [-1, 1]:
			var w := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(4.6, 5, 0.4); w.mesh = b; w.material_override = ring_m; r.add_child(w); w.position = Vector3(0, 1.8, side * 3.2)
		var rf := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = Vector3(4.6, 0.4, 6.8); rf.mesh = rb; rf.material_override = ring_m; r.add_child(rf); rf.position.y = 4.4
		if i % 3 == 0:
			var lm := MeshInstance3D.new(); var lb := BoxMesh.new(); lb.size = Vector3(0.6, 0.15, 0.15); lm.mesh = lb; lm.material_override = lamp_m; r.add_child(lm); lm.position = Vector3(0, 3.2, 2.95)
			var ol := OmniLight3D.new(); ol.light_color = Color("#ffcf70"); ol.omni_range = 5; ol.light_energy = 0.9; r.add_child(ol); ol.position = Vector3(0, 3.0, 2.6)
		tunnel_rings.append(r)

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if state == "end" and cabin:
		for r in tunnel_rings:
			r.global_position.x += train_speed * dt
			if r.global_position.x > 60: r.global_position.x -= 120.0
		var s := train_speed / 90.0
		cam.rotation.x = pitch + randf_range(-1, 1) * s * 0.02
		cam.rotation.z = sin(t * 13.0) * s * 0.03 + randf_range(-1, 1) * s * 0.015
		cam.h_offset = randf_range(-1, 1) * s * 0.04; cam.v_offset = absf(sin(t * 17.0)) * s * 0.03
		if randf() < s * 0.15: (cabin.get_meta("lamp") as OmniLight3D).light_energy = randf() * 0.8
		player.velocity = Vector3.ZERO

func _derail() -> void:
	# vykolejení: náraz, převrácení, pád do tmy
	Settings.vibrate(600); _vhs_glitch(1.0); _flash_screen(Color(1, 0.85, 0.6, 0.9))
	Settings.sfx(Settings.SFX_ZAP, 0.0); sfx_players.stinger.play()
	var tw := create_tween()
	tw.tween_property(cabin, "rotation:x", 0.6, 0.35).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(cam, "rotation:z", 0.9, 0.35)
	tw.tween_callback(func(): train_speed = 0.0; for r in tunnel_rings: r.visible = false)
	tw.tween_property(player, "global_position:y", player.global_position.y - 40.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(cam, "rotation:x", -1.3, 1.6)
	tw.parallel().tween_property(fade, "color:a", 1.0, 1.4)
	tw.tween_interval(1.2)
	tw.tween_callback(_end_card2)

func _end_card2() -> void:
	var c := Control.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hud.add_child(c)
	var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_CENTER); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.offset_left = -500; v.offset_right = 500; v.offset_top = -150; v.offset_bottom = 150; c.add_child(v)
	var a := VUI.lab("CHAPTER 2", 34, VUI.ACCENT); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(a)
	var b := VUI.title("THE BROKEN TWINY", 70); b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(b)
	var cc := VUI.lab("— COMPLETE —", 30, VUI.YELLOW); cc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(cc)
	var d := VUI.lab("To be continued in Chapter 3 – Sublevel Hopsy", 22, VUI.DIM); d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(d)
	var cfg := ConfigFile.new(); cfg.load(SAVE2); cfg.set_value("progress", "chapter2_done", true); if cfg.has_section("ch2"): cfg.erase_section("ch2")
	cfg.save(SAVE2); Settings.sfx(Settings.SFX_ZAP)
	await get_tree().create_timer(6.0).timeout
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _show_controls(on: bool) -> void:
	super._show_controls(on)
	if switch_btn: switch_btn.visible = on and has_flare
	if ammo_label: ammo_label.visible = on and has_flare and weapon == "flare"

# ---------------------------------------------------------------- checkpointy (sekce ch2)
func _save_checkpoint(cp: String) -> void:
	var c := ConfigFile.new(); c.load(SAVE2)
	c.set_value("ch2", "checkpoint", cp); c.set_value("ch2", "ammo", flare_ammo); c.set_value("ch2", "flare", has_flare)
	c.save(SAVE2); _cp_toast()

func _load_checkpoint() -> void:
	var c := ConfigFile.new(); c.load(SAVE2)
	var cp: String = c.get_value("ch2", "checkpoint", "start")
	_give_electro_silent()
	if c.get_value("ch2", "flare", false): _give_flare(false); flare_ammo = c.get_value("ch2", "ammo", 4); _update_ammo()
	state = "flare" if has_flare else "start"
	_place_player(Vector3(0.5, 0, 4.6) if cp == "start" else Vector3(1.6, 0, 9), PI)
	if cp == "fuse":
		fuse_done = true; if fuse_it: fuse_it.on = false
		for n in map.find_children("Fuse_Door*", "MeshInstance3D", true, false):
			n.position.y += 3.2; for ch in n.get_children(): if ch is StaticBody3D: ch.queue_free()
		state = "twiny_gone"; _place_player(Vector3(0, 0, 138), PI); _objective("Reach the train station."); _cp_toast("▶ CHECKPOINT LOADED"); return
	if cp == "train":
		state = "board"; _place_player(Vector3(0, 0, 192), PI); _objective("Board the train.")
		_add_interact(_mpos("Train_Car_2_Door_R", Vector3(3.5, 2, 198.8)) - Vector3(0, 0.8, 0.4), "BOARD TRAIN", _train_ending, 3.0)
		_cp_toast("▶ CHECKPOINT LOADED"); return
	_objective("Find a way deeper into the factory." if has_flare else "Take the Flare MK.")
	_cp_toast("▶ CHECKPOINT LOADED")

static func has_save2() -> bool:
	var c := ConfigFile.new(); return c.load(SAVE2) == OK and c.has_section("ch2")

func _input(e: InputEvent) -> void:
	super._input(e)
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_Q: _switch_to("electro" if weapon == "flare" else "flare")

func _debug_hooks() -> void:
	var args := OS.get_cmdline_user_args(); var shot := ""
	for a in args: if a.begins_with("--shot="): shot = a.substr(7)
	if shot == "": return
	fade.color.a = 0.0
	var at := ""
	for a in args: if a.begins_with("--at="): at = a.substr(5)
	match at:
		"intro": await get_tree().create_timer(3.0).timeout
		"door": await get_tree().create_timer(6.8).timeout
		"pickup": _intro_end(); await get_tree().create_timer(0.5).timeout
		"inspect": _intro_end(); _give_flare(true); await get_tree().create_timer(2.0).timeout
		"hint": _intro_end(); _give_flare(false); _switch_hint(); await get_tree().create_timer(1.0).timeout
		"twiny": _intro_end(); _give_flare(false); state = "flare"; yaw = PI; pitch = 0.05; set_meta("hint_done", true); await get_tree().create_timer(2.0).timeout
		"switch": _intro_end(); _give_flare(false); _switch_to("electro"); await get_tree().create_timer(0.2).timeout
		"fire": _intro_end(); _give_flare(false); pitch = 0.1; _fire(); await get_tree().create_timer(0.6).timeout
		"boss": _intro_end(); _give_flare(false); state = "twiny_gone"; _place_player(Vector3(0, 0, 191), PI); await get_tree().create_timer(4.0).timeout
		"train": _intro_end(); _give_flare(false); _train_ending(); await get_tree().create_timer(14.0).timeout
		"fuse": _intro_end(); _give_flare(false); state = "twiny_gone"; _place_player(Vector3(3, 0, 136), PI); yaw = PI + 0.3; await get_tree().create_timer(1.0).timeout
		"lab": _intro_end(); _give_flare(false); _place_player(Vector3(4, 0, 95), PI); yaw = PI * 0.5 + PI; await get_tree().create_timer(1.0).timeout
		"hall": _intro_end(); _give_flare(false); _place_player(Vector3(0, 0, 12), PI); yaw = PI + 0.5; pitch = 0.1; await get_tree().create_timer(1.0).timeout
		"playroom": _intro_end(); _give_flare(false); state = "flare"; _place_player(Vector3(0, 0, 104), PI); await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(shot); get_tree().quit()
