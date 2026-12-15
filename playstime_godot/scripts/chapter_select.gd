extends Node
## Výběr kapitoly – velká tabulka (Play / Continue / Load / Settings) a živá 3D scéna s postavou
var menu: Node   # main_menu
var cam: Camera3D
var ui: Control
var stage: Node3D
var current := 0
var t := 0.0
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
var title_l: Label
var num_l: Label
var desc_l: Label
var btn_row: VBoxContainer
var locked_l: Label
var tabs: Array[Button] = []
var anim := {}
var anim_arms: Array = []
var rng := RandomNumberGenerator.new()

const OFF := Vector3(2000, 0, 0)
const CH := [
	{"title": "THE MEOW", "desc": "2006. Years after the +Plays factory (est. 1979) was shut down, you return to find out what on earth happened here. On the stage of the main hall the beloved mascot Meow is still standing – and its eyes follow every step you take. Find the Electro and bring the power back."},
	{"title": "THE BROKEN TWINY", "desc": "Deeper inside the production wing, next to the old incinerator, waits Twiny – the two-headed toy that was broken apart and put back together wrong. Arm the Flare MK and reach the train before the fire goes out."},
	{"title": "SUBLEVEL HOPSY", "desc": "The train crashed into the sublevels. In the abandoned laboratory, among the glowing capsules, stands Hopsy. Upgrade to the Glare Gun and uncover what +Plays was hiding underground."},
	{"title": "COMING SOON", "desc": "Chapter 4 is not available yet."},
]

func setup(m: Node, c: Camera3D, parent_ui: Control) -> void:
	menu = m; cam = c
	_build_ui(parent_ui)

func is_open() -> bool: return ui.visible

# ---------------- UI ----------------
var col: VBoxContainer
func _build_ui(parent: Control) -> void:
	ui = Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.visible = false
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(ui)
	# tmavý přechod zleva, aby byl text čitelný a postava vpravo vynikla
	var shade := TextureRect.new(); var gt := GradientTexture2D.new(); var gr := Gradient.new()
	gr.set_color(0, Color(0.02, 0.03, 0.05, 0.92)); gr.set_color(1, Color(0, 0, 0, 0)); gr.add_point(0.55, Color(0.02, 0.03, 0.05, 0.75))
	gt.gradient = gr; gt.fill_to = Vector2(1, 0); gt.width = 128; gt.height = 4
	shade.texture = gt; shade.stretch_mode = TextureRect.STRETCH_SCALE; shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.custom_minimum_size.x = 900; shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(shade)
	col = VBoxContainer.new(); col.add_theme_constant_override("separation", 10); col.position = Vector2(80, 28); ui.add_child(col)
	# přepínání kapitol
	var nav := HBoxContainer.new(); nav.add_theme_constant_override("separation", 10); col.add_child(nav)
	var prev := VUI.button("◀", 64, 52, 26); prev.alignment = HORIZONTAL_ALIGNMENT_CENTER
	prev.pressed.connect(func(): Settings.vibrate(); show_chapter((current + 3) % 4)); nav.add_child(prev)
	num_l = VUI.lab("CHAPTER 1", 34, VUI.YELLOW, VUI.bold); num_l.custom_minimum_size.x = 250
	num_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; nav.add_child(num_l)
	var nxt := VUI.button("▶", 64, 52, 26); nxt.alignment = HORIZONTAL_ALIGNMENT_CENTER
	nxt.pressed.connect(func(): Settings.vibrate(); show_chapter((current + 1) % 4)); nav.add_child(nxt)
	title_l = VUI.title("THE MEOW", 76); col.add_child(title_l)
	var ln := VUI.line(640); col.add_child(ln)
	desc_l = VUI.lab("", 21, Color("#d4d4dc"), VUI.bold); desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.custom_minimum_size = Vector2(560, 100); col.add_child(desc_l)
	locked_l = VUI.lab("[ LOCKED ]", 34, Color("#ff6a5a")); locked_l.visible = false; col.add_child(locked_l)
	btn_row = VBoxContainer.new(); btn_row.add_theme_constant_override("separation", 12); col.add_child(btn_row)
	var items := [["CONTINUE", func(): menu.start_chapter(current + 1, "continue")],
		["NEW GAME", func(): menu.start_chapter(current + 1)],
		["LOAD GAME", func(): menu.start_chapter(current + 1, "continue")],
		["SETTINGS", func(): menu.open_settings()],
		["< BACK", func(): close()]]
	for it in items:
		var b := VUI.button(it[0], 380, 58, 28)
		var cb: Callable = it[1]
		b.pressed.connect(func(): Settings.vibrate(); cb.call())
		btn_row.add_child(b)
	tabs.clear()

