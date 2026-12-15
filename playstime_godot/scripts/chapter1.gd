extends Node3D
## CHAPTER 1 – THE MEOW (hratelná kapitola)
## Pódium → Meow zmizí → vykukuje ze dveří → Electro → ventilace → souboj → Meow ztuhne → konec
const MAP := "res://assets/models/Chapter1_merged.glb"   # sloučená mapa (rychlejší)
const MARKERS := "res://assets/models/chapter1_markers.json"
const SAVE := "user://save.cfg"
const SND := "res://assets/audio/sfx/"
const HITS_TO_WIN := 3
const V := "res://assets/audio/voice/"
## namluvené repliky (text titulku → soubor)
const VOICES := {
	"2006. +Plays Co. ... closed for years.": "01-intro-hrac-1",
	"I have to know what happened in there.": "02-intro-hrac-2",
	"That's... Meow. The star of the show.": "03-podium-hrac",
	"Wait... where did it go?": "04-prazdne-podium-hrac",
	"(whisper) Where are you going, friend?": "05-meow-septani",
	"Peekaboo... I see you.": "06-meow-vykukovani",
	"It moved. It's watching me...": "07-hrac-sleduje",
	"Too quiet. Way too quiet...": "08-hrac-ventilace",
	"You left me alone... in the dark.": "09-meow-souboj-zacatek",
	"Ow... that tickles!": "10-meow-zasah-1",
	"STOP IT!": "11-meow-zasah-2",
	"I... can't... move...": "12-meow-ztuhnuti",
	"Welcome to +Plays Co.! Meet Meow, the star of our stage... she loves new friends.": "13-kazeta-1",
	"Remember: never leave Meow alone in the dark.": "14-kazeta-2",
}
var voice_player: AudioStreamPlayer
var voices: Dictionary = VOICES
var map_path := MAP
var markers_path := MARKERS
const SettingsScreen := preload("res://scripts/settings_screen.gd")

var map: Node3D
var player: CharacterBody3D
var cam: Camera3D
var flash: SpotLight3D
var gun: Node3D
var meow: MeowRig
var mk := {}          # značky z mapy (Player_Spawn, Meow_Spawn, ...)
var interacts := []   # {pos, text, cb, on}
var state := "intro"
var has_electro := false
var hits := 0
var stun := 0.0
var shot_cd := 0.0
var t := 0.0
var yaw := 0.0
var pitch := 0.0
var crouch := false
var controls_on := true
var peek_t := 0.0
var seen_stage := false
var visited_far := false
var tape_t := 0.0
# UI
var hud: CanvasLayer
var obj_label: Label
var sub_label: Label
var prompt_btn: Button
var fire_btn: Button
var crouch_btn: Button
var charge_bar: ColorRect
var fade: ColorRect
var vhs_mat: ShaderMaterial
var tape_label: Label
var joy_base: Control
var joy_knob: Control
var joy_id := -1
var joy_vec := Vector2.ZERO
var look_id := -1
var pause_layer: CanvasLayer
var inv_items := []
var bolts := []      # aktivní blesky [mesh, ttl]
var meow_light: OmniLight3D
var sfx_players := {}
var crackle: AudioStreamPlayer3D
var current_interact = null
var kick := 0.0
var shake := 0.0
var was_floor := true
var land_dip := 0.0
var motes: CPUParticles3D
var red_flash: ColorRect
var lamp_lights := []
var flash_btn: Button
var flash_on := true
var jump_req := false

func _ready() -> void:
	_env()
	map = load(map_path).instantiate(); add_child(map)
	_scan_map()
	_player()
	_meow()
	_build_hud()
	_make_motes()
	_setup_interacts()
	for n in ["electro_shot", "meow_scream", "stinger"]:
		var p := AudioStreamPlayer.new(); p.stream = load(SND + n + ".wav"); p.bus = "SFX"; add_child(p); sfx_players[n] = p
	crackle = AudioStreamPlayer3D.new(); crackle.stream = load(SND + "electro_crackle.wav"); crackle.bus = "SFX"
	(crackle.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	(crackle.stream as AudioStreamWAV).loop_end = 44100 * 3 / 2
	if meow: meow.add_child(crackle); crackle.position.y = 1.5
	else: add_child(crackle)
	Engine.physics_ticks_per_second = clampi(int(round(DisplayServer.screen_get_refresh_rate(-1))), 60, 120) if DisplayServer.screen_get_refresh_rate(-1) > 0 else 60
	if OS.get_cmdline_user_args().has("--continue"): get_tree().set_meta("ch1_continue", true)
	if get_tree().has_meta("ch1_continue"):
		get_tree().remove_meta("ch1_continue"); _load_checkpoint()
	else:
		_intro()
	fade.color.a = 1.0
	await _warmup_shaders()
	create_tween().tween_property(fade, "color:a", 0.0, 1.5)
	_debug_hooks()

# ---------------------------------------------------------------- svět
func _env() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color("#05060a")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("#3a4060"); e.ambient_light_energy = 0.12
	e.fog_enabled = true; e.fog_light_color = Color("#0b0c14"); e.fog_density = 0.04
	e.adjustment_enabled = true; e.adjustment_brightness = Settings.brightness
	we.environment = e; add_child(we)
	var moon := DirectionalLight3D.new(); moon.light_color = Color("#6f86c8"); moon.light_energy = 0.18; moon.rotation_degrees = Vector3(-35, 30, 0); add_child(moon)

func _scan_map() -> void:
	# značky (spawny, triggery) z JSON – mapa je sloučená kvůli výkonu
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(markers_path))
	for k in data.markers: var v: Array = data.markers[k]; mk[k] = Vector3(v[0], v[1], v[2])
	for n in map.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name)
		if nm.begins_with("Col_"):
			n.create_trimesh_collision(); n.visible = false        # neviditelná kolizní síť
		elif nm.begins_with("Taser_") or nm.begins_with("M_"): pass
		else: n.create_trimesh_collision()                          # dveře apod.
	# slabé světlo u části stropních lamp
	var lamps: Array = data.lamps
	for i in range(0, lamps.size(), 12):
		var l := OmniLight3D.new(); add_child(l); l.global_position = Vector3(lamps[i][0], lamps[i][1] - 0.6, lamps[i][2])
		l.light_color = Color("#ffcf9a"); l.omni_range = 6.5; l.light_energy = 0.35; lamp_lights.append(l)
	# pódium Meow
	var sp := SpotLight3D.new(); add_child(sp); sp.global_position = mk.get("Meow_Spawn", Vector3(0, 0.6, 67)) + Vector3(0, 7, -4)
	sp.look_at(mk.get("Meow_Spawn", Vector3(0, 0.6, 67)) + Vector3(0, 1.2, 0)); sp.light_energy = 3.0; sp.spot_range = 14; sp.spot_angle = 28; sp.light_color = Color("#fff0d8")

func _mpos(n: String, def := Vector3.ZERO) -> Vector3:
	return mk.get(n, def)

# ---------------------------------------------------------------- hráč
func _player() -> void:
	player = CharacterBody3D.new(); add_child(player)
	player.collision_layer = 2; player.collision_mask = 1 | 4
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.32; cap.height = 1.7
	cs.shape = cap; cs.position.y = 0.85; cs.name = "Shape"; player.add_child(cs)
	cam = Camera3D.new(); cam.position.y = 1.6; cam.fov = Settings.g("fov"); cam.near = 0.03; player.add_child(cam)
	flash = SpotLight3D.new(); flash.light_energy = 3.2; flash.spot_range = 22; flash.spot_angle = 28; flash.spot_attenuation = 1.2; flash.light_color = Color("#fff4dc")
	flash.shadow_enabled = false   # stíny baterky jsou na mobilu drahé
	cam.add_child(flash); flash.position = Vector3(0.15, -0.1, 0)
	_place_player(_mpos("Player_Spawn", Vector3(0, 0, -24)), PI)

func _place_player(p: Vector3, y: float) -> void:
	player.global_position = p + Vector3(0, 0.05, 0); yaw = y; pitch = 0.0
	player.velocity = Vector3.ZERO

func _set_crouch(on: bool) -> void:
	if not on:
		# vstát jen když nad hlavou není strop
		var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3(0, 0.5, 0), player.global_position + Vector3(0, 1.85, 0), 1)
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty(): return
	crouch = on
	var cap: CapsuleShape3D = player.get_node("Shape").shape
	cap.height = 0.9 if on else 1.7; player.get_node("Shape").position.y = cap.height / 2.0
	if crouch_btn: crouch_btn.text = "STAND" if on else "CROUCH"

