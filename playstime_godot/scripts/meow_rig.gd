class_name MeowRig
extends CharacterBody3D
## Meow – porcelánová postava s vlastními (procedurálními) animacemi:
## stand / welcome / walk / peek / stunned / frozen / jumpscare
var model: Node3D
var head: Node3D
var pupils := []
var arms := []      # [pivot, side]
var legs := []      # [pivot, side]
var tail := []
var pose := "stand"
var t := 0.0
var target_cam: Node3D
var lean := 0.0
var body_root: Node3D
var twitch := Vector3.ZERO
var twitch_t := 3.0
var twitch_hold := 0.0

func _init() -> void:
	collision_layer = 4; collision_mask = 1
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.45; cap.height = 2.4
	cs.shape = cap; cs.position.y = 1.2; add_child(cs)
	body_root = Node3D.new(); add_child(body_root)
	model = load("res://assets/characters/Meow-porcelain.glb").instantiate()
	body_root.add_child(model); model.rotation.y = PI    # model kouká na +Z → otočíme dopředu (-Z)
	_rig()

func _collect(prefixes: Array) -> Array:
	var out := []
	for n in model.find_children("*", "MeshInstance3D", true, false):
		for p in prefixes:
			if String(n.name).begins_with(p): out.append(n); break
	return out

func _limb_pivots(prefixes: Array, store: Array, horizontal: bool) -> void:
	var parts := _collect(prefixes)
	for side in [-1.0, 1.0]:
		var mine := []; var inner := INF; var top := -INF; var zc := 0.0
		for p in parts:
			var ab: AABB = p.transform * p.get_aabb(); var cx := ab.get_center().x
			if signf(cx) != side or absf(cx) < 0.02: continue
			mine.append(p); top = maxf(top, ab.end.y); zc = ab.get_center().z
			inner = minf(inner, absf(ab.position.x) if side > 0 else absf(ab.end.x))
		if mine.is_empty(): continue
		var pv := Node3D.new(); model.add_child(pv)
		var first: AABB = mine[0].transform * mine[0].get_aabb()
		pv.position = Vector3(side * inner, first.get_center().y, first.get_center().z) if horizontal else Vector3(side * 0.0 + first.get_center().x, top, zc)
		for p in mine: p.reparent(pv, false); p.position -= pv.position
		store.append([pv, side])

func _rig() -> void:
	_limb_pivots(["shoulder_", "arm_", "hand_", "finger_"], arms, true)
	_limb_pivots(["leg_", "foot_"], legs, false)
	tail = _collect(["tail_"])
	var parts := _collect(["head", "eye_", "ear_", "cheek_", "muzzle", "nose", "mouth"])
	head = Node3D.new(); model.add_child(head)
	for p in parts:
		if String(p.name) == "head":
			var ab: AABB = p.transform * p.get_aabb(); head.position = Vector3(ab.get_center().x, ab.position.y, ab.get_center().z)
	for p in parts: p.reparent(head, false); p.position -= head.position
	pupils = _collect(["eye_L_pupil", "eye_R_pupil"])
	for p in pupils: p.set_meta("base", p.position)

func set_pose(p: String) -> void:
	pose = p