func open() -> void:
	ui.visible = true
	ui.modulate.a = 0.0
	create_tween().tween_property(ui, "modulate:a", 1.0, 0.35)
	show_chapter(current)

func close() -> void:
	ui.visible = false
	_free_stage()
	menu.chapter_select_closed()

func show_chapter(i: int) -> void:
	current = i
	num_l.text = tr("CHAPTER %d") % (i + 1)
	title_l.text = CH[i].title
	desc_l.text = CH[i].desc
	locked_l.visible = i == 3
	for k in btn_row.get_child_count(): btn_row.get_child(k).visible = i != 3 or k == btn_row.get_child_count() - 1
	menu.vhs_glitch(0.5)
	_free_stage()
	if i < 3: _build_stage(i)
	else:
		cam_pos = OFF + Vector3(0, 2, -6); cam_look = OFF + Vector3(0, 2, 0)

func _free_stage() -> void:
	if stage: stage.queue_free(); stage = null
	anim.clear(); anim_arms.clear()

# ---------------- 3D SCÉNY ----------------
func _light(parent: Node3D, pos: Vector3, col: Color, energy: float, rng_: float) -> OmniLight3D:
	var l := OmniLight3D.new(); l.position = pos; l.light_color = col; l.light_energy = energy; l.omni_range = rng_
	parent.add_child(l); return l

func _spot(parent: Node3D, pos: Vector3, target: Vector3, col: Color, energy: float, angle := 30.0) -> void:
	var s := SpotLight3D.new(); s.light_color = col; s.light_energy = energy; s.spot_angle = angle; s.spot_range = 30
	s.shadow_enabled = Settings.quality >= 1
	parent.add_child(s); s.global_position = pos; s.look_at(target)

func _char(path: String, pos: Vector3) -> Node3D:
	var c: Node3D = load(path).instantiate(); stage.add_child(c)
	c.position = pos; c.rotation.y = PI   # postava se dívá ke kameře
	return c