func _physics_process(dt: float) -> void:
	t += dt
	shot_cd = maxf(shot_cd - dt, 0.0)
	var move := joy_vec
	var kb := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if Input.is_key_pressed(KEY_A): kb.x -= 1
	if Input.is_key_pressed(KEY_D): kb.x += 1
	if Input.is_key_pressed(KEY_W): kb.y -= 1
	if Input.is_key_pressed(KEY_S): kb.y += 1
	if kb.length() > 0.1: move = kb.limit_length(1.0)
	if not controls_on: move = Vector2.ZERO
	player.rotation.y = yaw
	var basis := player.global_transform.basis
	var dir := (basis.z * move.y + basis.x * move.x)
	var spd := 1.6 if crouch else 3.6
	var tv := dir * spd   # plynulé rozjíždění / brzdění
	var acc := 12.0 if dir.length() > 0.05 else 16.0
	player.velocity.x = lerpf(player.velocity.x, tv.x, minf(dt * acc, 1.0)); player.velocity.z = lerpf(player.velocity.z, tv.z, minf(dt * acc, 1.0))
	if player.is_on_floor():
		player.velocity.y = -0.5
		if jump_req and not crouch and controls_on: player.velocity.y = 4.6   # malý skok
	else:
		player.velocity.y -= 14.0 * dt
	jump_req = false
	player.move_and_slide()
	# malé schody / hrany (sutí, schod u ventilace)
	if dir.length() > 0.1 and player.is_on_wall() and player.is_on_floor():
		var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3(0, 0.45, 0) + dir.normalized() * 0.5, player.global_position + dir.normalized() * 0.5 - Vector3(0, 0.05, 0), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit.position.y - player.global_position.y < 0.42:
			player.global_position.y = hit.position.y + 0.02
	# pohupování kamery
	var target_h := 0.75 if crouch else 1.6
	var bob := sin(t * 9.0) * 0.035 * minf(move.length(), 1.0) * float(Settings.g("head_bob"))
	if state == "end": return
	if player.is_on_floor() and not was_floor: land_dip = 0.12   # dopad po skoku
	was_floor = player.is_on_floor()
	land_dip = lerpf(land_dip, 0.0, minf(dt * 9.0, 1.0))
	cam.position.y = lerpf(cam.position.y, target_h - land_dip, minf(dt * 8.0, 1.0)) + bob * 0.2
	kick = lerpf(kick, 0.0, minf(dt * 10.0, 1.0)); shake = maxf(shake - dt * 1.5, 0.0)
	cam.rotation.x = pitch + kick
	cam.rotation.z = sin(t * 7.0) * 0.004 * minf(move.length(), 1.0) * float(Settings.g("head_bob")) + randf_range(-1, 1) * shake * 0.02 * float(Settings.g("camera_shake"))
	cam.h_offset = randf_range(-1, 1) * shake * 0.03 * float(Settings.g("camera_shake"))
	if motes: motes.global_position = cam.global_position - cam.global_transform.basis.z * 2.5
	if player.global_position.y < -10: _place_player(_mpos("Player_Spawn"), PI)
	_events(dt)
	_boss(dt)

func _process(dt: float) -> void:
	tape_t += dt
	if state != "end":
		player.rotation.y = yaw   # rozhlížení každý snímek (plynulé)
	if tape_label: tape_label.text = "REC ● %02d:%02d:%02d" % [int(tape_t / 3600), int(tape_t / 60) % 60, int(tape_t) % 60]
	if gun:
		var sway := Vector2(sin(t * 1.3), sin(t * 2.1)) * 0.004 + joy_vec * 0.01
		gun.position = Vector3(0.24 + sway.x, -0.22 + sway.y + (0.03 if shot_cd > 0.9 else 0.0), -0.42)
	if charge_bar: charge_bar.scale.x = 1.0 - shot_cd / 1.2
	for b in bolts.duplicate():
		b[1] -= dt
		if b[1] <= 0: b[0].queue_free(); bolts.erase(b)
	if meow_light:
		meow_light.light_energy = (2.5 + randf() * 4.0) if meow.pose in ["stunned", "frozen"] else 0.0
		if meow.pose in ["stunned", "frozen"] and randf() < 0.35: _bolt_around(meow.global_position + Vector3(0, 1.3, 0), 1.3, 0.08)
	_update_prompt()
	# blikající, slabé lampy – noční továrna
	for i in lamp_lights.size():
		if randf() < 0.01: lamp_lights[i].light_energy = randf_range(0.0, 0.2)
		else: lamp_lights[i].light_energy = lerpf(lamp_lights[i].light_energy, 0.35, dt * 3.0)
	if vhs_mat: vhs_mat.set_shader_parameter("glitch", maxf(0.0, (vhs_mat.get_shader_parameter("glitch") as float) - dt * 1.5))

# ---------------------------------------------------------------- ovládání (dotyk + klávesnice/myš)
func _unhandled_input(e: InputEvent) -> void:
	if not controls_on: return
	var sens := 0.0045 * Settings.sensitivity
	var inv := -1.0 if Settings.g("invert_y") == 1 else 1.0
	if e is InputEventScreenTouch:
		var left_side: bool = (e.position.x < get_viewport().get_visible_rect().size.x * 0.45) != (Settings.g("left_handed") == 1)
		if e.pressed:
			if left_side and joy_id == -1:
				joy_id = e.index; joy_base.position = e.position - joy_base.size / 2; joy_base.modulate.a = 1.0
				joy_knob.position = joy_base.size / 2 - joy_knob.size / 2
			elif look_id == -1: look_id = e.index
		else:
			if e.index == joy_id: joy_id = -1; joy_vec = Vector2.ZERO; joy_base.modulate.a = 0.35; joy_knob.position = joy_base.size / 2 - joy_knob.size / 2
			if e.index == look_id: look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == joy_id:
			var c := joy_base.position + joy_base.size / 2
			var v: Vector2 = (e.position - c).limit_length(70.0 * Settings.g("joy_size"))
			joy_knob.position = joy_base.size / 2 + v - joy_knob.size / 2
			joy_vec = v / (70.0 * Settings.g("joy_size"))
		elif e.index == look_id:
			yaw -= e.relative.x * sens; pitch = clampf(pitch - e.relative.y * sens * inv, -1.35, 1.35)
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * sens * 0.6; pitch = clampf(pitch - e.relative.y * sens * 0.6 * inv, -1.35, 1.35)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_E: _do_interact()
			KEY_SPACE: jump_req = true
			KEY_L, KEY_Q: _toggle_flash()
			KEY_F: _fire()
			KEY_C, KEY_CTRL: _set_crouch(not crouch)
			KEY_TAB, KEY_I: _open_pause(true)
			KEY_ESCAPE: _open_pause(false)
	elif e is InputEventMouseButton and e.pressed and not OS.has_feature("mobile"):
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif e.button_index == MOUSE_BUTTON_LEFT: _fire()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if controls_on and not get_tree().paused: _open_pause(false)

# ---------------------------------------------------------------- interakce
func _setup_interacts() -> void:
	_add_interact(_mpos("Purple_Door_Interact", Vector3(0, 1.2, 13.2)), "OPEN", func():
		_open_door(["Purple_Door_10"], Vector3.ZERO, true); Settings.sfx(Settings.SFX_ZAP, -10.0))
	_add_interact(_mpos("Taser_Pickup", Vector3(-35, 0.1, 44)) + Vector3(0, 0.5, 0), "TAKE ELECTRO", func(): _give_electro(true), 3.0)
	_add_interact(_mpos("Door_Interact", Vector3(-33, 1.2, 57.5)), "OPEN", func():
		_open_door(["Door_HalfOpen", "Door_Knob"], Vector3.ZERO, true, -1.6))
	_add_interact(_mpos("Grate_Interact", Vector3(-25.6, 1.2, 66)), "CRAWL IN", func():
		_set_crouch(true); _place_player(_mpos("Vent_Crawl_Start", Vector3(-24.5, 0.6, 66)) + Vector3(0.4, 0, 0), -PI / 2)
		_objective("Follow the vent."))
	_add_interact(_mpos("VHS_Interact", Vector3(-29, 0.8, 38.7)), "PLAY TAPE", func(): _play_tape())
	# dokument o Meow ležící na zemi (místnost s Electrem)
	var dp := Vector3(-38.5, 0.0, 49.0)
	var doc := _paper_node(); add_child(doc); doc.global_position = dp + Vector3(0, 0.01, 0); doc.rotation = Vector3(-PI / 2, 0.4, 0)
	doc_node = doc
	_add_interact(dp + Vector3(0, 0.3, 0), "PICK UP", func(): _pickup_doc(true), 2.4)
	for k in mk.keys():
		if String(k).begins_with("FakeDoor_Locked_"):
			_add_interact(mk[k] + Vector3(0, 0.3, 0), "LOCKED", func(): _subtitle("", "It's locked.", 1.5), 2.2, false)

func _add_interact(p: Vector3, text: String, cb: Callable, dist := 2.6, once := true) -> void:
	interacts.append({"pos": p, "text": text, "cb": cb, "on": true, "dist": dist, "once": once})

func _update_prompt() -> void:
	current_interact = null
	if not controls_on or not prompt_btn: return
	var best := 0.93
	var fwd := -cam.global_transform.basis.z
	for it in interacts:
		if not it.on: continue
		var d: Vector3 = it.pos - cam.global_position
		if d.length() > it.dist: continue
		var dot := fwd.dot(d.normalized())
		if dot > best or d.length() < 1.0: best = dot; current_interact = it
	prompt_btn.visible = current_interact != null
	if current_interact: prompt_btn.text = "◉ " + tr(current_interact.text)

func _do_interact() -> void:
	if current_interact == null: return
	var it = current_interact
	if it.once: it.on = false
	Settings.vibrate(20)
	it.cb.call()