func _physics_process(dt: float) -> void:
	t += dt
	var arm_z := 1.25      # ruce dolů (žádná T-póza)
	var swing := 0.0
	var bob := 0.0
	match pose:
		"walk", "chase":
			var sp := 9.0 if pose == "chase" else 5.5
			swing = sin(t * sp) * (0.55 if pose == "chase" else 0.35)
			bob = absf(sin(t * sp)) * 0.06
			body_root.rotation.x = 0.12 if pose == "chase" else 0.04
		"stunned":
			body_root.rotation = Vector3(sin(t * 47.0) * 0.03, 0, sin(t * 53.0) * 0.04)
		"frozen":
			body_root.rotation = Vector3(0.05, 0, 0.06) + Vector3(sin(t * 61.0), 0, cos(t * 57.0)) * 0.012
		"defeated":
			# zhroucení – předklon, propad
			body_root.rotation = body_root.rotation.lerp(Vector3(0.45, 0.1, 0.12), minf(dt * 0.8, 1.0))
			body_root.position.y = lerpf(body_root.position.y, -0.35, minf(dt * 0.8, 1.0))
			head.rotation = head.rotation.lerp(Vector3(0.7, 0.25, 0.35), minf(dt * 1.0, 1.0))
		"peek":
			body_root.rotation.z = lerpf(body_root.rotation.z, lean, minf(dt * 3.0, 1.0))
		_:
			body_root.rotation = body_root.rotation.lerp(Vector3.ZERO, minf(dt * 4.0, 1.0))
	# dýchání v klidu + občasné creepy cuknutí hlavou
	if pose in ["stand", "welcome", "peek"]:
		model.scale = Vector3(1, 1.0 + sin(t * 1.7) * 0.012, 1)
		twitch_t -= dt
		if twitch_t <= 0.0:
			twitch = Vector3(randf_range(-0.25, 0.25), randf_range(-0.3, 0.3), randf_range(-0.5, 0.5)); twitch_t = randf_range(2.5, 6.0); twitch_hold = 0.35
	twitch_hold -= dt
	if twitch_hold <= 0.0: twitch = twitch.lerp(Vector3.ZERO, minf(dt * 3.0, 1.0))
	if pose != "defeated": body_root.position.y = bob
	for a in arms:
		var pv: Node3D = a[0]; var side: float = a[1]
		var z := -side * arm_z
		var x := swing * side
		if pose == "welcome" and side > 0: z = side * 0.9   # jedna ruka nahoře na přivítání
		if pose in ["chase", "jumpscare"]: z = -side * 0.35; x = -1.2 + swing * 0.3 * side   # ruce natažené po hráči
		if pose == "frozen": z = -side * 0.5; x = -0.9
		if pose == "stunned": z = -side * (0.7 + sin(t * 40.0 + side) * 0.15)
		if pose == "defeated": z = -side * 1.45; x = 0.35
		pv.rotation = pv.rotation.lerp(Vector3(x, 0, z), minf(dt * 8.0, 1.0)) if pose != "frozen" else pv.rotation
	for l in legs:
		var pv2: Node3D = l[0]
		pv2.rotation.x = -swing * l[1] * 0.9 if pose in ["walk", "chase"] else lerpf(pv2.rotation.x, 0.0, minf(dt * 6.0, 1.0))
	for k in tail.size():
		tail[k].rotation.y = sin(t * 2.0 + k) * 0.25
	# hlava a oči sledují hráče
	if target_cam and pose != "frozen":
		var local: Vector3 = model.to_local(target_cam.global_position) - head.position
		var yaw := clampf(atan2(local.x, local.z), -0.9, 0.9)
		var pitch := clampf(-atan2(local.y - 0.3, Vector2(local.x, local.z).length()), -0.4, 0.4)
		var tilt := sin(t * 0.7) * 0.15 if pose == "peek" else 0.0
		if pose == "stunned": yaw += sin(t * 70.0) * 0.08
		head.rotation = head.rotation.lerp(Vector3(pitch, yaw, tilt) + twitch, minf(dt * (25.0 if twitch_hold > 0.0 else 5.0), 1.0))
		for p in pupils:
			var d: Vector3 = (p.get_parent() as Node3D).to_local(target_cam.global_position).normalized()
			p.position = p.get_meta("base") + Vector3(d.x, d.y * 0.6, 0) * 0.035

## natočí Meow čelem k bodu (jen kolem osy Y)
func face(p: Vector3) -> void:
	var d := p - global_position; d.y = 0
	if d.length() > 0.01: rotation.y = atan2(-d.x, -d.z)