func _build_stage(i: int) -> void:
	stage = Node3D.new(); stage.position = OFF; menu.add_child(stage)
	match i:
		0:
			var m: Node3D = load("res://assets/models/Chapter1_merged.glb").instantiate(); stage.add_child(m)
			var sp := m.find_child("Meow_Spawn*", true, false) as Node3D
			var meow := _char("res://assets/characters/Meow-porcelain.glb", sp.position if sp else Vector3(0, 0.6, 67))
			_arms_down(meow, ["shoulder_", "arm_", "hand_", "finger_"], 1.25)
			# jedna ruka nahoře – Meow mává na pozdrav
			if anim_arms.size() >= 2: anim_arms[1] = [anim_arms[1][0], -anim_arms[1][1] * 0.75, true]
			_spot(stage, OFF + Vector3(0, 7.5, 61), OFF + Vector3(0, 1.6, 67), Color("#fff2d8"), 18.0, 32)
			_spot(stage, OFF + Vector3(0, 0.4, 63.5), OFF + Vector3(0, 2.5, 67), Color("#ff6a8a"), 6.0, 35)
			_light(stage, Vector3(0, 1.0, 67), Color("#ffb0c0"), 1.5, 5)
			_light(stage, Vector3(0, 3, 60), Color("#ffcf9a"), 2.0, 14)
			_light(stage, Vector3(-4, 4, 64), Color("#ff5050"), 1.2, 10)
			cam_pos = OFF + Vector3(-1.3, 2.3, 61.2); cam_look = OFF + Vector3(1.9, 1.9, 67)
			anim = {"type": "meow", "c": meow,
				"head": _pivot(meow, ["head", "eye_", "ear_", "cheek_", "muzzle", "nose", "mouth"], "head", 0.0),
				"pupils": _collect(meow, ["eye_L_pupil", "eye_R_pupil"])}
		1:
			var m: Node3D = load("res://assets/models/Menu_Ch2_Incinerator.glb").instantiate(); stage.add_child(m)
			var tw := _char("res://assets/characters/Twinny-rubber.glb", Vector3(0, 0, 2.5))
			_arms_down(tw, ["upper_arm", "forearm", "wrist", "hand_"], 1.35)
			var fire := _light(stage, Vector3(0, 1.8, 5.4), Color("#ff7a20"), 7.0, 16)
			_light(stage, Vector3(0, 8, -2), Color("#9fb4ff"), 0.6, 20)
			_spot(stage, OFF + Vector3(0, 8.5, -2), OFF + Vector3(0, 2, 2.5), Color("#c8d4ff"), 4.0, 25)
			cam_pos = OFF + Vector3(-1.6, 2.3, -4.3); cam_look = OFF + Vector3(2.5, 2.1, 2.5)
			anim = {"type": "twiny", "c": tw, "fire": fire,
				"heads": [_pivot(tw, ["head_R"], "head_R", 0.0), _pivot(tw, ["head_L"], "head_L", 0.0)],
				"target": [Vector3.ZERO, Vector3.ZERO], "next": 1.0}
		2:
			var m: Node3D = load("res://assets/models/Menu_Ch3_Lab.glb").instantiate(); stage.add_child(m)
			var hp := _char("res://assets/characters/Hopsy-plushy.glb", Vector3(0, 0, 3))
			_arms_down(hp, ["arm_", "hand_"], 1.2)
			_light(stage, Vector3(0, 6, 0), Color("#eef8ff"), 2.5, 18)
			for x in [-6.5, -3.5, 3.5, 6.5]: _light(stage, Vector3(x, 2, 7), Color("#60ffa0"), 1.5, 6)
			_spot(stage, OFF + Vector3(0, 6.5, -1), OFF + Vector3(0, 1.2, 3), Color("#ffffff"), 8.0, 25)
			cam_pos = OFF + Vector3(-1.0, 1.5, -1.4); cam_look = OFF + Vector3(2.2, 1.35, 3)
			anim = {"type": "hopsy", "c": hp,
				"halo": _collect(hp, ["halo"]), "pupils": _collect(hp, ["eye_L_black", "eye_R_black"]),
				"head": _pivot(hp, ["head", "eye_", "brow_", "nose", "mouth", "long_ear", "halo"], "head", 0.0)}
	for k in anim.get("pupils", []): k.set_meta("base", k.position)
	for k in anim.get("halo", []): k.set_meta("base", k.position)
	cam.global_position = cam_pos

## zruší T-pózu: ruce se otočí v ramenou dolů podél těla
func _arms_down(root: Node3D, prefixes: Array, angle: float) -> void:
	var parts := _collect(root, prefixes)
	for side in [-1.0, 1.0]:
		var mine := []
		var inner := INF
		var top := -INF
		for p in parts:
			var ab: AABB = p.transform * p.get_aabb()
			var cx := ab.get_center().x
			if signf(cx) != side or absf(cx) < 0.05: continue
			mine.append(p)
			inner = minf(inner, absf(ab.position.x) if side > 0 else absf(ab.end.x))
			top = maxf(top, ab.end.y)
		if mine.is_empty(): continue
		var pv := Node3D.new(); root.add_child(pv)
		var first: AABB = mine[0].transform * mine[0].get_aabb()
		pv.position = Vector3(side * inner, first.get_center().y, first.get_center().z)
		for p in mine: p.reparent(pv, false); p.position -= pv.position
		pv.rotation.z = -side * angle
		anim_arms.append([pv, -side * angle])