func _open_door(prefixes: Array, offset: Vector3, swing := false, angle := 1.7) -> void:
	for n in map.find_children("*", "MeshInstance3D", true, false):
		for p in prefixes:
			if String(n.name).begins_with(p):
				for c in n.get_children(): if c is StaticBody3D: c.queue_free()
				var tw := create_tween()
				if swing:
					var side := 1.0 if n.position.x > 0 else -1.0
					tw.tween_property(n, "position", n.position + Vector3(side * 0.7, 0, 0.75), 0.9)
					tw.parallel().tween_property(n, "rotation:y", n.rotation.y + angle * side, 0.9)
				else:
					tw.tween_property(n, "position", n.position + offset, 1.2)
				break

func _give_electro(announce: bool) -> void:
	has_electro = true
	for n in map.find_children("Taser_*", "MeshInstance3D", true, false): n.visible = false
	gun = load("res://assets/models/W1_Electro.glb").instantiate(); cam.add_child(gun)
	gun.scale = Vector3.ONE * 0.95; gun.rotation = Vector3(0, PI, 0)    # hlaveň dopředu
	var gl := OmniLight3D.new(); gl.light_color = Color("#5fdcef"); gl.light_energy = 0.4; gl.omni_range = 0.8; gun.add_child(gl)
	fire_btn.visible = true; charge_bar.get_parent().visible = true
	inv_items.append(["ELECTRO", "Handmade shock device. Stuns toys for a short time. Recharges after every shot. Drag to rotate.", Color("#5fdcef"), "res://assets/models/W1_Electro.glb"])
	if announce:
		_vhs_glitch(0.6); _toast("NEW ITEM:  ELECTRO")
		_objective("Find a way deeper into the factory.")
		state = "electro"
		get_tree().create_timer(3.0).timeout.connect(func(): _save_checkpoint("electro"))

var tape_layer: CanvasLayer
func _play_tape() -> void:
	# VHS kazeta na televizi u Electra – pustí se video (+Plays intro + Training tape #3) přes celou obrazovku
	get_tree().paused = true
	tape_layer = CanvasLayer.new(); tape_layer.layer = 14; tape_layer.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(tape_layer)
	var root := Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); tape_layer.add_child(root)
	var bg := ColorRect.new(); bg.color = Color.BLACK; bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(bg)
	# stará televize – rámeček
	var tv := Panel.new(); tv.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	tv.offset_left = -560; tv.offset_right = 560; tv.offset_top = -330; tv.offset_bottom = 300
	var sb := StyleBoxFlat.new(); sb.bg_color = Color("#1a1612"); sb.border_color = Color("#3a2f25"); sb.set_border_width_all(26); sb.set_corner_radius_all(40)
	sb.shadow_color = Color(VUI.PURPLE, 0.35); sb.shadow_size = 12; tv.add_theme_stylebox_override("panel", sb); root.add_child(tv)
	var vp := VideoStreamPlayer.new(); vp.stream = load("res://assets/video/tape_electro.ogv"); vp.expand = true
	vp.position = Vector2(40, 36); vp.size = Vector2(1040, 545); vp.bus = "Voice"; tv.add_child(vp)
	var crt := ColorRect.new(); crt.position = vp.position; crt.size = vp.size; crt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/vhs.gdshader"); m.set_shader_parameter("strength", 0.55); m.set_shader_parameter("glitch", 0.0)
	crt.material = m; tv.add_child(crt)
	var led := VUI.lab("● PLAY", 20, Color("#ff5a5a")); led.position = Vector2(60, 590); tv.add_child(led)
	var stop := VUI.button("■ STOP", 220, 52, 22); stop.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	stop.position = Vector2(-260, -78); stop.process_mode = Node.PROCESS_MODE_ALWAYS; root.add_child(stop)
	stop.pressed.connect(_tape_end); vp.finished.connect(_tape_end)
	Settings.sfx(Settings.SFX_PLAY)
	vp.play()
	var gl := create_tween().set_loops(); gl.bind_node(crt)
	gl.tween_callback(func(): m.set_shader_parameter("glitch", 0.5 if randf() < 0.15 else 0.0)); gl.tween_interval(0.25)

func _tape_end() -> void:
	if not tape_layer: return
	tape_layer.queue_free(); tape_layer = null
	get_tree().paused = false
	Settings.sfx(Settings.SFX_KLIK); _vhs_glitch(0.6)
	inv_items.append(["VHS TAPE #1", "\"+Plays Factory – Training tape #3, Jun. 14 1979. Meet Electro, your factory safety tool. It recharges after every shot.\"", Color("#ffe14a")])
	_toast("NEW ITEM:  VHS TAPE #1")

# ---------------------------------------------------------------- checkpointy
const CP_POS := {"lobby": [Vector3(0, 0, 5), PI], "electro": [Vector3(-35, 0, 46.5), PI], "vent": [Vector3(-16, 0, 84), PI]}
func _save_checkpoint(cp: String) -> void:
	var c := ConfigFile.new(); c.load(SAVE)
	c.set_value("ch1", "checkpoint", cp)
	var names := []
	for it in inv_items: names.append(it[0])
	c.set_value("ch1", "items", names)
	c.save(SAVE)
	_cp_toast()

func _cp_toast(txt := "▣ CHECKPOINT SAVED") -> void:
	var l := VUI.lab(txt, 22, VUI.YELLOW)
	l.anchor_left = 1; l.anchor_right = 1; l.offset_left = -330; l.offset_top = 96
	l.add_theme_color_override("font_shadow_color", VUI.PURPLE); l.add_theme_constant_override("shadow_offset_x", 2)
	hud.add_child(l)
	var tw := create_tween(); tw.tween_property(l, "modulate:a", 0.3, 0.4).set_delay(0.3); tw.tween_property(l, "modulate:a", 1.0, 0.4)
	tw.tween_interval(1.6); tw.tween_property(l, "modulate:a", 0.0, 0.6); tw.tween_callback(l.queue_free)

static func has_save() -> bool:
	var c := ConfigFile.new()
	return c.load(SAVE) == OK and c.has_section_key("ch1", "checkpoint")

static func clear_save() -> void:
	var c := ConfigFile.new(); c.load(SAVE)
	if c.has_section("ch1"): c.erase_section("ch1")
	c.save(SAVE)

func _load_checkpoint() -> void:
	var c := ConfigFile.new(); c.load(SAVE)
	var cp: String = c.get_value("ch1", "checkpoint", "lobby")
	var items: Array = c.get_value("ch1", "items", [])
	# dveře už otevřené, Meow už z pódia zmizela (pokud jsme dál než lobby)
	_open_door(["Glass_Front_Panel"], Vector3(0, -4.6, 0))
	for it in interacts: if it.text == "OPEN" and it.pos.z < 14: it.on = false
	if cp != "lobby":
		_open_door(["Purple_Door_10"], Vector3.ZERO, true)
		meow.visible = false; meow.process_mode = Node.PROCESS_MODE_DISABLED; visited_far = true
	if "ELECTRO" in items: _give_electro(false); _disable_interact("TAKE ELECTRO")
	for nm in items:
		if String(nm).begins_with("DOSSIER"): _pickup_doc(false)
		if String(nm).begins_with("VHS"): inv_items.append(["VHS TAPE #1", "\"+Plays Factory – Training tape #3, Jun. 14 1979. Meet Electro, your factory safety tool. It recharges after every shot.\"", Color("#ffe14a")]); _disable_interact("PLAY TAPE")
	match cp:
		"lobby": state = "intro"; _objective("Find out what happened here.")
		"electro": state = "electro"; _objective("Find a way deeper into the factory.")
		"vent":
			state = "vent_done"; _objective("Find a way out.")
			_open_door(["Door_HalfOpen", "Door_Knob"], Vector3.ZERO, true, -1.6); _disable_interact("OPEN")
	var p: Array = CP_POS.get(cp, CP_POS.lobby)
	_place_player(p[0], p[1])
	_show_controls(true)
	_cp_toast("▶ CHECKPOINT LOADED")

func _disable_interact(text: String) -> void:
	for it in interacts: if it.text == text: it.on = false

# ---------------------------------------------------------------- intro (animace vstupu do budovy)
var intro_tw: Tween
var bars := []
func _intro() -> void:
	controls_on = false; state = "cutscene"
	for b in [0, 1]:
		var r := ColorRect.new(); r.color = Color.BLACK; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.anchor_right = 1; r.anchor_top = b; r.anchor_bottom = b
		r.offset_top = -90 if b == 1 else 0; r.offset_bottom = 0 if b == 1 else 90
		hud.add_child(r); bars.append(r)
	_show_controls(false)
	var spawn := _mpos("Player_Spawn", Vector3(0, 0, -24))
	var door := _mpos("Glass_Door_Interact", Vector3(0, 1, -0.6))
	_place_player(spawn, PI); pitch = 0.12
	intro_tw = create_tween()
	intro_tw.tween_interval(1.2)
	intro_tw.tween_callback(func(): _subtitle("", "2006. +Plays Co. ... closed for years.", 3.5))
	intro_tw.tween_property(player, "global_position", Vector3(0, spawn.y + 0.05, door.z - 2.2), 7.0).set_trans(Tween.TRANS_SINE)
	intro_tw.parallel().tween_property(self, "pitch", 0.0, 7.0)
	intro_tw.parallel().tween_callback(func(): _subtitle("", "I have to know what happened in there.", 3.0)).set_delay(maxf(3.8, (load(V + "01-intro-hrac-1.mp3") as AudioStream).get_length() + 0.5))
	intro_tw.tween_callback(func(): _open_door(["Glass_Front_Panel"], Vector3(0, -4.6, 0)); Settings.sfx(Settings.SFX_ZAP, -12.0))
	intro_tw.tween_interval(1.3)
	intro_tw.tween_property(player, "global_position", Vector3(0, 0.05, 5.0), 3.0).set_trans(Tween.TRANS_SINE)
	intro_tw.tween_callback(_intro_end)

func _intro_end() -> void:
	if state != "cutscene": return
	if intro_tw and intro_tw.is_valid(): intro_tw.kill()
	_open_door(["Glass_Front_Panel"], Vector3(0, -4.6, 0))
	_place_player(Vector3(0, 0, 5.0), PI)
	for b in bars: create_tween().tween_property(b, "modulate:a", 0.0, 0.6).finished.connect(b.queue_free)
	bars.clear(); _show_controls(true)
	state = "intro"; controls_on = true
	_toast("CHAPTER 1 – THE MEOW")
	_objective("Find out what happened here.")
	_save_checkpoint("lobby")

func _show_controls(on: bool) -> void:
	for c in hud.get_child(0).get_children():
		if c is Button or c == joy_base or c == obj_label:
			if c == fire_btn and not has_electro: continue
			if c == prompt_btn and on: continue
			c.visible = on

func _input(e: InputEvent) -> void:
	# klepnutím přeskočit intro
	if state == "cutscene" and ((e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed):
		_intro_end()

# ---------------------------------------------------------------- Meow + události
func _meow() -> void:
	meow = MeowRig.new(); add_child(meow)
	meow.global_position = _mpos("Meow_Spawn", Vector3(0, 0.6, 67)); meow.face(meow.global_position + Vector3(0, 0, -5))
	meow.set_pose("welcome"); meow.target_cam = cam
	meow.set_physics_process(true)
	meow_light = OmniLight3D.new(); meow_light.light_color = Color("#7fe8ff"); meow_light.omni_range = 5; meow_light.light_energy = 0
	meow.add_child(meow_light); meow_light.position.y = 1.4

func _events(dt: float) -> void:
	var pp := player.global_position
	match state:
		"intro":
			# 1) hráč jde k pódiu – Meow tam stojí
			if pp.distance_to(_mpos("Meow_Cutscene_Trigger", Vector3(0, 0, 52))) < 7.0:
				state = "stage"; seen_stage = true
				sfx_players.stinger.play(); _vhs_glitch(0.4)
				_subtitle("", "That's... Meow. The star of the show.", 3.0)
				_objective("Look around the factory.")
		"stage":
			# 2) daleko pryč (fialová místnost) → Meow zmizí
			if pp.distance_to(_mpos("Zone_Purple_Trigger", Vector3(-33, 0, 30))) < 7.0:
				state = "gone"; meow.visible = false; meow.process_mode = Node.PROCESS_MODE_DISABLED
		"gone":
			if pp.distance_to(_mpos("Meow_Spawn")) < 14.0 and not visited_far:
				visited_far = true; sfx_players.stinger.play(); _vhs_glitch(0.8)
				_subtitle("", "Wait... where did it go?", 3.0)
				_subtitle("MEOW", "(whisper) Where are you going, friend?", 3.0, (load(V + "04-prazdne-podium-hrac.mp3") as AudioStream).get_length() + 0.8)
		"electro":
			# 3) Meow vykukuje ze dveří
			var peek := _mpos("Meow_Peek_Behind_Door", Vector3(-33, 0, 59.5))
			if pp.distance_to(peek) < 11.0 and pp.z < peek.z - 2.0:
				state = "peek"; peek_t = 0.0
				meow.process_mode = Node.PROCESS_MODE_INHERIT; meow.visible = true
				meow.global_position = peek + Vector3(0.9, 0, 0.6); meow.face(pp)
				meow.set_pose("peek"); meow.lean = 0.0
				_subtitle("MEOW", "Peekaboo... I see you.", 3.0)
				var tw := create_tween(); tw.tween_property(meow, "lean", 0.35, 1.2)
				tw.parallel().tween_property(meow, "global_position", peek + Vector3(0.45, 0, 0.5), 1.2)
		"peek":
			peek_t += dt
			if peek_t > 3.5 or pp.distance_to(meow.global_position) < 5.0:
				state = "after_peek"; sfx_players.stinger.play(); _vhs_glitch(0.5)
				var tw := create_tween(); tw.tween_property(meow, "global_position", meow.global_position + Vector3(1.4, 0, 1.4), 0.25)
				tw.tween_callback(func(): meow.visible = false; meow.process_mode = Node.PROCESS_MODE_DISABLED)
				_subtitle("", "It moved. It's watching me...", 3.0)
		"after_peek", "vent_done":
			# 4) další část mapy – Meow nikde
			if pp.distance_to(_mpos("Vent_Crawl_End", Vector3(-16, 0.6, 82.5))) < 2.5 and state == "after_peek":
				state = "vent_done"; _objective("Find a way out."); _save_checkpoint("vent")
				_subtitle("", "Too quiet. Way too quiet...", 3.0)
			if state == "vent_done" and pp.distance_to(_mpos("BossFight_Trigger", Vector3(-16, 0, 86))) < 4.0:
				_start_boss()

# ---------------------------------------------------------------- souboj
func _start_boss() -> void:
	state = "boss"; hits = 0
	if crouch: _set_crouch(false)
	meow.process_mode = Node.PROCESS_MODE_INHERIT; meow.visible = true
	meow.global_position = _mpos("Boss_Spawn", Vector3(-10, 0, 96)); meow.face(player.global_position)
	meow.set_pose("stand"); stun = 1.6
	sfx_players.stinger.play(); _vhs_glitch(1.0)
	_subtitle("MEOW", "You left me alone... in the dark.", 2.5)
	_objective_raw(tr("Stun Meow with ELECTRO!  (%d/%d)") % [hits, HITS_TO_WIN])

func _boss(dt: float) -> void:
	if state != "boss": return
	if stun > 0.0:
		stun -= dt; meow.velocity = Vector3.ZERO
		if stun <= 0.0: meow.set_pose("chase"); crackle.stop()
		return
	var to := player.global_position - meow.global_position; to.y = 0
	meow.face(player.global_position)
	var spd := 2.5 + hits * 0.45
	meow.velocity = to.normalized() * spd + Vector3(0, -9.0, 0)
	meow.move_and_slide()
	if to.length() < 1.25: _jumpscare()

func _fire() -> void:
	if not has_electro or shot_cd > 0.0 or not controls_on: return
	shot_cd = 1.2
	sfx_players.electro_shot.play(); Settings.vibrate(40)
	var from := cam.global_position + cam.global_transform.basis * Vector3(0.22, -0.18, -0.6)
	var fwd := -cam.global_transform.basis.z
	var end := cam.global_position + fwd * 22.0
	var hit_meow := false
	if state == "boss" and meow.visible:
		var mc := meow.global_position + Vector3(0, 1.3, 0)
		var d := mc - cam.global_position
		if d.length() < 22.0 and fwd.dot(d.normalized()) > 0.93:
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, mc, 1)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				hit_meow = true; end = mc
	if not hit_meow:
		var q2 := PhysicsRayQueryParameters3D.create(cam.global_position, end, 1)
		var r := get_world_3d().direct_space_state.intersect_ray(q2)
		if not r.is_empty(): end = r.position
	_bolt(from, end, 0.18, 0.04, 0.03)
	_bolt(from, end, 0.14, 0.025, 0.015)
	_bolt(from, end, 0.1, 0.06, 0.008)
	for i in 3:   # odbočky blesku
		var m := from.lerp(end, randf_range(0.3, 0.8))
		_bolt(m, m + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * randf_range(0.4, 1.2), 0.12, 0.2, 0.008)
	_sparks(end, Color("#9ff4ff"), 40 if hit_meow else 22)
	_sparks(from, Color("#ffffff"), 10, 0.15)
	kick = 0.06; shake = maxf(shake, 0.25)
	var fl := OmniLight3D.new(); fl.light_color = Color("#8fefff"); fl.light_energy = 6; fl.omni_range = 7; add_child(fl); fl.global_position = from
	create_tween().tween_property(fl, "light_energy", 0.0, 0.25).finished.connect(fl.queue_free)
	if hit_meow: _hit_meow()

func _hit_meow() -> void:
	hits += 1
	_sparks(meow.global_position + Vector3(0, 1.4, 0), Color("#5fdcef"), 60, 1.0)
	_flash_screen(Color(0.6, 0.95, 1.0, 0.35))
	crackle.play()
	_vhs_glitch(0.7)
	if hits >= HITS_TO_WIN:
		_win(); return
	stun = 3.0; meow.set_pose("stunned")
	_objective_raw(tr("Stun Meow with ELECTRO!  (%d/%d)") % [hits, HITS_TO_WIN])
	_subtitle("MEOW", ["Ow... that tickles!", "STOP IT!"][hits - 1], 2.0)