func _collect(root: Node, prefixes: Array) -> Array:
	var out := []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		for p in prefixes:
			if String(n.name).begins_with(p): out.append(n); break
	return out

## vytvoří kloub (pivot) na spodku hlavy a přesune do něj díly hlavy – pak jde hlava otáčet
func _pivot(root: Node3D, prefixes: Array, main: String, _unused: float) -> Node3D:
	var parts := _collect(root, prefixes)
	var pv := Node3D.new(); root.add_child(pv)
	var ref: MeshInstance3D = null
	for p in parts:
		if String(p.name).begins_with(main): ref = p; break
	if ref == null and parts.size() > 0: ref = parts[0]
	if ref:
		var ab: AABB = ref.global_transform * ref.get_aabb()
		pv.global_position = Vector3(ab.get_center().x, ab.position.y, ab.get_center().z)
	for p in parts: p.reparent(pv, true)
	return pv

func _process(dt: float) -> void:
	if not ui.visible: return
	t += dt
	# pomalé pohupování kamery (aby oči měly co sledovat)
	var sway := Vector3(sin(t * 0.45) * 0.7, sin(t * 0.3) * 0.15, 0)
	cam.global_position = cam.global_position.lerp(cam_pos + sway, minf(dt * 2.0, 1.0))
	cam.look_at(cam_look)
	for a in anim_arms:
		if a.size() > 2: a[0].rotation.z = a[1] + sin(t * 1.1) * 0.03   # ruka zdvižená na přivítání
		else: a[0].rotation.z = a[1] + sin(t * 1.3 + a[1]) * 0.04
	if anim.is_empty(): return
	var c: Node3D = anim.c
	match anim.type:
		"meow":
			_look_at_cam(anim.head, 0.5, 0.25, dt)
			_eyes(c, anim.pupils, 0.035)
		"twiny":
			anim.next -= dt
			if anim.next <= 0.0:
				# trhavé, nepřirozené pohyby hlav
				for k in 2:
					anim.target[k] = Vector3(rng.randf_range(-0.35, 0.5), rng.randf_range(-0.8, 0.8), rng.randf_range(-1.0, 1.0) * (1.4 if rng.randf() < 0.3 else 0.6))
				anim.next = rng.randf_range(0.35, 2.2)
			for k in 2:
				var h: Node3D = anim.heads[k]
				var speed := 18.0 if anim.next > 0.3 else 3.0
				h.rotation = h.rotation.lerp(anim.target[k], minf(dt * speed, 1.0))
				h.rotation.z += sin(t * 37.0 + k) * 0.012   # chvění
			anim.fire.light_energy = 6.0 + sin(t * 11.0) * 1.2 + rng.randf() * 1.8
		"hopsy":
			c.scale = Vector3(1, 1.0 + sin(t * 1.6) * 0.012, 1)
			_look_at_cam(anim.head, 0.35, 0.2, dt)
			_eyes(c, anim.pupils, 0.025)
			for h in anim.halo:
				h.position = h.get_meta("base") + Vector3(0, sin(t * 2.0) * 0.04, 0)

func _look_at_cam(head: Node3D, max_yaw: float, max_pitch: float, dt: float) -> void:
	var par: Node3D = head.get_parent()
	var local: Vector3 = par.to_local(cam.global_position) - head.position
	var yaw := clampf(atan2(local.x, local.z), -max_yaw, max_yaw)
	var pitch := clampf(-atan2(local.y - 0.3, Vector2(local.x, local.z).length()), -max_pitch, max_pitch)
	head.rotation = head.rotation.lerp(Vector3(pitch, yaw, 0), minf(dt * 4.0, 1.0))

func _eyes(c: Node3D, pupils: Array, amount: float) -> void:
	for p in pupils:
		var par: Node3D = p.get_parent()
		var d: Vector3 = par.to_local(cam.global_position).normalized()
		p.position = p.get_meta("base") + Vector3(d.x, d.y * 0.6, 0) * amount