# 6) Meow ztuhne v bleskách → konec kapitoly
## 6) třetí zásah: filmová animace – Meow se usmaží elektřinou, zčerná, kouří se z ní a zhroutí se
var charred_mats := []
func _win() -> void:
	state = "end"; controls_on = false; _show_controls(false); _objective("")
	meow.set_pose("stunned"); meow.target_cam = cam
	shake = 1.0; _flash_screen(Color(0.85, 0.97, 1.0, 0.8))
	_subtitle("MEOW", "I... can't... move...", 3.0)
	# filmové pruhy
	for k in [0, 1]:
		var r := ColorRect.new(); r.color = Color.BLACK; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.anchor_right = 1; r.anchor_top = k; r.anchor_bottom = k
		r.offset_top = -90 if k == 1 else 0; r.offset_bottom = 0 if k == 1 else 90
		r.modulate.a = 0.0; hud.get_child(0).add_child(r); create_tween().tween_property(r, "modulate:a", 1.0, 0.5)
	if gun: gun.visible = false
	cam.h_offset = 0; cam.v_offset = 0; cam.rotation.z = 0
	# kamera se odpojí od hráče a krouží kolem Meow
	var mp := meow.global_position
	var start := cam.global_transform
	cam.top_level = true; cam.global_transform = start
	var dir := (cam.global_position - mp); dir.y = 0; dir = dir.normalized()
	var a0 := atan2(dir.x, dir.z)
	var tw := create_tween()
	# 1) elektrický výboj 2 s – blesky, jiskry, záblesky
	tw.tween_method(func(v: float):
		if randf() < 0.6: _bolt_around(mp + Vector3(0, 1.3, 0), 1.6, 0.08)
		if randf() < 0.25: _sparks(mp + Vector3(randf_range(-0.5, 0.5), randf_range(0.4, 2.3), randf_range(-0.5, 0.5)), Color("#bff6ff"), 25, 0.8)
		var ang := a0 + v * 0.6
		cam.global_position = mp + Vector3(sin(ang) * lerpf(3.2, 2.6, v), lerpf(1.7, 1.5, v), cos(ang) * lerpf(3.2, 2.6, v))
		cam.look_at(mp + Vector3(0, 1.4, 0)), 0.0, 1.0, 2.2)
	# 2) velký výboj – záblesk, Meow zčerná
	tw.tween_callback(func():
		_flash_screen(Color(1, 1, 1, 0.95)); shake = 1.6; Settings.vibrate(300); sfx_players.stinger.play()
		for i in 6: _sparks(mp + Vector3(randf_range(-0.5, 0.5), randf_range(0.3, 2.3), randf_range(-0.5, 0.5)), Color("#ffd27a"), 50, 1.4)
		var burst := OmniLight3D.new(); burst.light_color = Color("#ffb060"); burst.light_energy = 14; burst.omni_range = 14; add_child(burst); burst.global_position = mp + Vector3(0, 1.5, 0)
		create_tween().tween_property(burst, "light_energy", 0.0, 1.5).finished.connect(burst.queue_free)
		var key := SpotLight3D.new(); add_child(key); key.global_position = mp + Vector3(0, 4.5, 0.5); key.look_at(mp + Vector3(0, 1, 0)); key.light_energy = 3.5; key.spot_range = 8; key.spot_angle = 35; key.light_color = Color("#ffd8b0")
		_char_meow(); crackle.stop(); meow.set_pose("defeated"); meow.target_cam = null
		_smoke(mp))
	# 3) pomalý nájezd kamery na kouřící Meow, zhroucení
	tw.tween_method(func(v: float):
		var ang := a0 + 0.6 + v * 0.9
		cam.global_position = mp + Vector3(sin(ang) * lerpf(2.6, 2.0, v), lerpf(1.5, 1.1, v), cos(ang) * lerpf(2.6, 2.0, v))
		cam.look_at(mp + Vector3(0, lerpf(1.4, 0.9, v), 0))
		for m in charred_mats: m.emission = Color(0.1, 0.025, 0.0) * maxf(0.0, (1.0 - v) + randf() * 0.4 * (1.0 - v)), 0.0, 1.0, 5.5)
	tw.tween_interval(0.8)
	tw.tween_property(fade, "color:a", 1.0, 2.0)
	tw.tween_callback(_end_card)

## spálený vzhled: černá, matná, s doutnajícími oranžovými okraji
func _char_meow() -> void:
	for m in meow.find_children("*", "MeshInstance3D", true, false):
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.02, 0.018, 0.016); mat.roughness = 1.0; mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat.emission_enabled = true; mat.emission = Color(0.1, 0.025, 0.0); mat.emission_energy_multiplier = 1.0
		(m as MeshInstance3D).material_override = mat; charred_mats.append(mat)
		for si in (m as MeshInstance3D).get_surface_override_material_count(): (m as MeshInstance3D).set_surface_override_material(si, mat)

## kouř stoupající z Meow
func _smoke(pos: Vector3) -> void:
	for k in 3:
		var p := CPUParticles3D.new(); add_child(p); p.global_position = pos + Vector3(0, 0.6 + k * 0.7, 0)
		p.amount = 40; p.lifetime = 4.0; p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.35
		p.direction = Vector3.UP; p.spread = 20; p.initial_velocity_min = 0.3; p.initial_velocity_max = 0.8
		p.gravity = Vector3(0.05, 0.25, 0); p.scale_amount_min = 0.6; p.scale_amount_max = 1.4
		var sc := Curve.new(); sc.add_point(Vector2(0, 0.3)); sc.add_point(Vector2(1, 2.2)); p.scale_amount_curve = sc
		var m := QuadMesh.new(); m.size = Vector2(0.5, 0.5)
		var mat := StandardMaterial3D.new(); mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = _puff_tex(); m.material = mat; p.mesh = m
		var g := Gradient.new(); g.set_color(0, Color(0.25, 0.24, 0.23, 0.0)); g.set_color(1, Color(0.12, 0.12, 0.12, 0.0))
		g.add_point(0.15, Color(0.3, 0.29, 0.28, 0.7)); g.add_point(0.6, Color(0.2, 0.2, 0.2, 0.4)); p.color_ramp = g

var _puff: Texture2D
func _puff_tex() -> Texture2D:
	if _puff: return _puff
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0, 1) ** 2))
	_puff = ImageTexture.create_from_image(img); return _puff

func _end_card() -> void:
	crackle.stop()
	var c := Control.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hud.add_child(c)
	var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_CENTER); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.offset_left = -500; v.offset_right = 500; v.offset_top = -150; v.offset_bottom = 150; c.add_child(v)
	var a := VUI.lab("CHAPTER 1", 34, VUI.ACCENT); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(a)
	var b := VUI.title("THE MEOW", 76); b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(b)
	var cc := VUI.lab("— COMPLETE —", 30, VUI.YELLOW); cc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(cc)
	var d := VUI.lab("To be continued in Chapter 2 – The Broken Twiny", 22, VUI.DIM); d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(d)
	var cfg := ConfigFile.new(); cfg.load("user://save.cfg"); cfg.set_value("progress", "chapter1_done", true); if cfg.has_section("ch1"): cfg.erase_section("ch1")
	cfg.save("user://save.cfg")
	Settings.sfx(Settings.SFX_ZAP)
	await get_tree().create_timer(6.0).timeout
	get_tree().set_meta("next_scene", "res://scenes/chapter2.tscn")   # plynule pokračuje kapitolou 2
	get_tree().change_scene_to_file("res://scenes/loading.tscn")

# 7) jumpscare
func _jumpscare() -> void:
	if state != "boss": return
	state = "dead"; controls_on = false; _show_controls(false)
	meow.set_pose("jumpscare"); meow.velocity = Vector3.ZERO
	var fwd := -cam.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
	meow.global_position = player.global_position + fwd * 0.75 - Vector3(0, 0.75, 0)
	meow.face(player.global_position)
	meow_light.light_energy = 0
	var jl := OmniLight3D.new(); jl.light_color = Color("#ff5a5a"); jl.light_energy = 3; jl.omni_range = 3; cam.add_child(jl); jl.position = Vector3(0, 0.3, -0.3)
	pitch = 0.05
	sfx_players.meow_scream.play(); Settings.vibrate(400); _vhs_glitch(1.0)
	_flash_screen(Color(1, 0.1, 0.1, 0.55)); shake = 2.0
	var mt := create_tween(); mt.tween_property(meow, "scale", Vector3.ONE * 1.25, 0.12); mt.tween_property(meow, "scale", Vector3.ONE * 1.1, 0.3)
	var tw := create_tween()
	for i in 14:
		tw.tween_callback(func(): cam.h_offset = randf_range(-0.05, 0.05); cam.v_offset = randf_range(-0.05, 0.05); vhs_mat.set_shader_parameter("glitch", randf() * 0.8))
		tw.tween_interval(0.07)
	tw.tween_callback(func(): fade.color = Color.BLACK; fade.color.a = 1.0)
	tw.tween_interval(0.6)
	tw.tween_callback(func():
		get_tree().set_meta("killer", "meow")
		get_tree().set_meta("retry_scene", "res://scenes/chapter1.tscn")
		get_tree().set_meta("ch1_continue", true)
		get_tree().change_scene_to_file("res://scenes/death_screen.tscn"))

# ---------------------------------------------------------------- blesky
## jiskry (částice)
func _sparks(pos: Vector3, col: Color, n: int, spread := 0.4) -> void:
	var p := CPUParticles3D.new(); add_child(p); p.global_position = pos
	p.one_shot = true; p.emitting = true; p.amount = n; p.lifetime = 0.6; p.explosiveness = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = spread * 0.3
	p.direction = Vector3.UP; p.spread = 180; p.initial_velocity_min = 1.5; p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -9, 0); p.scale_amount_min = 0.5; p.scale_amount_max = 1.2
	var m := QuadMesh.new(); m.size = Vector2(0.035, 0.035)
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = col; mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = 5; mat.vertex_color_use_as_albedo = true
	m.material = mat; p.mesh = m
	var g := Gradient.new(); g.set_color(0, Color.WHITE); g.set_color(1, Color(col, 0)); p.color_ramp = g
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

## záblesk přes celou obrazovku
func _flash_screen(c: Color) -> void:
	if not red_flash:
		red_flash = ColorRect.new(); red_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); red_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.get_child(0).add_child(red_flash); hud.get_child(0).move_child(red_flash, 0)
	red_flash.color = c
	create_tween().tween_property(red_flash, "color:a", 0.0, 0.5)

## ledové krystaly kolem ztuhlé Meow
func _ice_crystals() -> void:
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.7, 0.92, 1.0, 0.55); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true; mat.emission = Color("#3fa8ff"); mat.emission_energy_multiplier = 1.2; mat.metallic = 0.5; mat.roughness = 0.05
	for i in 14:
		var c := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.18, randf_range(0.4, 1.1), 0.18); c.mesh = pm; c.material_override = mat
		add_child(c)
		var ang := randf() * TAU
		c.global_position = meow.global_position + Vector3(cos(ang) * randf_range(0.3, 0.7), 0.1, sin(ang) * randf_range(0.3, 0.7))
		c.rotation = Vector3(randf_range(-0.5, 0.5), randf() * TAU, randf_range(-0.5, 0.5))
		c.scale = Vector3.ZERO
		create_tween().tween_property(c, "scale", Vector3.ONE, 0.4).set_delay(i * 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## prach poletující ve světle baterky
func _make_motes() -> void:
	motes = CPUParticles3D.new(); add_child(motes)
	motes.amount = 60; motes.lifetime = 6.0; motes.preprocess = 6.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; motes.emission_box_extents = Vector3(2.5, 1.5, 2.5)
	motes.direction = Vector3(0.2, 0.1, 0); motes.spread = 180; motes.initial_velocity_min = 0.02; motes.initial_velocity_max = 0.08
	motes.gravity = Vector3(0, -0.01, 0); motes.local_coords = false
	var m := QuadMesh.new(); m.size = Vector2(0.012, 0.012)
	var mat := StandardMaterial3D.new(); mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; mat.albedo_color = Color(1, 0.95, 0.85, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.material = mat; motes.mesh = m

func _bolt(a: Vector3, b: Vector3, ttl: float, jitter: float, width := 0.012) -> void:
	var im := ImmediateMesh.new(); var mi := MeshInstance3D.new(); mi.mesh = im
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#bff6ff"); mat.emission_enabled = true; mat.emission = Color("#5fdcef"); mat.emission_energy_multiplier = 4
	mat.no_depth_test = false
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	var segs := 14
	var up := Vector3.UP if absf((b - a).normalized().dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var side := (b - a).cross(up).normalized()
	var prev := a
	var off := (b - a).length() * jitter
	for i in range(1, segs + 1):
		var p := a.lerp(b, float(i) / segs)
		if i < segs: p += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * off
		var w := side * width
		var w2 := up * width
		for q in [[w, -w], [w2, -w2]]:
			im.surface_add_vertex(prev + q[0]); im.surface_add_vertex(prev + q[1]); im.surface_add_vertex(p + q[0])
			im.surface_add_vertex(p + q[0]); im.surface_add_vertex(prev + q[1]); im.surface_add_vertex(p + q[1])
		prev = p
	im.surface_end()
	add_child(mi); bolts.append([mi, ttl])

func _bolt_around(c: Vector3, r: float, ttl: float) -> void:
	var a := c + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * r * 0.6
	var b := c + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * r * 0.7
	_bolt(a, b, ttl, 0.15)

# ---------------------------------------------------------------- HUD (VHS styl jako menu)
func _build_hud() -> void:
	hud = CanvasLayer.new(); hud.layer = 5; add_child(hud)
	var root := Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(root)
	tape_label = VUI.lab("REC ●", 20, Color("#ff5a5a")); tape_label.position = Vector2(28, 18); root.add_child(tape_label)
	var pl := VUI.lab("PLAY ▶   CH.1", 20, VUI.TXT); pl.position = Vector2(28, 44); root.add_child(pl)
	obj_label = VUI.lab("", 22, VUI.YELLOW); obj_label.position = Vector2(28, 80); obj_label.size = Vector2(620, 30); root.add_child(obj_label)
	obj_label.add_theme_color_override("font_shadow_color", VUI.PURPLE); obj_label.add_theme_constant_override("shadow_offset_x", 2)
	sub_label = VUI.lab("", 28, Color("#f2deb2")); sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); sub_label.offset_left = -380; sub_label.offset_right = 380
	sub_label.offset_top = -270; sub_label.offset_bottom = -190; root.add_child(sub_label)
	# zaměřovač
	var ch := ColorRect.new(); ch.color = Color(1, 1, 1, 0.7); ch.size = Vector2(6, 6); ch.set_anchors_and_offsets_preset(Control.PRESET_CENTER); ch.offset_left = -3; ch.offset_top = -3; ch.offset_right = 3; ch.offset_bottom = 3
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(ch)
	# retro joystick (arkádový: hranatá základna se šipkami, červená kulička)
	var js := float(Settings.g("joy_size"))
	joy_base = Panel.new(); joy_base.size = Vector2(190, 190) * js; joy_base.position = Vector2(80, 470 - 20 * js); joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.02, 0.02, 0.05, 0.45); sb.border_color = VUI.ACCENT; sb.set_border_width_all(3); sb.set_corner_radius_all(int(26 * js))
	sb.shadow_color = Color(VUI.PURPLE, 0.6); sb.shadow_offset = Vector2(4, 3); sb.shadow_size = 1
	joy_base.add_theme_stylebox_override("panel", sb); root.add_child(joy_base)
	for ar in [["▲", Vector2(0.5, 0.1)], ["▼", Vector2(0.5, 0.9)], ["◀", Vector2(0.1, 0.5)], ["▶", Vector2(0.9, 0.5)]]:
		var al := VUI.lab(ar[0], int(20 * js), VUI.YELLOW); al.position = joy_base.size * ar[1] - Vector2(8, 14) * js; joy_base.add_child(al)
	var ring := Panel.new(); ring.size = Vector2(90, 90) * js; ring.position = joy_base.size / 2 - ring.size / 2; ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rs := StyleBoxFlat.new(); rs.bg_color = Color(0, 0, 0, 0.5); rs.border_color = Color(VUI.ACCENT, 0.5); rs.set_border_width_all(2); rs.set_corner_radius_all(int(45 * js))
	ring.add_theme_stylebox_override("panel", rs); joy_base.add_child(ring)
	joy_knob = Panel.new(); joy_knob.size = Vector2(76, 76) * js; joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kb := StyleBoxFlat.new(); kb.bg_color = Color("#e0283c"); kb.border_color = VUI.YELLOW; kb.set_border_width_all(3); kb.set_corner_radius_all(int(38 * js))
	kb.shadow_color = Color(0, 0, 0, 0.6); kb.shadow_size = 6
	joy_knob.add_theme_stylebox_override("panel", kb); joy_base.add_child(joy_knob); joy_knob.position = joy_base.size / 2 - joy_knob.size / 2
	var shine := Panel.new(); shine.size = Vector2(22, 14) * js; shine.position = Vector2(18, 14) * js; shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ss := StyleBoxFlat.new(); ss.bg_color = Color(1, 1, 1, 0.45); ss.set_corner_radius_all(int(8 * js)); shine.add_theme_stylebox_override("panel", ss); joy_knob.add_child(shine)
	joy_base.modulate.a = 0.35
	joy_base.self_modulate.a = Settings.g("joy_opacity") + 0.3
	# kulatá retro tlačítka – rozložená, ať obrazovka není přeplněná
	var right: bool = Settings.g("left_handed") != 1
	prompt_btn = VUI.button("◉ OPEN", 300, 56, 24); prompt_btn.visible = false
	prompt_btn.anchor_left = 0.5; prompt_btn.anchor_right = 0.5; prompt_btn.anchor_top = 1; prompt_btn.anchor_bottom = 1
	prompt_btn.offset_left = -150; prompt_btn.offset_right = 150; prompt_btn.offset_top = -170; prompt_btn.offset_bottom = -114
	prompt_btn.pressed.connect(_do_interact); root.add_child(prompt_btn)
	fire_btn = _round_btn("⚡ FIRE", 176, VUI.ACCENT); _corner(fire_btn, right, Vector2(-250, -150)); fire_btn.visible = false
	fire_btn.button_down.connect(_fire); root.add_child(fire_btn)
	var jump_btn := _round_btn("▲\nJUMP", 112, VUI.YELLOW); _corner(jump_btn, right, Vector2(-430, -110)); jump_btn.button_down.connect(func(): jump_req = true); root.add_child(jump_btn)
	crouch_btn = _round_btn("CROUCH", 100, VUI.TXT); _corner(crouch_btn, right, Vector2(-180, -250)); crouch_btn.pressed.connect(func(): _set_crouch(not crouch)); root.add_child(crouch_btn)
	flash_btn = _round_btn("☀\nLIGHT", 100, VUI.YELLOW); _corner(flash_btn, right, Vector2(-180, -340)); flash_btn.pressed.connect(_toggle_flash); root.add_child(flash_btn)
	var bar_bg := ColorRect.new(); bar_bg.color = Color(0, 0, 0, 0.5); bar_bg.size = Vector2(170, 8); _corner(bar_bg, right, Vector2(-250, -36)); root.add_child(bar_bg)
	charge_bar = ColorRect.new(); charge_bar.color = VUI.ACCENT; charge_bar.size = Vector2(170, 8); bar_bg.add_child(charge_bar); bar_bg.visible = false
	var pause := _round_btn("II", 66, VUI.TXT); pause.anchor_left = 1; pause.anchor_right = 1; pause.offset_left = -96; pause.offset_right = -30; pause.offset_top = 18; pause.offset_bottom = 84; pause.pressed.connect(func(): _open_pause(false)); root.add_child(pause)
	var inv := _round_btn("▤", 66, VUI.YELLOW); inv.anchor_left = 1; inv.anchor_right = 1; inv.offset_left = -180; inv.offset_right = -114; inv.offset_top = 18; inv.offset_bottom = 84; inv.pressed.connect(func(): _open_pause(true)); root.add_child(inv)
	fade = ColorRect.new(); fade.color = Color(0, 0, 0, 0); fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(fade)
	var vhs := ColorRect.new(); vhs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); vhs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vhs_mat = ShaderMaterial.new(); vhs_mat.shader = preload("res://shaders/vhs.gdshader")
	vhs_mat.set_shader_parameter("strength", [0.0, 0.45, 0.9][Settings.vhs] * 0.7); vhs_mat.set_shader_parameter("glitch", 0.0)
	vhs.material = vhs_mat; root.add_child(vhs)
	for b in [prompt_btn, pause, inv]: b.focus_mode = Control.FOCUS_NONE

## baterka – zapnout / vypnout
func _toggle_flash() -> void:
	flash_on = not flash_on
	flash.visible = flash_on
	flash_btn.text = "☀ LIGHT" if flash_on else "☾ OFF"
	flash_btn.add_theme_color_override("font_color", VUI.YELLOW if flash_on else VUI.DIM)
	Settings.sfx(Settings.SFX_KLIK, -4.0)

## tlačítko ve stejném stylu jako menu a settings (VUI)
func _round_btn(text: String, d: float, col: Color) -> Button:
	var w := d if text.length() <= 3 else maxf(d * 1.25, 130.0)
	var h := d if text.length() <= 3 else d * 0.62
	var b := VUI.button(text.replace("\n", " "), int(w), int(h), int(clampf(d * 0.2, 18, 30)) if text.length() > 3 else 26)
	b.custom_minimum_size = Vector2(w, h); b.size = Vector2(w, h); b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_color_override("font_color", col)
	return b

func _corner(c: Control, right: bool, off: Vector2) -> void:
	var w := maxf(c.size.x, c.custom_minimum_size.x); var h := maxf(c.size.y, c.custom_minimum_size.y)
	c.anchor_top = 1.0; c.anchor_bottom = 1.0
	c.offset_top = off.y; c.offset_bottom = off.y + h
	if right:
		c.anchor_left = 1.0; c.anchor_right = 1.0; c.offset_left = off.x; c.offset_right = off.x + w
	else:
		c.anchor_left = 0.0; c.anchor_right = 0.0; c.offset_left = -off.x - w; c.offset_right = -off.x

func _objective_raw(s: String) -> void:
	obj_label.text = "▸ " + s

func _objective(s: String) -> void:
	obj_label.text = ("▸ " + tr(s)) if s != "" else ""

var _sub_token := 0
func _subtitle(who: String, text: String, dur: float, delay := 0.0) -> void:
	if delay > 0.0: await get_tree().create_timer(delay).timeout
	_sub_token += 1; var tok := _sub_token
	if voices.has(text):
		if not voice_player:
			voice_player = AudioStreamPlayer.new(); voice_player.bus = "Voice"; voice_player.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(voice_player)
		var st: AudioStream = load(V + voices[text] + ".mp3")
		voice_player.stream = st; voice_player.play()
		dur = maxf(dur, st.get_length() + 0.4)
	sub_label.text = (tr(who) + ": " if who != "" else "") + tr(text)
	if Settings.g("subtitles") == 0 and who != "": sub_label.text = ""
	await get_tree().create_timer(dur).timeout
	if tok == _sub_token: sub_label.text = ""

var _last_toast: Label
func _tr_toast(s: String) -> String:
	if s.begins_with("NEW ITEM:  "): return tr("NEW ITEM:  ") + tr(s.trim_prefix("NEW ITEM:  "))
	return tr(s)

func _toast(s: String) -> void:
	if is_instance_valid(_last_toast): _last_toast.queue_free()
	var l := VUI.lab(_tr_toast(s), 30, VUI.ACCENT); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); l.offset_left = -400; l.offset_right = 400; l.offset_top = 120; l.offset_bottom = 170
	l.add_theme_color_override("font_shadow_color", VUI.PURPLE); l.add_theme_constant_override("shadow_offset_x", 3)
	hud.add_child(l); _last_toast = l
	var tw := create_tween(); tw.tween_interval(2.5); tw.tween_property(l, "modulate:a", 0.0, 0.6); tw.tween_callback(l.queue_free)

func _vhs_glitch(a: float) -> void:
	if vhs_mat: vhs_mat.set_shader_parameter("glitch", a)
	Settings.sfx(Settings.SFX_ZAP, -14.0 + a * 6.0)

# ---------------------------------------------------------------- pauza + inventář
func _open_pause(inventory: bool) -> void:
	if pause_layer or not controls_on: return
	get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_layer = CanvasLayer.new(); pause_layer.layer = 12; pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(pause_layer)
	_vhs_glitch(0.5)
	_pause_page(inventory)

func _pause_page(inventory: bool) -> void:
	for c in pause_layer.get_children(): c.queue_free()
	var root := Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); pause_layer.add_child(root)
	var bg := ColorRect.new(); bg.color = Color(0.015, 0.015, 0.03, 0.97); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(bg)
	var col := VBoxContainer.new(); col.position = Vector2(90, 60); col.add_theme_constant_override("separation", 20); col.custom_minimum_size.x = 560; root.add_child(col)
	var tl := VUI.title("INVENTORY" if inventory else "PAUSED", 64); col.add_child(tl)
	col.add_child(VUI.line(560))
	if inventory:
		if inv_items.is_empty():
			col.add_child(VUI.lab("Your pockets are empty.", 26, VUI.DIM))
		var grid := HBoxContainer.new(); grid.add_theme_constant_override("separation", 16); col.add_child(grid)
		var desc := VUI.lab("", 24, VUI.TXT); desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; desc.custom_minimum_size = Vector2(540, 120); desc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; desc.add_theme_font_size_override("font_size", 21); desc.add_theme_constant_override("line_spacing", 6)
		for it in inv_items:
			var slot := VUI.button(it[0], 200, 130, 22); slot.add_theme_color_override("font_color", it[2])
			slot.pressed.connect(func():
				desc.text = it[1]
				if it.size() > 3: _inspect(root, it[3])); grid.add_child(slot)
		if not inv_items.is_empty():
			var si := clampi(inv_sel, 0, inv_items.size() - 1)
			desc.text = inv_items[si][1]
			if inv_items[si].size() > 3: _inspect.call_deferred(root, inv_items[si][3])
		col.add_child(desc)
		var back := VUI.button("< BACK", 300, 58, 26); back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; back.pressed.connect(_close_pause); col.add_child(back)
	else:
		var items := [["RESUME", _close_pause], ["INVENTORY", func(): _pause_page(true)],
			["SETTINGS", _pause_settings], ["QUIT TO MENU", func():
				get_tree().paused = false; get_tree().change_scene_to_file("res://scenes/main_menu.tscn")]]
		for it in items:
			var b := VUI.button(it[0], 400, 62, 30); b.pressed.connect(it[1]); col.add_child(b)
		var o := VUI.lab(tr("OBJECTIVE:  ") + obj_label.text.trim_prefix("▸ "), 22, VUI.YELLOW); col.add_child(o)
	var v := ColorRect.new(); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/vhs.gdshader"); m.set_shader_parameter("strength", [0.0, 0.45, 0.9][Settings.vhs]); v.material = m; root.add_child(v)
	var p := VUI.lab("II PAUSE", 24, VUI.TXT); p.set_anchors_preset(Control.PRESET_TOP_RIGHT); p.position = Vector2(-170, 24); root.add_child(p)

var inv_sel := 0
var doc_node: Node3D
func _pickup_doc(announce: bool) -> void:
	if is_instance_valid(doc_node): doc_node.queue_free()
	_disable_interact("PICK UP")
	inv_items.append(["DOSSIER\nM-79-CAT", "Experimental information poster – Project M-79-CAT \"MEOW\", 1979. Drag to rotate, use + / − to zoom.", Color("#ff6a5a"), "res://assets/ui/docs/meow_dossier.jpg"])
	if announce:
		Settings.sfx(Settings.SFX_KLIK); _toast("NEW ITEM:  DOSSIER M-79-CAT"); _subtitle("", "A research file... about Meow?", 3.0)

## papír (přední strana s plakátem, zadní strana zažloutlá)
func _paper_node(tex_path := "res://assets/ui/docs/meow_dossier.jpg") -> Node3D:
	var n := Node3D.new()
	var tex: Texture2D = load(tex_path)
	var front := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.45, 0.6); front.mesh = q
	var fm := StandardMaterial3D.new(); fm.albedo_texture = tex; fm.roughness = 0.9; front.material_override = fm; n.add_child(front)
	var back := MeshInstance3D.new(); back.mesh = q; back.rotation.y = PI; back.position.z = -0.002
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color("#d8ccb0"); bm.roughness = 1.0; back.material_override = bm; n.add_child(back)
	return n

## prohlížení předmětu v inventáři – otáčení tažením, zoom
var insp_paper: Node3D
var insp_cam: Camera3D
func _inspect(root: Control, tex_path: String) -> void:
	var old := root.get_node_or_null("Inspect")
	if old: old.queue_free()
	var box := Control.new(); box.name = "Inspect"; root.add_child(box)
	box.anchor_left = 1; box.anchor_right = 1; box.offset_left = -560; box.offset_right = -50; box.offset_top = 100; box.offset_bottom = 660
	var fr := Panel.new(); fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); fr.add_theme_stylebox_override("panel", VUI.frame()); fr.mouse_filter = Control.MOUSE_FILTER_IGNORE; box.add_child(fr)
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.offset_left = 8; svc.offset_top = 44; svc.offset_right = -8; svc.offset_bottom = -78; box.add_child(svc)
	var sv := SubViewport.new(); sv.own_world_3d = true; sv.transparent_bg = true; sv.process_mode = Node.PROCESS_MODE_ALWAYS; svc.add_child(sv)
	insp_cam = Camera3D.new(); insp_cam.position = Vector3(0, 0, 0.75); insp_cam.fov = 50; sv.add_child(insp_cam)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-25, 20, 0); l.light_energy = 1.2; sv.add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.5; we.environment = e; sv.add_child(we)
	if tex_path.ends_with(".glb"):
		# 3D model zbraně – vycentrovat a zvětšit
		insp_paper = Node3D.new(); sv.add_child(insp_paper)
		var mdl: Node3D = load(tex_path).instantiate(); insp_paper.add_child(mdl)
		var ab := AABB(); var first := true
		for mi in mdl.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			ab = b if first else ab.merge(b); first = false
		var sc := 0.42 / maxf(ab.get_longest_axis_size(), 0.001)
		mdl.scale = Vector3.ONE * sc; mdl.position = -ab.get_center() * sc
		insp_paper.rotation = Vector3(0.2, -0.9, 0)
		var rim := OmniLight3D.new(); rim.position = Vector3(-0.4, 0.3, -0.4); rim.light_color = VUI.ACCENT; rim.light_energy = 1.5; sv.add_child(rim)
	else:
		insp_paper = _paper_node(tex_path); sv.add_child(insp_paper)
	svc.gui_input.connect(func(ev: InputEvent):
		var rel := Vector2.ZERO
		if ev is InputEventScreenDrag: rel = ev.relative
		elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT): rel = ev.relative
		if rel != Vector2.ZERO:
			insp_paper.rotation.y += rel.x * 0.01; insp_paper.rotation.x = clampf(insp_paper.rotation.x + rel.y * 0.01, -1.3, 1.3)
		if ev is InputEventMouseButton and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_WHEEL_UP: _insp_zoom(-0.08)
			if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: _insp_zoom(0.08))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); box.add_child(row)
	row.anchor_top = 1; row.anchor_bottom = 1; row.offset_top = -72; row.offset_left = 16
	for b in [["+", func(): _insp_zoom(-0.12)], ["−", func(): _insp_zoom(0.12)], ["FLIP", func(): create_tween().tween_property(insp_paper, "rotation:y", insp_paper.rotation.y + PI, 0.5)], ["RESET", func(): insp_paper.rotation = Vector3(0.2, -0.9, 0) if tex_path.ends_with(".glb") else Vector3.ZERO; insp_cam.position.z = 0.75]]:
		var bt := VUI.button(b[0], 110 if b[0].length() > 1 else 64, 52, 24); bt.pressed.connect(b[1]); row.add_child(bt)
	var hint := VUI.lab("◀ DRAG TO ROTATE ▶", 18, VUI.DIM); hint.position = Vector2(16, 12); box.add_child(hint)

func _insp_zoom(d: float) -> void:
	if insp_cam: insp_cam.position.z = clampf(insp_cam.position.z + d, 0.22, 1.3)

func _pause_settings() -> void:
	for c in pause_layer.get_children(): c.queue_free()
	var scr: Control = SettingsScreen.new(); pause_layer.add_child(scr)
	scr.changed.connect(func():
		cam.fov = Settings.g("fov"); vhs_mat.set_shader_parameter("strength", [0.0, 0.45, 0.9][Settings.vhs] * 0.7))
	scr.closed.connect(func(): _pause_page(false))

func _close_pause() -> void:
	if pause_layer: pause_layer.queue_free(); pause_layer = null
	get_tree().paused = false; _vhs_glitch(0.3)

# ---------------------------------------------------------------- test (screenshoty)
func _debug_hooks() -> void:
	var args := OS.get_cmdline_user_args()
	var shot := ""
	for a in args:
		if a.begins_with("--shot="): shot = a.substr(7)
	if shot == "": return
	fade.color.a = 0.0
	if not args.has("--at=intro"): _intro_end()
	for a in args:
		if a.begins_with("--at="):
			match a.substr(5):
				"stage": _place_player(Vector3(0, 0, 54), PI); state = "intro"
				"electro": _place_player(_mpos("Taser_Pickup") + Vector3(0, 0, -1.6), PI); pitch = -0.6
				"peek": _give_electro(true); _place_player(_mpos("Meow_Peek_Behind_Door") + Vector3(0, 0, -8), PI); state = "electro"
				"tape": _play_tape(); await get_tree().create_timer(6.0, true, false, true).timeout
				"vent": _set_crouch(true); _place_player(_mpos("Vent_Crawl_Start") + Vector3(0.6, 0, 0), -PI / 2)
				"boss": _give_electro(false); _place_player(_mpos("BossFight_Trigger") + Vector3(0, 0, 1), PI); state = "vent_done"
				"stun": _give_electro(false); _place_player(_mpos("BossFight_Trigger") + Vector3(0, 0, 1), PI); state = "vent_done"
				"frozen": _give_electro(false); _place_player(_mpos("BossFight_Trigger") + Vector3(0, 0, 1), PI); state = "vent_done"
				"charred": get_tree().create_timer(0.5).timeout.connect(func(): _char_meow(); meow.set_pose("defeated"); meow.target_cam = null); _place_player(Vector3(0, 0, 60), PI)
				"pause": get_tree().create_timer(0.3).timeout.connect(func(): _open_pause(false))
				"doc": _give_electro(false); inv_items.append(["DOSSIER\nM-79-CAT", "Experimental information poster – Project M-79-CAT \"MEOW\", 1979. Drag to rotate, use + / − to zoom.", Color("#ff6a5a"), "res://assets/ui/docs/meow_dossier.jpg"]); get_tree().create_timer(0.3).timeout.connect(func(): _open_pause(true); _inspect(pause_layer.get_child(0), "res://assets/ui/docs/meow_dossier.jpg"); insp_paper.rotation = Vector3(0.25, -0.5, 0))
				"inv": _give_electro(false); get_tree().create_timer(0.3).timeout.connect(func(): _open_pause(true))
				"start": pass
	await get_tree().create_timer(1.2).timeout
	if args.has("--at=stun") or args.has("--at=frozen"):
		meow.global_position = player.global_position + Vector3(0, 0, 4.5); meow.face(player.global_position)
		pitch = -0.05; yaw = PI; await get_tree().physics_frame; await get_tree().physics_frame
		if args.has("--at=frozen"): hits = HITS_TO_WIN - 1
		_fire()
		await get_tree().create_timer(1.0 if args.has("--at=stun") else 1.2).timeout
	elif args.has("--at=boss"):
		await get_tree().create_timer(1.6).timeout
	elif args.has("--at=peek"):
		await get_tree().create_timer(1.0).timeout
	if args.has("--movie"): return
	get_viewport().get_texture().get_image().save_png(shot); get_tree().quit()


## Předkompilace shaderů za černou obrazovkou (proti zasekávání / šedé obrazovce při prvním pohledu)
func _warmup_shaders() -> void:
	var prev := get_viewport().get_camera_3d()
	var wc := Camera3D.new(); wc.far = 600.0; add_child(wc)
	var fx: Array[Node] = []
	for c in [Color(0.4, 0.8, 1), Color(1, 0.5, 0.1)]:   # efektové materiály (jiskry, kouř)
		var q := MeshInstance3D.new(); q.mesh = QuadMesh.new(); var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = c
		m.emission_enabled = true; m.emission = c; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; q.material_override = m
		add_child(q); fx.append(q)
	var dirs := [Vector3(0, 120, 60), Vector3(0, 3, 0), Vector3(-30, 3, 50), Vector3(-16, 3, 84)]
	for i in dirs.size():
		wc.position = dirs[i]; wc.current = true
		if i == 0: wc.look_at(Vector3(0, 0, 60), Vector3.FORWARD)
		for f in fx: f.position = wc.position + -wc.global_transform.basis.z * 3.0
		for k in 4: wc.rotate_y(PI / 2); await get_tree().process_frame
	for f in fx: f.queue_free()
	wc.queue_free()
	if prev: prev.current = true
