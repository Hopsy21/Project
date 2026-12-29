extends RefCounted
## Stavebnice detailů paneláku. Každý předmět se poskládá z válců, kvádrů a koulí do JEDNÉ sítě,
## která se sdílí mezi všemi patry a vchody (mnohem méně uzlů a vykreslovacích volání).

var M: Node3D                       # main.gd
var cache := {}                     # název -> ArrayMesh
var cols := {}                      # barva -> materiál
var _st := {}
var _box := BoxMesh.new()
var _cyl := {}
var _ball := SphereMesh.new()

func _init(main: Node3D) -> void:
	M = main
	_ball.radius = 1.0
	_ball.height = 2.0
	_ball.radial_segments = 12
	_ball.rings = 6

# ------------------------------------------------------------ materiály
func c(col: Color, rough := 0.7, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var k := "%s|%s|%s|%s" % [col.to_html(), rough, metal, glow]
	if not cols.has(k):
		var m: StandardMaterial3D = M.mat(col, glow > 0.0)
		m.roughness = rough
		m.metallic = metal
		if glow > 0.0:
			m.emission_energy_multiplier = glow
		if col.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cols[k] = m
	return cols[k]

## texturovaný materiál; size = kolik metrů zabere jedna dlaždice
func tex(file: String, tint: Color, size: float, world := true, rough := 0.85, normal := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://tex/%s.jpg" % file)
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_triplanar_sharpness = 8.0
	m.uv1_scale = Vector3.ONE / size
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if normal:
		m.normal_enabled = true
		m.normal_texture = load("res://tex/%s_n.jpg" % file)
	return m

# ------------------------------------------------------------ skládání sítě
func _add(mesh: Mesh, xf: Transform3D, m: Material) -> void:
	if not _st.has(m):
		_st[m] = SurfaceTool.new()
	_st[m].append_from(mesh, 0, xf)

func box(size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	_add(_box, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos), m)

func _axis(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := (Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK).cross(y).normalized()
	return Basis(x, y, x.cross(y))

func cyl(a: Vector3, b: Vector3, r: float, m: Material, r2 := -1.0, seg := 10) -> void:
	var ratio: float = 1.0 if r2 < 0 else r2 / r
	var k := "%.3f|%d" % [ratio, seg]
	if not _cyl.has(k):
		var cm := CylinderMesh.new()
		cm.bottom_radius = 1.0
		cm.top_radius = ratio
		cm.height = 1.0
		cm.radial_segments = seg
		cm.rings = 0
		_cyl[k] = cm
	_add(_cyl[k], Transform3D(_axis(b - a) * Basis.from_scale(Vector3(r, a.distance_to(b), r)), (a + b) / 2), m)

func ball(p: Vector3, r: float, m: Material, sc := Vector3.ONE) -> void:
	_add(_ball, Transform3D(Basis.from_scale(sc * r), p), m)

## kolečko ventilu / kolo auta; ax = osa
func ring(p: Vector3, ax: Vector3, r: float, t: float, m: Material) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = r - t
	tm.outer_radius = r + t
	tm.rings = 18
	tm.ring_segments = 8
	_add(tm, Transform3D(_axis(ax), p), m)

## potrubí přes body, s koleny
func pipe(pts: Array, r: float, m: Material) -> void:
	for i in pts.size() - 1:
		cyl(pts[i], pts[i + 1], r, m)
	for i in range(1, pts.size() - 1):
		ball(pts[i], r * 1.18, m)

## příruba na trubce
func flange(p: Vector3, ax: Vector3, r: float, m: Material) -> void:
	cyl(p - ax * 0.012, p + ax * 0.012, r, m)

func valve(p: Vector3, up: Vector3, along: Vector3, r: float, wheel: Material, body: Material) -> void:
	ball(p, r * 1.7, body)
	flange(p - along * r * 2.0, along, r * 1.8, body)
	flange(p + along * r * 2.0, along, r * 1.8, body)
	cyl(p, p + up * (r + 0.09), 0.009, body, -1, 8)
	ring(p + up * (r + 0.09), up, 0.05, 0.008, wheel)
	var s := along.normalized() * 0.05
	cyl(p + up * (r + 0.09) - s, p + up * (r + 0.09) + s, 0.005, wheel, -1, 6)
	s = up.cross(s)
	cyl(p + up * (r + 0.09) - s, p + up * (r + 0.09) + s, 0.005, wheel, -1, 6)

## dokončí síť pod názvem
func done(key: String) -> ArrayMesh:
	var am := ArrayMesh.new()
	for m in _st:
		_st[m].commit(am)
		am.surface_set_material(am.get_surface_count() - 1, m)
	_st.clear()
	cache[key] = am
	return am

func put(mesh: Mesh, pos: Vector3, rot_y := 0.0, far := 0.0, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot_y
	if far > 0.0:
		mi.visibility_range_end = far
		M.floor_items.append(mi)
	(parent if parent else M.P).add_child(mi)
	return mi

## pevný předmět: kolizní kvádr + hezká síť (pos = střed)
func solid(mesh: Mesh, size: Vector3, pos: Vector3, burn := false, far := 0.0, rot_y := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation.y = rot_y
	M.P.add_child(b)
	M.shape(b, size, Vector3.ZERO)
	if mesh:
		put(mesh, Vector3.ZERO, 0.0, far, b)
	if burn:
		b.set_meta("burnable", true)
	return b

# ============================================================ SCHODIŠTĚ
func flight(w: float, inner: float, both: bool) -> Mesh:
	var k := "flight%s%s" % [inner, both]
	if cache.has(k):
		return cache[k]
	var H: float = M.H
	var ang := atan2(H, 4.2)
	var nose := c(Color(0.22, 0.2, 0.18), 0.6)
	for i in 15:
		var z := 2.1 - (i + 0.5) * 0.28
		box(Vector3(w, 0.2, 0.28), Vector3(0, i * 0.2 + 0.1, z), M.m_stairs)
		box(Vector3(w + 0.004, 0.035, 0.035), Vector3(0, i * 0.2 + 0.185, z + 0.125), nose)
	# nosná deska pod stupni – schody už nevisí ve vzduchu
	box(Vector3(w - 0.02, 0.2, 5.0), Vector3(0, 1.36, 0.0), M.m_ceil, Vector3(ang, 0, 0))
	for s in ([-1.0, 1.0] if both else [inner]):
		var x: float = s * (w / 2 - 0.03)
		for i in 15:
			var z := 2.1 - (i + 0.5) * 0.28
			cyl(Vector3(x, i * 0.2 + 0.19, z), Vector3(x, i * 0.2 + 1.08, z), 0.014 if i % 7 else 0.022, M.m_rail, -1, 6)
		box(Vector3(0.05, 0.045, 5.0), Vector3(x, 1.4 + 0.2 + 0.88, 0), M.m_hand, Vector3(ang, 0, 0))
		box(Vector3(0.02, 0.03, 4.9), Vector3(x, 1.4 + 0.2 + 0.16, 0), M.m_rail, Vector3(ang, 0, 0))
	return done(k)

## rovné zábradlí délky L podél osy x (střed dole)
func railing(L: float) -> Mesh:
	var k := "rail%.2f" % L
	if cache.has(k):
		return cache[k]
	var n := int(L / 0.12)
	for i in n + 1:
		var x := -L / 2 + 0.015 + i * (L - 0.03) / n
		var post := i % 10 == 0 or i == n
		cyl(Vector3(x, 0.0 if post else 0.1, 0), Vector3(x, 0.97, 0), 0.02 if post else 0.009, M.m_rail, -1, 6)
	box(Vector3(L, 0.03, 0.02), Vector3(0, 0.1, 0), M.m_rail)
	box(Vector3(L + 0.05, 0.045, 0.055), Vector3(0, 0.985, 0), M.m_hand)
	return done(k)

func rail_at(size: Vector3, pos: Vector3) -> void:
	var along_x := size.x > size.z
	solid(null, size, pos)
	put(railing(size.x if along_x else size.z), Vector3(pos.x, pos.y - 0.5, pos.z), 0.0 if along_x else PI / 2, 60)

# ============================================================ CHODBA
func lamp() -> Mesh:
	if not cache.has("lamp"):
		cyl(Vector3(0, 0, 0), Vector3(0, -0.035, 0), 0.10, c(Color(0.2, 0.2, 0.2), 0.4), -1, 16)
		ball(Vector3(0, -0.10, 0), 0.115, c(Color(1, 0.93, 0.78), 0.3, 0.0, 1.6))
		return done("lamp")
	return cache["lamp"]

func radiator(ribs: int) -> Mesh:
	var k := "rad%d" % ribs
	if cache.has(k):
		return cache[k]
	var m := c(Color(0.88, 0.86, 0.78), 0.4)
	var L := ribs * 0.06
	for i in ribs:
		var z := -L / 2 + 0.03 + i * 0.06
		box(Vector3(0.11, 0.5, 0.034), Vector3(0, 0.45, z), m)
		cyl(Vector3(0.0, 0.2, z), Vector3(0.0, 0.7, z), 0.026, m, -1, 8)
	for y in [0.23, 0.67]:
		cyl(Vector3(0, y, -L / 2), Vector3(0, y, L / 2), 0.028, m)
		box(Vector3(0.09, 0.02, 0.02), Vector3(0.09, y - 0.03, -L / 2 + 0.12), M.m_grey)     # konzoly do zdi
		box(Vector3(0.09, 0.02, 0.02), Vector3(0.09, y - 0.03, L / 2 - 0.12), M.m_grey)
	valve(Vector3(0, 0.67, L / 2 + 0.06), Vector3(-1, 0, 0), Vector3(0, 0, 1), 0.014, c(Color(0.1, 0.1, 0.1)), M.m_grey)
	return done(k)

## svislé stoupačky v rohu chodby (odpad, studená, teplá, topení) – podlaha–strop
func risers() -> Mesh:
	if cache.has("risers"):
		return cache["risers"]
	var top := 2.8
	var L := [[0.0, 0.062, c(Color(0.42, 0.40, 0.37), 0.7)], [0.16, 0.024, c(Color(0.45, 0.6, 0.72), 0.5)], [0.25, 0.024, c(Color(0.72, 0.35, 0.28), 0.5)], [0.36, 0.036, m_insul()], [0.47, 0.036, m_insul()]]
	for p in L:
		var x: float = -p[0]
		cyl(Vector3(x, 0, 0), Vector3(x, top, 0), p[1], p[2])
		for y in [0.012, top - 0.012]:
			cyl(Vector3(x, y - 0.012, 0), Vector3(x, y + 0.012, 0), p[1] + 0.025, M.m_grey)     # rozety
		for y in [0.75, 2.05]:
			cyl(Vector3(x, y - 0.015, 0), Vector3(x, y + 0.015, 0), p[1] + 0.006, M.m_grey)     # objímky
			box(Vector3(0.012, 0.012, 0.25), Vector3(x, y, 0.125), M.m_grey)                      # kotvy do zdi
	# hrdla a čisticí kus na odpadu
	for y in [0.35, 1.5]:
		cyl(Vector3(0, y, 0), Vector3(0, y + 0.09, 0), 0.078, L[0][2])
	cyl(Vector3(0, 1.0, 0), Vector3(-0.02, 1.0, -0.09), 0.045, L[0][2])
	valve(Vector3(-0.16, 1.15, 0), Vector3(0, 0, -1), Vector3.UP, 0.024, c(Color(0.1, 0.3, 0.7)), M.m_brass)
	valve(Vector3(-0.25, 1.32, 0), Vector3(0, 0, -1), Vector3.UP, 0.024, c(Color(0.75, 0.1, 0.1)), M.m_brass)
	return done("risers")

func m_insul() -> Material:
	return c(Color(0.80, 0.78, 0.70), 0.95)

## přívod topení od stoupaček k radiátoru při pravé stěně (x=0 je osa trubek, z 3.2 -> 8.6)
func heat_branch() -> Mesh:
	if cache.has("heat"):
		return cache["heat"]
	var m := c(Color(0.85, 0.82, 0.74), 0.5)
	var bz := 8.6
	pipe([Vector3(0, 0.67, 3.70), Vector3(0, 0.67, 3.92), Vector3(0, 0.22, 3.92), Vector3(0, 0.22, bz - 0.12), Vector3(-0.21, 0.22, bz - 0.12), Vector3(-0.21, 0.22, bz)], 0.014, m)
	pipe([Vector3(0, 0.23, 3.60), Vector3(0, 0.23, 3.82), Vector3(0, 0.13, 3.82), Vector3(0, 0.13, bz - 0.2), Vector3(-0.32, 0.13, bz - 0.2), Vector3(-0.32, 0.13, bz)], 0.014, m)
	for z in [4.6, 5.9, 7.2, 8.2]:
		box(Vector3(0.1, 0.15, 0.02), Vector3(0.05, 0.175, z), M.m_grey)
	return done("heat")

func door_frame() -> Mesh:
	if cache.has("frame"):
		return cache["frame"]
	var m := c(Color(0.42, 0.40, 0.36), 0.45)
	for s in [-1, 1]:
		box(Vector3(0.055, 2.12, 0.15), Vector3(s * 0.4775, 1.06, 0), m)
		box(Vector3(0.075, 2.16, 0.012), Vector3(s * 0.50, 1.08, -0.062), m)
		box(Vector3(0.075, 2.16, 0.012), Vector3(s * 0.50, 1.08, 0.062), m)
	box(Vector3(0.9, 0.055, 0.15), Vector3(0, 2.0925, 0), m)
	box(Vector3(1.075, 0.075, 0.012), Vector3(0, 2.12, -0.062), m)
	box(Vector3(1.075, 0.075, 0.012), Vector3(0, 2.12, 0.062), m)
	box(Vector3(0.9, 0.02, 0.13), Vector3(0, 0.01, 0), M.m_hand)                                 # práh
	box(Vector3(0.06, 0.09, 0.02), Vector3(-0.66, 1.35, -0.06), c(Color(0.93, 0.92, 0.86)))      # zvonek
	cyl(Vector3(-0.66, 1.34, -0.07), Vector3(-0.66, 1.34, -0.078), 0.014, c(Color(0.1, 0.1, 0.1)))
	return done("frame")

func flat_door() -> Mesh:   # počátek v pantu, křídlo +x
	if cache.has("fdoor"):
		return cache["fdoor"]
	var w: Material = M.m_door_wood
	var d := c(Color(0.34, 0.2, 0.11), 0.5)
	box(Vector3(0.89, 2.04, 0.04), Vector3(0.45, 1.04, 0), w)
	for s in [-1, 1]:
		for r in [[0.55, 0.75], [1.52, 0.8]]:
			box(Vector3(0.66, r[1], 0.006), Vector3(0.45, r[0], s * 0.021), d)
			box(Vector3(0.62, r[1] - 0.04, 0.008), Vector3(0.45, r[0], s * 0.022), w)
		box(Vector3(0.045, 0.2, 0.008), Vector3(0.82, 1.03, s * 0.024), M.m_steel)
		cyl(Vector3(0.82, 1.06, s * 0.02), Vector3(0.82, 1.06, s * 0.065), 0.009, M.m_steel)
		cyl(Vector3(0.83, 1.06, s * 0.062), Vector3(0.71, 1.06, s * 0.062), 0.009, M.m_steel)
	cyl(Vector3(0.45, 1.47, -0.03), Vector3(0.45, 1.47, 0.03), 0.013, M.m_steel)               # kukátko
	for y in [0.25, 1.8]:
		cyl(Vector3(0.0, y, -0.025), Vector3(0.0, y + 0.1, -0.025), 0.01, M.m_grey)
	return done("fdoor")

func meters() -> Mesh:     # skříň elektroměrů (na stěnu, záda +x)
	if cache.has("meters"):
		return cache["meters"]
	var m := c(Color(0.52, 0.55, 0.52), 0.5, 0.3)
	var dk := c(Color(0.08, 0.08, 0.08))
	box(Vector3(0.14, 1.2, 0.9), Vector3(0, 0, 0), m)
	for s in [-1, 1]:
		box(Vector3(0.012, 1.12, 0.42), Vector3(-0.073, 0, s * 0.215), c(Color(0.58, 0.61, 0.58), 0.45, 0.3))
		cyl(Vector3(-0.075, 0, s * 0.04), Vector3(-0.095, 0, s * 0.04), 0.012, dk)
	for i in 3:
		box(Vector3(0.006, 0.12, 0.26), Vector3(-0.08, 0.34 - i * 0.32, -0.23), c(Color(0.65, 0.72, 0.75), 0.1))
		box(Vector3(0.004, 0.035, 0.12), Vector3(-0.084, 0.34 - i * 0.32, -0.23), dk)
	box(Vector3(0.008, 0.14, 0.14), Vector3(-0.08, 0.3, 0.22), c(Color(0.95, 0.8, 0.1)))
	box(Vector3(0.03, 0.68, 0.04), Vector3(0.05, 0.94, 0.0), c(Color(0.8, 0.79, 0.72)))         # lišta ke stropu
	return done("meters")

func hydrant() -> Mesh:
	if cache.has("hyd"):
		return cache["hyd"]
	var red := c(Color(0.72, 0.06, 0.05), 0.4)
	box(Vector3(0.2, 0.65, 0.65), Vector3.ZERO, red)
	box(Vector3(0.012, 0.59, 0.59), Vector3(-0.103, 0, 0), c(Color(0.8, 0.09, 0.07), 0.35))
	box(Vector3(0.006, 0.2, 0.2), Vector3(-0.112, 0.08, 0), c(Color(0.95, 0.95, 0.95)))
	box(Vector3(0.008, 0.1, 0.03), Vector3(-0.112, 0.08, 0), red)
	cyl(Vector3(-0.105, -0.15, 0.25), Vector3(-0.13, -0.15, 0.25), 0.015, M.m_steel)
	cyl(Vector3(0.05, 0.3, 0.2), Vector3(0.05, 1.6, 0.2), 0.027, red)                              # přívod vody od stropu
	return done("hyd")

func mailboxes() -> Mesh:
	if cache.has("mail"):
		return cache["mail"]
	var a := c(Color(0.33, 0.45, 0.42), 0.45, 0.3)
	var b := c(Color(0.40, 0.53, 0.50), 0.45, 0.3)
	var dk := c(Color(0.05, 0.05, 0.05))
	box(Vector3(0.2, 1.0, 2.1), Vector3.ZERO, a)
	for i in 9:
		for j in 4:
			var p := Vector3(-0.103, 0.36 - j * 0.24, -0.92 + i * 0.23)
			box(Vector3(0.01, 0.22, 0.21), p, b)
			box(Vector3(0.006, 0.02, 0.14), p + Vector3(-0.005, 0.07, 0), dk)
			box(Vector3(0.004, 0.035, 0.1), p + Vector3(-0.006, 0.0, 0), c(Color(0.95, 0.94, 0.88)))
			cyl(p + Vector3(0, -0.06, 0.05), p + Vector3(-0.01, -0.06, 0.05), 0.008, M.m_steel, -1, 8)
	return done("mail")

func board() -> Mesh:    # nástěnka
	if cache.has("board"):
		return cache["board"]
	box(Vector3(0.03, 0.8, 1.2), Vector3.ZERO, M.m_hand)
	box(Vector3(0.006, 0.72, 1.12), Vector3(-0.016, 0, 0), c(Color(0.2, 0.42, 0.28), 0.95))
	var i := 0
	for p in [[0.12, -0.38, 0.3, 0.21, Color(0.97, 0.96, 0.9)], [0.1, -0.08, 0.26, 0.2, Color(0.95, 0.9, 0.6)], [0.16, 0.25, 0.21, 0.3, Color(0.97, 0.96, 0.92)], [-0.2, -0.3, 0.2, 0.28, Color(0.75, 0.86, 0.95)], [-0.19, 0.12, 0.28, 0.2, Color(0.96, 0.95, 0.9)]]:
		box(Vector3(0.003, p[2], p[3]), Vector3(-0.0205, p[0], p[1]), c(p[4]), Vector3(0.05 * (i % 3 - 1), 0, 0))
		for l in 4:
			box(Vector3(0.002, 0.006, p[3] * 0.7), Vector3(-0.022, p[0] + p[2] * 0.3 - l * 0.045, p[1]), c(Color(0.25, 0.25, 0.3)))
		ball(Vector3(-0.024, p[0] + p[2] * 0.42, p[1]), 0.009, c(Color(0.8, 0.1, 0.1)))
		i += 1
	return done("board")

func luxfery() -> Mesh:   # okno z luxfer (pohled z obou stran)
	if cache.has("lux"):
		return cache["lux"]
	var g := c(Color(0.62, 0.74, 0.78), 0.12, 0.0, 0.35)
	box(Vector3(1.32, 1.32, 0.17), Vector3.ZERO, c(Color(0.55, 0.54, 0.5), 0.9))
	for i in 6:
		for j in 6:
			var p := Vector3(-0.525 + i * 0.21, -0.525 + j * 0.21, 0)
			box(Vector3(0.19, 0.19, 0.19), p, g)
			for s in [-1, 1]:
				box(Vector3(0.14, 0.14, 0.006), p + Vector3(0, 0, s * 0.096), c(Color(0.75, 0.86, 0.88), 0.08, 0.0, 0.45))
	return done("lux")

func bench() -> Mesh:
	if cache.has("bench"):
		return cache["bench"]
	for s in [-0.5, 0.5]:
		for z in [-0.17, 0.17]:
			cyl(Vector3(s, -0.22, z), Vector3(s, 0.18, z), 0.018, M.m_rail)
		box(Vector3(0.03, 0.03, 0.36), Vector3(s, 0.18, 0), M.m_rail)
	for i in 4:
		box(Vector3(1.3, 0.03, 0.085), Vector3(0, 0.205, -0.15 + i * 0.1), M.m_hand)
	return done("bench")

func plant(big := 1.0) -> Mesh:
	var k := "plant%s" % big
	if cache.has(k):
		return cache[k]
	cyl(Vector3.ZERO, Vector3(0, 0.26, 0) * big, 0.11 * big, c(Color(0.62, 0.33, 0.2)), 0.15 * big, 14)
	cyl(Vector3(0, 0.255, 0) * big, Vector3(0, 0.265, 0) * big, 0.135 * big, c(Color(0.16, 0.1, 0.06)))
	var g1 := c(Color(0.16, 0.42, 0.16), 0.5)
	var g2 := c(Color(0.25, 0.52, 0.2), 0.5)
	for i in 14:
		var a := i * 2.4
		var h := 0.35 + 0.045 * i
		var tip := Vector3(cos(a) * (0.30 - i * 0.012), h, sin(a) * (0.30 - i * 0.012)) * big
		var root := Vector3(0, 0.26 + i * 0.03, 0) * big
		cyl(root, tip, 0.007 * big, g1, -1, 5)
		_add(_ball, Transform3D(_axis(tip - root) * Basis.from_scale(Vector3(0.05, 0.13, 0.012) * big), tip), g1 if i % 2 else g2)
	return done(k)

func bike() -> Mesh:    # kolo opřené o zeď, podél z
	if cache.has("bike"):
		return cache["bike"]
	var fr := c(Color(0.7, 0.12, 0.1), 0.35, 0.2)
	var dk := c(Color(0.06, 0.06, 0.06))
	for z in [-0.52, 0.52]:
		ring(Vector3(0, 0.33, z), Vector3.RIGHT, 0.31, 0.02, dk)
		cyl(Vector3(-0.03, 0.33, z), Vector3(0.03, 0.33, z), 0.02, M.m_steel)
		for i in 8:
			var a := i * PI / 8
			var v := Vector3(0, cos(a), sin(a)) * 0.3
			cyl(Vector3(0, 0.33, z) - v, Vector3(0, 0.33, z) + v, 0.0025, M.m_steel, -1, 4)
	var bb := Vector3(0, 0.3, -0.05)
	var seat := Vector3(0, 0.78, -0.22)
	var head := Vector3(0, 0.80, 0.36)
	for s in [[bb, seat], [seat, head], [bb, head], [bb, Vector3(0, 0.33, -0.52)], [seat, Vector3(0, 0.33, -0.52)], [head, Vector3(0, 0.33, 0.52)]]:
		cyl(s[0], s[1], 0.015, fr, -1, 8)
	cyl(seat, seat + Vector3(0, 0.1, -0.03), 0.012, M.m_steel)
	ball(seat + Vector3(0, 0.13, -0.03), 0.1, dk, Vector3(0.7, 0.3, 1.3))
	cyl(head, head + Vector3(0, 0.12, -0.03), 0.012, M.m_steel)
	cyl(head + Vector3(-0.24, 0.12, -0.03), head + Vector3(0.24, 0.12, -0.03), 0.012, M.m_steel)
	ring(bb, Vector3.RIGHT, 0.09, 0.006, M.m_steel)
	cyl(bb + Vector3(-0.1, -0.15, 0), bb + Vector3(0.1, 0.15, 0), 0.01, M.m_steel)
	return done("bike")

func column() -> Mesh:
	if cache.has("col"):
		return cache["col"]
	box(Vector3(0.3, 2.8, 0.3), Vector3.ZERO, M.m_wall)
	box(Vector3(0.306, 1.5, 0.306), Vector3(0, -0.65, 0), M.m_wall_low)
	box(Vector3(0.31, 0.025, 0.31), Vector3(0, 0.105, 0), M.m_line)
	return done("col")

## vybavení chodby jednoho patra (staví do M.P)
func hall(f: int, y: float, first: bool, top: bool, cellar: bool) -> void:
	for lx in [-1.8, 3.6]:
		put(lamp(), Vector3(lx, y + 2.8, 3.8), 0, 70)
	put(risers(), Vector3(6.72, y, 8.62), 0, 45)
	if cellar:
		return
	# olejový sokl s linkou na bočních stěnách a kolem dveří bytů
	for s in [-1, 1]:
		var w: float = 6.944
		if s < 0 and first or s > 0 or true:
			M.deco(Vector3(0.012, 1.5, 10.15), Vector3(s * w, y + 0.75, 3.83), M.m_wall_low)
			M.deco(Vector3(0.016, 0.025, 10.15), Vector3(s * w, y + 1.505, 3.83), M.m_line)
	var spans := [[-6.93, -5.21], [-4.13, -0.54], [0.54, 4.13], [5.21, 6.93]] if not top else [[-6.93, 6.93]]
	for sp in spans:
		M.deco(Vector3(sp[1] - sp[0], 1.5, 0.012), Vector3((sp[0] + sp[1]) / 2, y + 0.75, 8.894), M.m_wall_low)
		M.deco(Vector3(sp[1] - sp[0], 0.025, 0.016), Vector3((sp[0] + sp[1]) / 2, y + 1.505, 8.894), M.m_line)
	if top:
		return
	M.deco(Vector3(14, 0.025, 0.012), Vector3(0 if f != M.GROUND else -1.25, y + 1.505, -1.246), M.m_line) if f != M.GROUND else M.deco(Vector3(11.5, 0.025, 0.012), Vector3(-1.25, y + 1.505, -1.246), M.m_line)
	# topení, hydrant, elektroměry
	solid(radiator(20), Vector3(0.14, 0.6, 1.2), Vector3(6.82, y + 0.43, 3.0), false, 45).get_child(1).position.y = -0.43
	put(heat_branch(), Vector3(6.82, y, 0), 0, 45)
	solid(hydrant(), Vector3(0.2, 0.65, 0.65), Vector3(6.85, y + 1.3, 0.9), false, 45)
	sign_x("HYDRANT", Vector3(6.735, y + 1.02, 0.9), 0.0022, Color.WHITE)
	solid(meters(), Vector3(0.14, 1.2, 0.9), Vector3(6.87, y + 1.5, 6.6), false, 45)
	for sx in [2.9, -2.9]:
		solid(column(), Vector3(0.3, 2.8, 0.3), Vector3(sx, y + 1.4, 5.2), false, 70)
	if f > M.GROUND:
		for lx in [3.4, -5.6]:
			put(luxfery(), Vector3(lx, y + 1.55, -1.3), 0, 0)
		match f % 4:
			0: _bench_corner(y)
			1: solid(bike(), Vector3(0.3, 0.9, 1.7), Vector3(-6.72, y + 0.45, 1.2), true, 40).get_child(1).position.y = -0.45
			2: put(plant(1.5), Vector3(6.3, y, -0.75), 0.6, 45)
			3: _bench_corner(y)
	else:
		solid(mailboxes(), Vector3(0.2, 1.0, 2.1), Vector3(6.85, y + 1.45, 3.0), false, 45)
		solid(board(), Vector3(0.03, 0.8, 1.2), Vector3(6.92, y + 1.6, 5.2), true, 45)
		_bench_corner(y)

func _bench_corner(y: float) -> void:
	solid(bench(), Vector3(1.3, 0.44, 0.4), Vector3(1.9, y + 0.22, -0.98), true, 45)
	put(plant(1.0), Vector3(1.05, y, -1.0), 0.3, 45)

func sign_x(t: String, pos: Vector3, px: float, col: Color) -> void:
	var l: Label3D = M.lbl(t, pos, px, col)
	l.rotation.y = -PI / 2
	M.P.add_child(l)

# ============================================================ POTRUBÍ VE SKLEPĚ
## hlavní rozvody pod stropem podél celého vchodu: topení, voda, odpad, elektro
func mains() -> Mesh:
	if cache.has("mains"):
		return cache["mains"]
	var ins := m_insul()
	var band := c(Color(0.35, 0.34, 0.32), 0.5, 0.4)
	var cold := c(Color(0.45, 0.6, 0.72), 0.5)
	var hot := c(Color(0.72, 0.35, 0.28), 0.5)
	var iron := c(Color(0.42, 0.40, 0.37), 0.7)
	var red := c(Color(0.75, 0.1, 0.08), 0.4)
	var blue := c(Color(0.1, 0.3, 0.7), 0.4)
	var X := 6.95
	var runs := [[1.95, 0.075, ins, red], [2.2, 0.075, ins, blue], [2.42, 0.03, cold, blue], [2.55, 0.03, hot, red]]
	var y := 2.5
	for r in runs:
		cyl(Vector3(-X, y, r[0]), Vector3(X, y, r[0]), r[1], r[2], -1, 12)
		for s in [-1, 1]:
			cyl(Vector3(s * X, y, r[0]), Vector3(s * (X - 0.03), y, r[0]), r[1] + 0.035, M.m_grey)     # průchodky ve zdi
		for i in 7:
			var x := -6.0 + i * 2.0
			cyl(Vector3(x - 0.02, y, r[0]), Vector3(x + 0.02, y, r[0]), r[1] + 0.004, band, -1, 12)     # stahovací pásky izolace
		cyl(Vector3(0.6, y, r[0]), Vector3(0.75, y, r[0]), r[1] + 0.003, r[3], -1, 12)                   # barevné značení média
		valve(Vector3(1.6 + r[0] * 0.4, y, r[0]), Vector3.DOWN, Vector3.RIGHT, minf(r[1], 0.045), r[3], M.m_brass)
	# závěsy: nosník pod trubkami na dvou závitových tyčích ze stropu
	for i in 7:
		var x := -5.6 + i * 1.9
		box(Vector3(0.05, 0.03, 0.95), Vector3(x, y - 0.09, 2.25), M.m_grey)
		for z in [1.82, 2.68]:
			cyl(Vector3(x, y - 0.12, z), Vector3(x, 2.8, z), 0.006, M.m_grey, -1, 6)
			box(Vector3(0.07, 0.012, 0.07), Vector3(x, 2.794, z), M.m_grey)
		for r in runs:
			if r[1] < 0.05:
				box(Vector3(0.03, 0.05, 0.03), Vector3(x, y - 0.055, r[0]), M.m_grey)
	# odbočky ke stoupačkám v rohu (x 6.36/6.25 topení, 6.56 studená, 6.47 teplá)
	for b in [[2.42, 6.56, 0.024, cold], [2.55, 6.47, 0.024, hot], [2.2, 6.36, 0.036, ins], [1.95, 6.25, 0.036, ins]]:
		var yb: float = y + 0.13
		pipe([Vector3(b[1], y, b[0]), Vector3(b[1], yb, b[0]), Vector3(b[1], yb, 8.62)], b[2], b[3])
	for z in [3.6, 5.4, 7.4]:
		box(Vector3(0.45, 0.02, 0.03), Vector3(6.4, y + 0.085, z), M.m_grey)
		for x in [6.19, 6.62]:
			cyl(Vector3(x, y + 0.075, z), Vector3(x, 2.8, z), 0.005, M.m_grey, -1, 6)
	# ležatý litinový odpad se spádem podél zadní stěny
	cyl(Vector3(-X, 2.30, 8.74), Vector3(X, 2.42, 8.74), 0.08, iron, -1, 12)
	for i in 6:
		var x := -5.8 + i * 2.35
		var py := 2.36 + x * 0.06 / X
		cyl(Vector3(x - 0.05, py - 0.0004, 8.74), Vector3(x + 0.05, py + 0.0004, 8.74), 0.097, iron, -1, 12)
		box(Vector3(0.03, 0.03, 0.17), Vector3(x + 0.2, py - 0.09, 8.82), M.m_grey)
		cyl(Vector3(x + 0.2, py - 0.09, 8.74), Vector3(x + 0.2, 2.8, 8.74), 0.005, M.m_grey, -1, 6)
	pipe([Vector3(6.72, 2.415, 8.74), Vector3(6.72, 2.415, 8.62)], 0.062, iron)
	# elektrická lišta s krabicemi
	box(Vector3(10.9, 0.03, 0.05), Vector3(1.45, 2.785, 3.1), c(Color(0.75, 0.74, 0.68)))
	for x in [-1.8, 1.5, 4.5]:
		box(Vector3(0.1, 0.05, 0.1), Vector3(x, 2.775, 3.1), c(Color(0.3, 0.3, 0.3)))
	box(Vector3(0.012, 0.025, 0.7), Vector3(-1.8, 2.788, 3.45), c(Color(0.75, 0.74, 0.68)))
	return done("mains")

## hlavní uzávěr vody: z podlahy přes šoupě, filtr a vodoměr na hlavní studenou větev; x=0 osa, zeď je +x
func huv() -> Mesh:
	if cache.has("huv"):
		return cache["huv"]
	var cold := c(Color(0.45, 0.6, 0.72), 0.5)
	var iron := c(Color(0.16, 0.3, 0.5), 0.5, 0.3)
	pipe([Vector3(0, 0, 0), Vector3(0, 2.5, 0), Vector3(0, 2.5, 1.42)], 0.032, cold)
	cyl(Vector3.ZERO, Vector3(0, 0.03, 0), 0.08, M.m_grey)
	for y in [0.75, 1.65]:
		valve(Vector3(0, y, 0), Vector3.LEFT, Vector3.UP, 0.04, c(Color(0.8, 0.08, 0.06), 0.4), iron)
	cyl(Vector3(0, 1.08, 0), Vector3(0, 1.32, 0), 0.055, M.m_brass)                                # vodoměr
	cyl(Vector3(-0.03, 1.2, 0), Vector3(-0.1, 1.2, 0), 0.06, M.m_brass, -1, 16)
	cyl(Vector3(-0.1, 1.2, 0), Vector3(-0.106, 1.2, 0), 0.052, c(Color(0.95, 0.95, 0.95)), -1, 16)
	box(Vector3(0.002, 0.018, 0.06), Vector3(-0.107, 1.21, 0), c(Color(0.05, 0.05, 0.05)))
	cyl(Vector3(0, 2.0, 0), Vector3(-0.06, 2.06, 0), 0.01, M.m_brass)                             # manometr
	cyl(Vector3(-0.06, 2.06, 0), Vector3(-0.08, 2.06, 0), 0.045, c(Color(0.93, 0.93, 0.9)), -1, 16)
	for y in [0.4, 1.45, 2.3]:
		cyl(Vector3(0, y - 0.015, 0), Vector3(0, y + 0.015, 0), 0.04, M.m_grey)
		box(Vector3(0.14, 0.015, 0.015), Vector3(0.07, y, 0), M.m_grey)
	return done("huv")

## hlavní uzávěr plynu: x=0 osa potrubí, zeď je -x (0.1 m)
func hup() -> Mesh:
	if cache.has("hup"):
		return cache["hup"]
	var gas := c(Color(0.95, 0.76, 0.08), 0.45)
	var gr := c(Color(0.62, 0.64, 0.62), 0.5, 0.2)
	var red := c(Color(0.8, 0.08, 0.06), 0.4)
	pipe([Vector3(0, 0, 1.2), Vector3(0, 1.0, 1.2)], 0.035, gas)
	pipe([Vector3(0, 1.62, 1.2), Vector3(0, 2.5, 1.2)], 0.035, gas)
	pipe([Vector3(0, 2.5, -0.9), Vector3(0, 2.5, 8.6), Vector3(0, 2.8, 8.6)], 0.035, gas)
	ball(Vector3(0, 2.5, 1.2), 0.05, gas)
	ball(Vector3(0, 2.5, -0.9), 0.038, gas)
	cyl(Vector3(0, 0, 1.2), Vector3(0, 0.025, 1.2), 0.08, M.m_grey)
	# kulový ventil s pákou
	ball(Vector3(0, 0.62, 1.2), 0.06, M.m_brass)
	cyl(Vector3(0, 0.62, 1.2), Vector3(0.09, 0.62, 1.2), 0.014, M.m_brass)
	box(Vector3(0.012, 0.28, 0.035), Vector3(0.095, 0.74, 1.2), red)
	# regulátor a plynoměr
	cyl(Vector3(-0.01, 0.9, 1.2), Vector3(0.07, 0.9, 1.2), 0.1, gr, 0.07, 18)
	box(Vector3(0.2, 0.36, 0.34), Vector3(0.02, 1.32, 1.2), gr)
	cyl(Vector3(0.0, 1.0, 1.2), Vector3(0, 1.2, 1.2), 0.03, gas)
	cyl(Vector3(0.0, 1.48, 1.2), Vector3(0, 1.64, 1.2), 0.03, gas)
	box(Vector3(0.006, 0.06, 0.2), Vector3(0.122, 1.38, 1.2), c(Color(0.05, 0.05, 0.05)))
	box(Vector3(0.007, 0.035, 0.03), Vector3(0.1225, 1.38, 1.27), red)
	for z in [-0.6, 0.6, 2.2, 3.8, 5.4, 7.0, 8.3]:
		cyl(Vector3(0, 2.5, z - 0.015), Vector3(0, 2.5, z + 0.015), 0.043, M.m_grey)
		box(Vector3(0.1, 0.015, 0.02), Vector3(-0.055, 2.5, z), M.m_grey)
	for y in [0.3, 1.9]:
		cyl(Vector3(0, y - 0.015, 1.2), Vector3(0, y + 0.015, 1.2), 0.043, M.m_grey)
		box(Vector3(0.1, 0.02, 0.015), Vector3(-0.055, y, 1.2), M.m_grey)
	for z in [3.0, 5.0]:
		valve(Vector3(0, 2.5, z), Vector3.DOWN, Vector3.BACK, 0.035, red, M.m_brass)
	return done("hup")

func bulb_cage() -> Mesh:   # sklepní „želva“ na kabelu
	if cache.has("cage"):
		return cache["cage"]
	var dk := c(Color(0.15, 0.15, 0.15))
	cyl(Vector3.ZERO, Vector3(0, -0.02, 0), 0.04, dk)
	cyl(Vector3(0, 0, 0), Vector3(0, -0.2, 0), 0.005, dk, -1, 6)
	cyl(Vector3(0, -0.18, 0), Vector3(0, -0.25, 0), 0.022, dk)
	ball(Vector3(0, -0.29, 0), 0.045, c(Color(1, 0.9, 0.7), 0.3, 0.0, 2.5))
	for i in 4:
		var a := i * PI / 4
		ring(Vector3(0, -0.29, 0), Vector3(cos(a), 0, sin(a)), 0.07, 0.0025, M.m_grey)
	ring(Vector3(0, -0.29, 0), Vector3.UP, 0.07, 0.0025, M.m_grey)
	return done("cage")

## laťková kóje: počátek = levý přední roh, šířka 1.6, hloubka 3 (z +), výška 2.2
func stall() -> Mesh:
	if cache.has("stall"):
		return cache["stall"]
	var w: Material = M.m_wood
	for i in 27:
		box(Vector3(0.018, 2.12, 0.07), Vector3(0, 1.1, 0.06 + i * 0.112), w)
	for y in [0.25, 1.15, 2.05]:
		box(Vector3(0.05, 0.07, 3.0), Vector3(0.03, y, 1.5), w)
	for z in [0.03, 2.97]:
		box(Vector3(0.07, 2.2, 0.07), Vector3(0.0, 1.1, z), w)
	for i in 14:
		var x := 0.06 + i * 0.115
		box(Vector3(0.07, 2.12, 0.018), Vector3(x, 1.1, 0.0), w)
	for y in [0.25, 1.15, 2.05]:
		for r in [[0.0, 0.56], [0.6, 1.07], [1.11, 1.6]]:
			box(Vector3(r[1] - r[0], 0.07, 0.04), Vector3((r[0] + r[1]) / 2, y, 0.025), w)
	for x in [0.57, 1.09]:
		box(Vector3(0.05, 2.2, 0.06), Vector3(x + 0.01, 1.1, 0.03), w)
	box(Vector3(0.12, 0.04, 0.008), Vector3(1.05, 1.0, -0.014), M.m_grey)
	box(Vector3(0.05, 0.055, 0.02), Vector3(1.03, 0.95, -0.02), M.m_brass)
	ring(Vector3(1.03, 0.985, -0.02), Vector3.BACK, 0.018, 0.004, M.m_steel)
	return done("stall")

func washer() -> Mesh:   # pračka, střed
	if cache.has("wash"):
		return cache["wash"]
	var w := c(Color(0.92, 0.92, 0.88), 0.35)
	box(Vector3(0.6, 0.83, 0.58), Vector3(0, -0.01, 0), w)
	box(Vector3(0.6, 0.12, 0.012), Vector3(0, 0.335, -0.295), c(Color(0.25, 0.3, 0.36), 0.4))
	ring(Vector3(0, -0.02, -0.295), Vector3.BACK, 0.17, 0.022, M.m_steel)
	ball(Vector3(0, -0.02, -0.285), 0.155, c(Color(0.12, 0.16, 0.2), 0.08), Vector3(1, 1, 0.25))
	for x in [-0.2, -0.08, 0.2]:
		cyl(Vector3(x, 0.335, -0.3), Vector3(x, 0.335, -0.325), 0.025, w, -1, 14)
	return done("wash")

# ============================================================ BYT
const CAB := [Color(0.88, 0.82, 0.66), Color(0.80, 0.60, 0.38), Color(0.62, 0.76, 0.70), Color(0.92, 0.91, 0.86)]
const SOFA := [Color(0.42, 0.45, 0.30), Color(0.50, 0.28, 0.22), Color(0.28, 0.38, 0.52), Color(0.60, 0.48, 0.28)]

func kitchen(i: int) -> Mesh:   # střed (šířka 1.55, výška 0.9, hloubka 0.6), čelo +z
	var k := "kit%d" % i
	if cache.has(k):
		return cache[k]
	var cab := c(CAB[i], 0.45)
	var gap := c(Color(0.12, 0.1, 0.08))
	var st: Material = M.m_steel
	var bl := c(Color(0.07, 0.07, 0.07), 0.25)
	box(Vector3(1.55, 0.78, 0.55), Vector3(0, 0.02, -0.02), gap)
	box(Vector3(1.5, 0.1, 0.5), Vector3(0, -0.4, -0.03), gap)
	for d in [[-0.56, 0.41], [-0.13, 0.41]]:
		box(Vector3(d[1], 0.56, 0.02), Vector3(d[0], -0.07, 0.265), cab)
		box(Vector3(d[1], 0.17, 0.02), Vector3(d[0], 0.31, 0.265), cab)
		for yy in [0.16, 0.31]:
			cyl(Vector3(d[0] - 0.06, yy, 0.295), Vector3(d[0] + 0.06, yy, 0.295), 0.006, st, -1, 8)
			for s in [-0.05, 0.05]:
				cyl(Vector3(d[0] + s, yy, 0.27), Vector3(d[0] + s, yy, 0.297), 0.005, st, -1, 6)
	# sporák
	var wh := c(Color(0.94, 0.94, 0.91), 0.25)
	box(Vector3(0.6, 0.86, 0.58), Vector3(0.455, 0.02, 0.0), wh)
	box(Vector3(0.5, 0.42, 0.012), Vector3(0.455, -0.06, 0.295), bl)
	box(Vector3(0.36, 0.2, 0.004), Vector3(0.455, -0.03, 0.303), c(Color(0.2, 0.16, 0.12), 0.05))
	cyl(Vector3(0.25, 0.19, 0.325), Vector3(0.66, 0.19, 0.325), 0.009, st)
	for s in [0.27, 0.64]:
		cyl(Vector3(s, 0.19, 0.29), Vector3(s, 0.19, 0.327), 0.007, st, -1, 6)
	for x in 5:
		cyl(Vector3(0.25 + x * 0.1, 0.35, 0.29), Vector3(0.25 + x * 0.1, 0.35, 0.318), 0.021, bl, -1, 12)
	box(Vector3(0.6, 0.012, 0.58), Vector3(0.455, 0.456, 0.0), st)
	for x in [-0.14, 0.14]:
		for z in [-0.13, 0.13]:
			var p := Vector3(0.455 + x, 0.464, z)
			cyl(p, p + Vector3(0, 0.012, 0), 0.045, bl, -1, 14)
			for a in [0.0, PI / 2]:
				box(Vector3(0.21, 0.008, 0.008), p + Vector3(0, 0.022, 0), bl, Vector3(0, a, 0))
				for s in [-0.1, 0.1]:
					var q := p + Vector3(s, 0.008, 0).rotated(Vector3.UP, a)
					box(Vector3(0.008, 0.03, 0.008), q, bl)
	# pracovní deska, dřez, baterie, obklad
	box(Vector3(0.96, 0.035, 0.65), Vector3(-0.33, 0.45, -0.01), c(Color(0.42, 0.36, 0.32), 0.3))
	box(Vector3(0.5, 0.008, 0.42), Vector3(-0.5, 0.470, 0.0), st)
	cyl(Vector3(-0.5, 0.475, 0.0), Vector3(-0.5, 0.477, 0.0), 0.15, c(Color(0.32, 0.33, 0.34), 0.3, 0.6), -1, 20)
	pipe([Vector3(-0.5, 0.46, -0.24), Vector3(-0.5, 0.70, -0.24), Vector3(-0.5, 0.74, -0.19), Vector3(-0.5, 0.74, -0.08), Vector3(-0.5, 0.70, -0.05)], 0.010, st)
	for s in [-0.07, 0.07]:
		ball(Vector3(-0.5 + s, 0.51, -0.24), 0.02, st)
		cyl(Vector3(-0.5 + s, 0.46, -0.24), Vector3(-0.5 + s, 0.51, -0.24), 0.008, st)
	box(Vector3(1.56, 0.62, 0.012), Vector3(0, 0.76, -0.342), M.m_tile)
	# nádobí a jídlo
	var red := c(Color(0.75, 0.12, 0.1), 0.25)
	cyl(Vector3(0.315, 0.49, -0.13), Vector3(0.315, 0.62, -0.13), 0.10, red, -1, 18)                 # hrnec
	cyl(Vector3(0.315, 0.62, -0.13), Vector3(0.315, 0.63, -0.13), 0.104, st, -1, 18)
	ball(Vector3(0.315, 0.645, -0.13), 0.016, bl)
	for s in [-1, 1]:
		box(Vector3(0.04, 0.012, 0.05), Vector3(0.315 + s * 0.115, 0.58, -0.13), bl)
	cyl(Vector3(0.595, 0.49, 0.13), Vector3(0.595, 0.60, 0.13), 0.085, st, 0.055, 16)              # konvice
	ball(Vector3(0.595, 0.61, 0.13), 0.02, bl)
	cyl(Vector3(0.595, 0.53, 0.13), Vector3(0.49, 0.60, 0.13), 0.014, st, 0.008)
	ring(Vector3(0.595, 0.63, 0.13), Vector3.BACK, 0.06, 0.007, bl)
	cyl(Vector3(-0.05, 0.467, 0.08), Vector3(-0.05, 0.53, 0.08), 0.06, c(Color(0.9, 0.86, 0.76), 0.3), 0.12, 18)   # mísa
	for q in [[-0.09, 0.05, Color(0.75, 0.12, 0.08)], [0.0, 0.05, Color(0.9, 0.7, 0.12)], [-0.04, 0.13, Color(0.35, 0.6, 0.15)], [-0.045, 0.075, Color(0.8, 0.2, 0.1)]]:
		ball(Vector3(q[0], 0.545, q[1]), 0.038, c(q[2], 0.35))
	return done(k)

func kitchen_top(i: int) -> Mesh:   # horní skříňky, střed 1.55 × 0.6 × 0.33
	var k := "kitt%d" % i
	if cache.has(k):
		return cache[k]
	var cab := c(CAB[i], 0.45)
	box(Vector3(1.55, 0.6, 0.31), Vector3(0, 0, -0.01), c(CAB[i].darkened(0.25), 0.5))
	for j in 4:
		box(Vector3(0.375, 0.57, 0.018), Vector3(-0.58 + j * 0.387, 0, 0.155), cab)
		cyl(Vector3(-0.58 + j * 0.387 + 0.14 * (1 if j % 2 == 0 else -1), -0.2, 0.18), Vector3(-0.58 + j * 0.387 + 0.14 * (1 if j % 2 == 0 else -1), -0.1, 0.18), 0.006, M.m_steel, -1, 8)
	box(Vector3(0.56, 0.07, 0.42), Vector3(0.455, -0.335, 0.045), M.m_steel)                         # digestoř
	box(Vector3(0.12, 0.02, 0.006), Vector3(0.62, -0.335, 0.258), c(Color(0.05, 0.05, 0.05)))
	return done(k)

func bed() -> Mesh:     # střed postele; 1.4 × 0.4 × 1.95, hlava +z
	if cache.has("bed"):
		return cache["bed"]
	var w: Material = M.m_door_wood
	var sheet := c(Color(0.93, 0.92, 0.88), 0.95)
	var quilt := c(Color(0.62, 0.22, 0.2), 0.95)
	box(Vector3(1.4, 0.22, 1.9), Vector3(0, 0.03, 0), w)
	for x in [-0.64, 0.64]:
		for z in [-0.88, 0.88]:
			box(Vector3(0.07, 0.12, 0.07), Vector3(x, -0.14, z), w)
	box(Vector3(1.4, 0.75, 0.05), Vector3(0, 0.375, 0.94), w)
	box(Vector3(1.4, 0.42, 0.05), Vector3(0, 0.12, -0.96), w)
	box(Vector3(1.32, 0.16, 1.82), Vector3(0, 0.21, 0), sheet)
	box(Vector3(1.38, 0.09, 1.3), Vector3(0, 0.32, -0.25), quilt)
	cyl(Vector3(-0.69, 0.32, 0.40), Vector3(0.69, 0.32, 0.40), 0.055, sheet)
	for i in 5:
		cyl(Vector3(-0.68, 0.345, -0.8 + i * 0.25), Vector3(0.68, 0.345, -0.8 + i * 0.25), 0.028, quilt, -1, 8)
	for x in [-0.33, 0.33]:
		ball(Vector3(x, 0.36, 0.70), 0.3, sheet, Vector3(1, 0.3, 0.62))
	return done("bed")

func wardrobe() -> Mesh:    # 1.2 × 1.9 × 0.55, čelo +z
	if cache.has("ward"):
		return cache["ward"]
	var w: Material = M.m_door_wood
	var d := c(Color(0.2, 0.12, 0.07))
	box(Vector3(1.2, 1.82, 0.53), Vector3(0, 0.04, -0.01), w)
	box(Vector3(1.14, 0.08, 0.48), Vector3(0, -0.91, -0.02), d)
	box(Vector3(1.26, 0.04, 0.58), Vector3(0, 0.95, 0), w)
	for i in 3:
		box(Vector3(0.385, 1.38, 0.016), Vector3(-0.395 + i * 0.395, 0.22, 0.262), w)
		box(Vector3(0.30, 1.28, 0.006), Vector3(-0.395 + i * 0.395, 0.22, 0.272), d)
		box(Vector3(0.28, 1.26, 0.008), Vector3(-0.395 + i * 0.395, 0.22, 0.273), w)
		box(Vector3(0.385, 0.32, 0.016), Vector3(-0.395 + i * 0.395, -0.67, 0.262), w)
		ball(Vector3(-0.395 + i * 0.395 + 0.165, 0.2, 0.285), 0.014, M.m_brass)
		ball(Vector3(-0.395 + i * 0.395, -0.67, 0.28), 0.014, M.m_brass)
	return done("ward")

func table() -> Mesh:       # střed desky 0.9 × 0.6, deska v y=0 (podlaha −0.75)
	if cache.has("table"):
		return cache["table"]
	var w: Material = M.m_door_wood
	box(Vector3(0.9, 0.03, 0.6), Vector3(0, 0.01, 0), w)
	box(Vector3(0.8, 0.07, 0.5), Vector3(0, -0.04, 0), w)
	for x in [-0.39, 0.39]:
		for z in [-0.24, 0.24]:
			cyl(Vector3(x, 0, z), Vector3(x * 1.04, -0.75, z * 1.04), 0.026, w, 0.016)
	bottle(Vector3(-0.33, 0.025, -0.15), c(Color(0.16, 0.07, 0.03, 1), 0.1), c(Color(0.85, 0.75, 0.3)))
	for g in [Vector3(-0.2, 0.025, -0.2), Vector3(-0.22, 0.025, -0.06)]:
		cyl(g, g + Vector3(0, 0.11, 0), 0.026, M.m_clear, 0.032, 14)
		cyl(g + Vector3(0, 0.004, 0), g + Vector3(0, 0.07, 0), 0.023, c(Color(0.2, 0.08, 0.03), 0.1), 0.026, 12)
	return done("table")

func bottle(p: Vector3, m: Material, label: Material) -> void:
	cyl(p, p + Vector3(0, 0.16, 0), 0.035, m, -1, 14)
	cyl(p + Vector3(0, 0.16, 0), p + Vector3(0, 0.215, 0), 0.035, m, 0.013, 14)
	cyl(p + Vector3(0, 0.215, 0), p + Vector3(0, 0.26, 0), 0.013, m)
	cyl(p + Vector3(0, 0.255, 0), p + Vector3(0, 0.27, 0), 0.015, c(Color(0.75, 0.1, 0.08), 0.4))
	cyl(p + Vector3(0, 0.05, 0), p + Vector3(0, 0.12, 0), 0.0358, label, -1, 14)

func drink(i: int) -> Mesh:    # dno v -0.125
	var k := "drink%d" % i
	if cache.has(k):
		return cache[k]
	var cs := [Color(0.16, 0.07, 0.03), Color(0.12, 0.32, 0.10), Color(0.95, 0.95, 0.93), Color(0.95, 0.55, 0.08), Color(0.75, 0.75, 0.3), Color(0.55, 0.78, 0.9)]
	var ls := [Color(0.85, 0.75, 0.3), Color(0.9, 0.9, 0.85), Color(0.2, 0.4, 0.8), Color(0.2, 0.55, 0.15), Color(0.95, 0.95, 0.9), Color(0.1, 0.3, 0.7)]
	bottle(Vector3(0, -0.125, 0), c(cs[i], 0.12), c(ls[i]))
	return done(k)

func chair() -> Mesh:       # sedák v y 0 (podlaha −0.45), opěradlo +z
	if cache.has("chair"):
		return cache["chair"]
	var w: Material = M.m_door_wood
	box(Vector3(0.4, 0.03, 0.4), Vector3(0, -0.015, 0), w)
	box(Vector3(0.36, 0.035, 0.36), Vector3(0, 0.015, 0), c(Color(0.55, 0.2, 0.16), 0.95))
	for x in [-0.17, 0.17]:
		cyl(Vector3(x, 0, -0.17), Vector3(x * 1.05, -0.45, -0.18), 0.018, w, 0.013)
		cyl(Vector3(x, 0.42, 0.21), Vector3(x * 1.05, -0.45, 0.18), 0.018, w, 0.013)
	box(Vector3(0.36, 0.14, 0.018), Vector3(0, 0.33, 0.205), w)
	box(Vector3(0.36, 0.04, 0.018), Vector3(0, 0.15, 0.195), w)
	return done("chair")

func sofa(i: int) -> Mesh:    # střed kvádru 1.6 × 0.75 × 0.8, opěradlo +z
	var k := "sofa%d" % i
	if cache.has(k):
		return cache[k]
	var m := c(SOFA[i], 0.98)
	var d := c(SOFA[i].darkened(0.2), 0.98)
	box(Vector3(1.6, 0.2, 0.76), Vector3(0, -0.18, 0), d)
	for x in [-0.36, 0.36]:
		box(Vector3(0.70, 0.13, 0.62), Vector3(x, -0.02, -0.07), m)
		cyl(Vector3(x - 0.35, -0.02, -0.38), Vector3(x + 0.35, -0.02, -0.38), 0.065, m)
		box(Vector3(0.70, 0.36, 0.14), Vector3(x, 0.19, 0.26), m, Vector3(0.12, 0, 0))
		cyl(Vector3(x - 0.35, 0.36, 0.29), Vector3(x + 0.35, 0.36, 0.29), 0.07, m)
	for s in [-1, 1]:
		box(Vector3(0.12, 0.34, 0.72), Vector3(s * 0.78, 0.0, 0.0), d)
		cyl(Vector3(s * 0.78, 0.17, -0.36), Vector3(s * 0.78, 0.17, 0.36), 0.065, d)
		for z in [-0.3, 0.3]:
			cyl(Vector3(s * 0.7, -0.27, z), Vector3(s * 0.7, -0.375, z), 0.02, M.m_door_wood)
	box(Vector3(0.34, 0.34, 0.1), Vector3(-0.5, 0.17, 0.1), c(Color(0.85, 0.65, 0.25), 0.95), Vector3(0.35, 0.2, 0.3))
	return done(k)

func tv() -> Mesh:      # televize Tesla na skříňce; střed 0.7 × 0.82 × 0.35, obrazovka −z
	if cache.has("tv"):
		return cache["tv"]
	var w: Material = M.m_door_wood
	var bl := c(Color(0.07, 0.07, 0.07), 0.3)
	box(Vector3(0.7, 0.3, 0.33), Vector3(0, -0.21, 0), w)
	for x in [-0.3, 0.3]:
		for z in [-0.12, 0.12]:
			cyl(Vector3(x, -0.35, z), Vector3(x, -0.41, z), 0.018, bl)
	for s in [-0.17, 0.17]:
		box(Vector3(0.32, 0.25, 0.012), Vector3(s, -0.21, -0.17), w)
		ball(Vector3(s * 0.2, -0.21, -0.182), 0.012, M.m_brass)
	box(Vector3(0.56, 0.40, 0.24), Vector3(0, 0.14, 0), w)
	box(Vector3(0.36, 0.26, 0.08), Vector3(0, 0.14, 0.13), bl)
	box(Vector3(0.53, 0.37, 0.012), Vector3(0, 0.14, -0.123), bl)
	ball(Vector3(-0.055, 0.14, -0.115), 0.2, c(Color(0.32, 0.48, 0.55), 0.06, 0.0, 0.9), Vector3(1.0, 0.76, 0.14))
	for y in [0.24, 0.17]:
		cyl(Vector3(0.205, y, -0.125), Vector3(0.205, y, -0.15), 0.024, M.m_steel, -1, 14)
	for i in 5:
		box(Vector3(0.07, 0.006, 0.006), Vector3(0.205, 0.09 - i * 0.02, -0.13), M.m_grey)
	for s in [-1, 1]:
		cyl(Vector3(0, 0.34, 0.03), Vector3(s * 0.22, 0.62, 0.03), 0.003, M.m_steel, -1, 5)
	return done("tv")

func window() -> Mesh:   # okno 1.8 × 1.4 (střed), z=0 osa stěny
	if cache.has("win"):
		return cache["win"]
	var w := c(Color(0.94, 0.93, 0.89), 0.4)
	for x in [-0.87, 0.0, 0.87]:
		box(Vector3(0.07, 1.4, 0.11), Vector3(x, 0, 0), w)
	for y in [-0.67, 0.67]:
		box(Vector3(1.8, 0.07, 0.11), Vector3(0, y, 0), w)
	for s in [-0.435, 0.435]:
		for q in [[Vector3(0.05, 1.27, 0.05), Vector3(-0.375, 0, 0)], [Vector3(0.05, 1.27, 0.05), Vector3(0.375, 0, 0)], [Vector3(0.8, 0.05, 0.05), Vector3(0, 0.61, 0)], [Vector3(0.8, 0.05, 0.05), Vector3(0, -0.61, 0)]]:
			box(q[0], q[1] + Vector3(s, 0, -0.045), w)
	for s in [-0.05, 0.05]:
		box(Vector3(0.018, 0.12, 0.02), Vector3(s, 0, -0.08), M.m_brass)
	box(Vector3(1.95, 0.035, 0.24), Vector3(0, -0.715, -0.15), w)                                   # vnitřní parapet
	box(Vector3(1.9, 0.012, 0.17), Vector3(0, -0.705, 0.11), M.m_grey, Vector3(0.12, 0, 0))    # plech venku
	return done("win")

func curtains() -> Mesh:   # garnýž se závěsy; stěna je +z (0.09), y=0 garnýž
	if cache.has("curt"):
		return cache["curt"]
	var m := c(Color(0.93, 0.88, 0.76), 0.95)
	cyl(Vector3(-1.25, 0, 0), Vector3(1.25, 0, 0), 0.013, M.m_hand)
	for s in [-1, 1]:
		ball(Vector3(s * 1.26, 0, 0), 0.026, M.m_hand)
		box(Vector3(0.02, 0.02, 0.10), Vector3(s * 1.1, 0, 0.05), M.m_brass)
		for i in 8:
			var x: float = s * (0.86 + i * 0.045)
			cyl(Vector3(x, 0.01, 0.012 * (1 if i % 2 else -1)), Vector3(x * 0.985 + s * 0.01, -1.75, 0.016 * (1 if i % 2 else -1)), 0.024, m, 0.031, 8)
	return done("curt")

func lampshade() -> Mesh:
	if cache.has("shade"):
		return cache["shade"]
	cyl(Vector3.ZERO, Vector3(0, -0.02, 0), 0.05, c(Color(0.9, 0.9, 0.86)))
	cyl(Vector3.ZERO, Vector3(0, -0.32, 0), 0.005, c(Color(0.9, 0.9, 0.86)), -1, 6)
	cyl(Vector3(0, -0.46, 0), Vector3(0, -0.28, 0), 0.19, c(Color(1.0, 0.72, 0.36), 0.6, 0.0, 0.7), 0.10, 18)
	return done("shade")

func picture(i: int) -> Mesh:   # záda +z
	var k := "pic%d" % i
	if cache.has(k):
		return cache[k]
	var sky: Color = [Color(0.55, 0.72, 0.85), Color(0.92, 0.7, 0.45), Color(0.6, 0.62, 0.7), Color(0.75, 0.85, 0.8)][i]
	var hill: Color = [Color(0.25, 0.42, 0.22), Color(0.45, 0.25, 0.2), Color(0.3, 0.35, 0.3), Color(0.55, 0.5, 0.25)][i]
	box(Vector3(0.6, 0.45, 0.02), Vector3.ZERO, M.m_brass if i % 2 else M.m_hand)
	box(Vector3(0.52, 0.37, 0.006), Vector3(0, 0, -0.011), c(sky))
	box(Vector3(0.52, 0.13, 0.004), Vector3(0, -0.12, -0.014), c(hill))
	for j in 3:
		ball(Vector3(-0.17 + j * 0.16, -0.055, -0.013), 0.09, c(hill.lightened(0.12 * j)), Vector3(1.0, 0.55 + 0.15 * j, 0.03))
	ball(Vector3(0.15, 0.1, -0.014), 0.03, c(Color(1, 0.95, 0.7)), Vector3(1, 1, 0.1))
	return done(k)

func rug() -> Mesh:
	if cache.has("rug"):
		return cache["rug"]
	var cc := [Color(0.42, 0.1, 0.09), Color(0.78, 0.65, 0.42), Color(0.5, 0.13, 0.11), Color(0.2, 0.22, 0.32), Color(0.6, 0.2, 0.15)]
	for i in 5:
		box(Vector3(1.6 - i * 0.22, 0.004, 1.1 - i * 0.22), Vector3(0, 0.002 + i * 0.0015, 0), c(cc[i], 1.0))
	for s in [-1, 1]:
		for i in 20:
			box(Vector3(0.05, 0.003, 0.012), Vector3(s * 0.82, 0.002, -0.53 + i * 0.056), c(cc[1], 1.0))
	return done("rug")

## zařízení jednoho bytu (c0 = střed bytu v x)
func furnish(c0: float, y: float, v: int) -> void:
	var FAR := 32.0
	solid(kitchen(v % 4), Vector3(1.55, 0.92, 0.6), Vector3(c0 - 1.48, y + 0.45, 9.35), true, FAR)
	solid(kitchen_top(v % 4), Vector3(1.55, 0.6, 0.33), Vector3(c0 - 1.48, y + 1.85, 9.175), true, FAR)
	solid(bed(), Vector3(1.4, 0.4, 1.95), Vector3(c0 - 1.4, y + 0.2, 11.48), true, FAR)
	solid(wardrobe(), Vector3(1.2, 1.9, 0.55), Vector3(c0 + 1.5, y + 0.95, 9.29), true, FAR)
	solid(table(), Vector3(0.9, 0.06, 0.6), Vector3(c0 + 0.6, y + 0.75, 10.05), true, FAR)
	solid(chair(), Vector3(0.4, 0.4, 0.4), Vector3(c0 + 0.25, y + 0.45, 10.62), true, FAR)
	solid(chair(), Vector3(0.4, 0.4, 0.4), Vector3(c0 + 0.98, y + 0.45, 10.6), true, FAR, 0.3)
	solid(sofa(int(v / 4.0) % 4), Vector3(1.6, 0.75, 0.8), Vector3(c0 + 0.32, y + 0.375, 11.48), true, FAR)
	solid(tv(), Vector3(0.7, 0.82, 0.34), Vector3(c0 + 0.3, y + 0.415, 12.24), true, FAR)
	put(plant(1.1), Vector3(c0 + 1.95, y, 12.12), v, FAR)
	put(rug(), Vector3(c0 + 0.7, y + 0.01, 10.65), 0, FAR)
	put(picture(v % 4), Vector3(c0 - 1.6, y + 1.7, 12.465), 0, FAR)
	put(picture((v + 1) % 4), Vector3(c0 + 1.65, y + 1.7, 12.465), 0, FAR)
	put(lampshade(), Vector3(c0, y + 2.8, 10.7), 0, FAR)
	var r := put(radiator(9), Vector3(c0 - 0.42, y, 12.36), -PI / 2, FAR)
	r.name = "topeni"

# ============================================================ VENKU A STŘECHA
func car(col: Color) -> Mesh:   # Škoda: podél z, dole kola na y=0
	var k := "car" + col.to_html()
	if cache.has(k):
		return cache[k]
	var m := c(col, 0.25, 0.2)
	var gl := c(Color(0.14, 0.18, 0.22), 0.08, 0.3)
	var bl := c(Color(0.05, 0.05, 0.05), 0.8)
	box(Vector3(1.6, 0.42, 4.0), Vector3(0, 0.56, 0), m)
	for z in [-2.0, 2.0]:
		cyl(Vector3(-0.8, 0.56, z), Vector3(0.8, 0.56, z), 0.21, m, -1, 12)
	box(Vector3(1.42, 0.42, 1.9), Vector3(0, 0.96, 0.1), gl)
	box(Vector3(1.38, 0.05, 1.5), Vector3(0, 1.20, 0.1), m)
	for s in [-1, 1]:
		for z in [[-0.84, 0.32], [0.1, 0.0], [1.02, -0.30]]:
			box(Vector3(0.05, 0.46, 0.06), Vector3(s * 0.70, 0.98, z[0]), m, Vector3(z[1], 0, 0))
		box(Vector3(0.02, 0.03, 3.9), Vector3(s * 0.805, 0.56, 0), M.m_steel)
		for z in [-1.25, 1.25]:
			cyl(Vector3(s * 0.62, 0.3, z), Vector3(s * 0.81, 0.3, z), 0.3, bl, -1, 18)
			cyl(Vector3(s * 0.80, 0.3, z), Vector3(s * 0.822, 0.3, z), 0.16, M.m_steel, -1, 14)
		cyl(Vector3(s * 0.55, 0.62, -2.2), Vector3(s * 0.55, 0.62, -2.23), 0.09, c(Color(1, 0.97, 0.85), 0.1, 0.0, 0.3), -1, 14)
		box(Vector3(0.28, 0.12, 0.03), Vector3(s * 0.55, 0.64, 2.205), c(Color(0.7, 0.08, 0.05), 0.2))
		box(Vector3(0.12, 0.09, 0.05), Vector3(s * 0.86, 0.86, -0.75), bl)
	for z in [-2.22, 2.22]:
		box(Vector3(1.66, 0.09, 0.08), Vector3(0, 0.40, z), M.m_steel)
		box(Vector3(0.46, 0.1, 0.01), Vector3(0, 0.40, z * 1.02), c(Color(0.95, 0.95, 0.92)))
	return done(k)

func tree(i: int, snow: bool) -> Mesh:
	var k := "tree%d" % i
	if cache.has(k):
		return cache[k]
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + i
	var h := 3.0 + i * 0.9
	var bark := c(Color(0.33, 0.25, 0.18), 1.0)
	var g := [c(Color(0.16, 0.36, 0.13), 1.0), c(Color(0.22, 0.44, 0.16), 1.0), c(Color(0.29, 0.50, 0.20), 1.0)]
	cyl(Vector3(0, -0.1, 0), Vector3(0, h, 0), 0.2, bark, 0.11)
	for j in 11:
		var a := j * 2.4
		var tip := Vector3(cos(a) * rng.randf_range(0.7, 1.5), h + rng.randf_range(0.0, 2.0), sin(a) * rng.randf_range(0.7, 1.5))
		var root := Vector3(0, h * rng.randf_range(0.65, 0.98), 0)
		cyl(root, tip, 0.06, bark, 0.025, 6)
		if snow:      # zimní strom: holé větve se sněhem
			for q in 3:
				var t2 := tip + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.2, 0.9), rng.randf_range(-0.8, 0.8))
				cyl(tip.lerp(root, 0.15 * q), t2, 0.025, bark, 0.008, 5)
			ball(tip, 0.16, c(Color(0.95, 0.96, 1.0), 1.0), Vector3(1.4, 0.45, 1.4))
		else:
			ball(tip, rng.randf_range(0.7, 1.05), g[j % 3], Vector3(1, 0.8, 1))
	return done(k)

func street_lamp() -> Mesh:
	if cache.has("slamp"):
		return cache["slamp"]
	var m := c(Color(0.45, 0.48, 0.46), 0.5, 0.3)
	cyl(Vector3(0, -0.1, 0), Vector3(0, 1.1, 0), 0.09, m)
	cyl(Vector3(0, 1.1, 0), Vector3(0, 6.4, 0), 0.06, m, 0.045)
	pipe([Vector3(0, 6.35, 0), Vector3(0, 6.6, 0.3), Vector3(0, 6.65, 1.1)], 0.035, m)
	box(Vector3(0.24, 0.12, 0.6), Vector3(0, 6.64, 1.3), m)
	box(Vector3(0.2, 0.03, 0.5), Vector3(0, 6.57, 1.3), c(Color(1, 0.85, 0.55), 0.3, 0.0, 1.5))
	return done("slamp")

func bins() -> Mesh:      # popelnice
	if cache.has("bins"):
		return cache["bins"]
	var m := c(Color(0.48, 0.5, 0.5), 0.45, 0.6)
	for i in 4:
		var x := -0.9 + i * 0.6
		cyl(Vector3(x, 0, 0), Vector3(x, 0.8, 0), 0.21, m, 0.24, 16)
		cyl(Vector3(x, 0.8, 0), Vector3(x, 0.86, 0), 0.255, m, 0.2, 16)
		ring(Vector3(x, 0.45, 0), Vector3.UP, 0.23, 0.008, m)
		cyl(Vector3(x - 0.05, 0.89, 0), Vector3(x + 0.05, 0.89, 0), 0.01, m)
		for s in [-0.05, 0.05]:
			cyl(Vector3(x + s, 0.85, 0), Vector3(x + s, 0.89, 0), 0.008, m)
	return done("bins")

func klepadlo() -> Mesh:
	if cache.has("klep"):
		return cache["klep"]
	var m := c(Color(0.3, 0.45, 0.35), 0.5, 0.3)
	for s in [-1.1, 1.1]:
		cyl(Vector3(s, -0.1, 0), Vector3(s, 2.0, 0), 0.035, m)
	for y in [1.2, 1.97]:
		cyl(Vector3(-1.13, y, 0), Vector3(1.13, y, 0), 0.03, m)
	return done("klep")

func antenna() -> Mesh:
	if cache.has("ant"):
		return cache["ant"]
	var m: Material = M.m_steel
	box(Vector3(0.4, 0.12, 0.4), Vector3(0, 0.06, 0), M.m_conc)
	cyl(Vector3(0, 0.1, 0), Vector3(0, 2.6, 0), 0.022, m)
	for a in 3:
		cyl(Vector3(0, 1.3, 0), Vector3(cos(a * TAU / 3) * 0.8, 0, sin(a * TAU / 3) * 0.8), 0.003, m, -1, 5)
	for q in [[2.5, 0.9, 9], [2.05, 0.6, 6]]:
		cyl(Vector3(0, q[0], -0.6), Vector3(0, q[0], 0.6), 0.010, m, -1, 6)
		for i in q[2]:
			var w: float = q[1] * (1.0 - i * 0.05) / 2
			var z: float = -0.58 + i * 1.16 / (q[2] - 1)
			cyl(Vector3(-w, q[0], z), Vector3(w, q[0], z), 0.005, m, -1, 5)
	return done("ant")

func vent() -> Mesh:     # větrací komínek s hlavicí; střed kvádru 0.6 × 0.9 × 0.6
	if cache.has("vent"):
		return cache["vent"]
	box(Vector3(0.6, 0.7, 0.6), Vector3(0, -0.1, 0), M.m_conc)
	box(Vector3(0.68, 0.05, 0.68), Vector3(0, 0.27, 0), M.m_conc)
	cyl(Vector3(0, 0.28, 0), Vector3(0, 0.45, 0), 0.13, M.m_steel, -1, 14)
	for i in 10:
		var a := i * TAU / 10
		box(Vector3(0.03, 0.18, 0.09), Vector3(cos(a) * 0.17, 0.53, sin(a) * 0.17), M.m_steel, Vector3(0, -a + 0.6, 0))
	cyl(Vector3(0, 0.62, 0), Vector3(0, 0.72, 0), 0.21, M.m_steel, 0.03, 14)
	cyl(Vector3(0, 0.44, 0), Vector3(0, 0.62, 0), 0.03, M.m_steel)
	return done("vent")

func downspout(h: float) -> Mesh:
	if cache.has("spout"):
		return cache["spout"]
	cyl(Vector3.ZERO, Vector3(0, h, 0), 0.05, M.m_grey)
	for i in int(h / 3.0):
		cyl(Vector3(0, 1.5 + i * 3.0, 0), Vector3(0, 1.54 + i * 3.0, 0), 0.06, M.m_steel)
		box(Vector3(0.02, 0.02, 0.1), Vector3(0, 1.52 + i * 3.0, -0.06), M.m_steel)
	return done("spout")

# ============================================================ STROJOVNA
func motor_frame() -> Mesh:    # střed 1.8 × 0.35 × 0.7
	if cache.has("mframe"):
		return cache["mframe"]
	var m := c(Color(0.42, 0.47, 0.46), 0.5, 0.3)
	for z in [-0.28, 0.28]:
		for y in [-0.05, 0.155]:
			box(Vector3(1.8, 0.03, 0.12), Vector3(0, y, z), m)
		box(Vector3(1.8, 0.2, 0.02), Vector3(0, 0.05, z), m)
	for x in [-0.75, 0.0, 0.75]:
		box(Vector3(0.06, 0.2, 0.5), Vector3(x, 0.05, 0), m)
	for x in [-0.7, 0.7]:
		box(Vector3(0.3, 0.115, 0.7), Vector3(x, -0.1175, 0), M.m_conc)
	return done("mframe")

func motor_el() -> Mesh:      # elektromotor: střed 0.6 × 0.55 × 0.55, hřídel +x
	if cache.has("mel"):
		return cache["mel"]
	var m := c(Color(0.45, 0.47, 0.45), 0.45, 0.3)
	cyl(Vector3(-0.24, 0, 0), Vector3(0.22, 0, 0), 0.2, m, -1, 20)
	for i in 20:
		var a := i * TAU / 20
		box(Vector3(0.42, 0.045, 0.01), Vector3(-0.01, cos(a) * 0.215, sin(a) * 0.215), m, Vector3(a, 0, 0))
	cyl(Vector3(-0.32, 0, 0), Vector3(-0.24, 0, 0), 0.19, m, 0.225, 20)
	cyl(Vector3(0.22, 0, 0), Vector3(0.28, 0, 0), 0.215, m, 0.12, 20)
	cyl(Vector3(0.28, 0, 0), Vector3(0.36, 0, 0), 0.04, M.m_steel)
	box(Vector3(0.2, 0.12, 0.16), Vector3(-0.02, 0.27, 0), m)
	box(Vector3(0.4, 0.09, 0.36), Vector3(0, -0.23, 0), m)
	return done("mel")

func gearbox() -> Mesh:       # střed 0.45 × 0.55 × 0.5
	if cache.has("gear"):
		return cache["gear"]
	var m := c(Color(0.30, 0.33, 0.32), 0.45, 0.3)
	box(Vector3(0.42, 0.24, 0.46), Vector3(0, -0.155, 0), m)
	cyl(Vector3(-0.14, 0.08, 0), Vector3(0.14, 0.08, 0), 0.23, m, -1, 22)
	cyl(Vector3(0.14, 0.08, 0), Vector3(0.36, 0.18, 0), 0.06, M.m_steel)
	for i in 8:
		var a := i * TAU / 8
		cyl(Vector3(-0.155, 0.08 + cos(a) * 0.2, sin(a) * 0.2), Vector3(0.155, 0.08 + cos(a) * 0.2, sin(a) * 0.2), 0.013, M.m_steel, -1, 6)
	cyl(Vector3(0, 0.29, 0), Vector3(0, 0.36, 0), 0.03, M.m_brass)
	return done("gear")

func sheave() -> Mesh:      # žluté kladkové kolo r 0.47, osa x
	if cache.has("sheave"):
		return cache["sheave"]
	var y := c(Color(0.92, 0.72, 0.08), 0.4)
	for x in [-0.05, 0.0, 0.05]:
		ring(Vector3(x, 0, 0), Vector3.RIGHT, 0.43, 0.034, y)
	for x in [-0.025, 0.025]:
		ring(Vector3(x, 0, 0), Vector3.RIGHT, 0.462, 0.008, c(Color(0.12, 0.12, 0.12)))
	for i in 6:
		var a := i * TAU / 6
		var v := Vector3(0, cos(a), sin(a))
		cyl(v * 0.06, v * 0.41, 0.045, y, 0.032, 8)
	cyl(Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0), 0.085, y, -1, 16)
	cyl(Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0), 0.035, M.m_steel, -1, 12)
	return done("sheave")

func bearing() -> Mesh:     # ložiskový stojan kola: y=0 podlaha, osa v 0.8
	if cache.has("bear"):
		return cache["bear"]
	var m := c(Color(0.42, 0.47, 0.46), 0.5, 0.3)
	for s in [-1, 1]:
		cyl(Vector3(0, 0, s * 0.2), Vector3(0, 0.78, 0), 0.035, m)
	box(Vector3(0.12, 0.04, 0.6), Vector3(0, 0.02, 0), m)
	cyl(Vector3(-0.05, 0.8, 0), Vector3(0.05, 0.8, 0), 0.075, m, -1, 14)
	return done("bear")

# ============================================================ VÝTAHY
## zakulacené tlačítko (osa +z), jednobarevné – barvu řídí material_override
func round_button(r: float) -> Mesh:
	var k := "rb%.3f" % r
	if cache.has(k):
		return cache[k]
	cyl(Vector3(0, 0, -0.016), Vector3(0, 0, 0.004), r, M.m_btn_black, r * 0.94, 18)
	cyl(Vector3(0, 0, 0.0), Vector3(0, 0, 0.014), r * 0.72, M.m_btn_black, r * 0.62, 18)
	return done(k)

func _leaf_frame(m: Material, w: float, h: float) -> void:
	for x in [0.04, w - 0.04]:
		box(Vector3(0.08, h, 0.05), Vector3(x, h / 2, 0), m)
	for q in [[0.13, 0.26], [1.0, 0.09], [h - 0.045, 0.09]]:
		box(Vector3(w - 0.16, q[1], 0.046), Vector3(w / 2, q[0], 0), m)

## šachetní dveře Transporta (pant x=0): rám, lišty, panty, koule, zavírač; sklo zvlášť
func door_old(with_glass: bool) -> Mesh:
	var k := "dold%s" % with_glass
	if cache.has(k):
		return cache[k]
	var m: Material = M.m_frame
	_leaf_frame(m, 0.82, 2.08)
	for s in [-1, 1]:
		box(Vector3(0.58, 0.17, 0.006), Vector3(0.41, 0.13, s * 0.025), m)
		for q in [[0.265, 0.95], [1.05, 1.985]]:      # zasklívací lišty
			for x in [0.088, 0.732]:
				box(Vector3(0.016, q[1] - q[0], 0.012), Vector3(x, (q[0] + q[1]) / 2, s * 0.014), m)
			for y in [q[0] + 0.008, q[1] - 0.008]:
				box(Vector3(0.65, 0.016, 0.012), Vector3(0.41, y, s * 0.014), m)
		box(Vector3(0.04, 0.14, 0.004), Vector3(0.775, 1.0, s * 0.027), M.m_btn)
		cyl(Vector3(0.775, 1.0, s * 0.025), Vector3(0.775, 1.0, s * 0.055), 0.009, M.m_btn)
		ball(Vector3(0.775, 1.0, s * 0.068), 0.024, M.m_btn_black)
	if with_glass:
		box(Vector3(0.66, 0.7, 0.008), Vector3(0.41, 0.607, 0), M.m_glass)
		box(Vector3(0.66, 0.95, 0.008), Vector3(0.41, 1.517, 0), M.m_glass)
	for y in [0.25, 1.1, 1.85]:
		cyl(Vector3(0, y - 0.05, 0.032), Vector3(0, y + 0.05, 0.032), 0.01, m)
	# zavírač
	var al := c(Color(0.7, 0.7, 0.68), 0.35, 0.5)
	box(Vector3(0.14, 0.05, 0.012), Vector3(0.22, 2.03, 0.03), al)
	cyl(Vector3(0.22, 1.94, 0.075), Vector3(0.22, 2.06, 0.075), 0.038, al, -1, 18)
	cyl(Vector3(0.14, 1.975, 0.075), Vector3(0.30, 1.975, 0.075), 0.025, al, -1, 14)
	box(Vector3(0.30, 0.008, 0.02), Vector3(0.36, 2.07, 0.075), al)
	return done(k)

## Helgos – plné lakované dveře s úzkým průhledem a nerezovým madlem
func door_helgos() -> Mesh:
	if cache.has("dhel"):
		return cache["dhel"]
	var g := c(Color(0.80, 0.82, 0.82), 0.35, 0.1)
	var an := c(Color(0.20, 0.22, 0.25), 0.4, 0.2)
	var st: Material = M.m_brush
	for q in [[0.13, 0.26, 2.08, 0.0], [0.62, 0.40, 2.08, 0.0]]:
		box(Vector3(q[1], 2.08, 0.05), Vector3(q[0] if q[0] < 0.2 else 0.62, 1.04, 0), g)
	box(Vector3(0.16, 0.45, 0.05), Vector3(0.34, 0.225, 0), g)
	box(Vector3(0.16, 0.22, 0.05), Vector3(0.34, 1.97, 0), g)
	box(Vector3(0.16, 1.41, 0.012), Vector3(0.34, 1.155, 0), c(Color(0.55, 0.70, 0.75, 0.35), 0.05))
	for s in [-1, 1]:
		for x in [0.26, 0.42]:
			box(Vector3(0.018, 1.45, 0.008), Vector3(x, 1.155, s * 0.027), an)
		for y in [0.44, 1.87]:
			box(Vector3(0.178, 0.018, 0.008), Vector3(0.34, y, s * 0.027), an)
		box(Vector3(0.82, 0.16, 0.004), Vector3(0.41, 0.09, s * 0.027), st)                        # okopový plech
		cyl(Vector3(0.72, 0.75, s * 0.075), Vector3(0.72, 1.45, s * 0.075), 0.014, st, -1, 14)
		for y in [0.82, 1.38]:
			cyl(Vector3(0.72, y, s * 0.02), Vector3(0.72, y, s * 0.075), 0.009, st)
	box(Vector3(0.2, 0.045, 0.003), Vector3(0.57, 1.75, 0.0265), c(Color(0.12, 0.42, 0.26), 0.4))
	box(Vector3(0.34, 0.06, 0.05), Vector3(0.2, 2.03, 0.05), an)                                       # skrytý zavírač
	return done("dhel")

## křídlo dveří KONE (střed dole), s = -1 levé / 1 pravé
func door_kone(s: int, w := 0.41, h := 2.1) -> Mesh:
	var k := "dkone%d%.2f" % [s, w]
	if cache.has(k):
		return cache[k]
	box(Vector3(w - 0.004, h, 0.034), Vector3(0, h / 2, 0), M.m_brush)
	box(Vector3(0.008, h, 0.038), Vector3(-s * (w / 2 - 0.004), h / 2, 0), c(Color(0.06, 0.06, 0.07), 0.8))   # gumové těsnění
	for x in [-w / 6, w / 6]:
		box(Vector3(0.004, h - 0.02, 0.0355), Vector3(x, h / 2, 0), c(Color(0.45, 0.47, 0.5), 0.4, 0.4))
	return done(k)

## nástupiště KONE: nerezový portál, displej, práh, přivolávač (z=0 je líc portálu)
func kone_portal(upper: bool) -> Mesh:
	var k := "kport%s" % upper
	if cache.has(k):
		return cache[k]
	var st: Material = M.m_brush
	var bl := c(Color(0.03, 0.035, 0.045), 0.06, 0.2)
	for s in [-1, 1]:
		box(Vector3(0.43, 2.1, 0.012), Vector3(s * 0.635, 1.05, -0.006), st)
		box(Vector3(0.02, 2.1, 0.06), Vector3(s * 0.425, 1.05, -0.02), st)
		box(Vector3(0.012, 2.1, 0.05), Vector3(s * 0.856, 1.05, -0.03), st)
	box(Vector3(1.72, 0.36, 0.012), Vector3(0, 2.28, -0.006), st)
	box(Vector3(0.84, 0.02, 0.06), Vector3(0, 2.11, -0.02), st)
	box(Vector3(0.46, 0.17, 0.008), Vector3(0, 2.29, 0.003), bl)                                        # displej
	box(Vector3(0.84, 0.012, 0.1), Vector3(0, 0.006, -0.03), c(Color(0.62, 0.63, 0.64), 0.4, 0.4))    # práh
	for i in 3:
		box(Vector3(0.84, 0.004, 0.006), Vector3(0, 0.013, -0.055 + i * 0.022), c(Color(0.12, 0.12, 0.12)))
	if upper:
		box(Vector3(1.72, 0.36, 0.012), Vector3(0, 2.63, -0.008), M.m_ceil)
	# přivolávač: černé sklo se svítícím kroužkem
	box(Vector3(0.085, 0.36, 0.010), Vector3(0.62, 1.2, 0.005), bl)
	ring(Vector3(0.62, 1.16, 0.012), Vector3.BACK, 0.029, 0.003, c(Color(0.5, 0.8, 1.0), 0.3, 0.0, 2.0))
	box(Vector3(0.10, 0.035, 0.003), Vector3(-0.72, 2.40, 0.002), c(Color(0.0, 0.30, 0.68), 0.4))      # logo
	return done(k)

func helgos_station() -> Mesh:    # přivolávač Helgos: z=0 líc plechu
	if cache.has("hstat"):
		return cache["hstat"]
	box(Vector3(0.12, 0.42, 0.012), Vector3(0, 0, 0.006), M.m_brush)
	box(Vector3(0.09, 0.09, 0.003), Vector3(0, 0.13, 0.013), c(Color(0.02, 0.03, 0.05), 0.08))
	box(Vector3(0.12, 0.012, 0.003), Vector3(0, -0.18, 0.013), c(Color(0.12, 0.42, 0.26), 0.4))
	ring(Vector3(0, -0.03, 0.013), Vector3.BACK, 0.031, 0.004, c(Color(0.25, 0.6, 1.0), 0.3, 0.0, 2.0))
	return done("hstat")

## obložení a detaily kabiny; st 0 Transporta, 2 Helgos, 3 KONE. Vnitřek ±0.68, výška 0–2.395
func cab_trim(st: int, torn := false) -> Mesh:
	var k := "trim%d%s" % [st, torn]
	if cache.has(k):
		return cache[k]
	var al := c(Color(0.70, 0.71, 0.70), 0.35, 0.5)
	var I := 0.68
	if st == 0:
		box(Vector3(1.36, 0.006, 1.30), Vector3(0, 0.003, -0.03), c(Color(0.17, 0.14, 0.12), 0.7))      # linoleum
		for i in 4:
			box(Vector3(1.36, 0.006, 0.012), Vector3(0, 0.005, 0.635 + i * 0.022), al)
		for s in [-1, 1]:
			box(Vector3(0.006, 0.10, 1.38), Vector3(s * (I - 0.003), 0.055, 0), al)
			box(Vector3(0.02, 2.36, 0.02), Vector3(s * (I - 0.01), 1.2, -I + 0.01), al)
			if s < 0 or not torn:
				for z in ([-0.38, 0.42] if s < 0 else [-0.2]):
					box(Vector3(0.004, 2.28, 0.024), Vector3(s * (I - 0.002), 1.24, z), al)
			box(Vector3(0.03, 2.38, 0.045), Vector3(s * (I + 0.005), 1.2, 0.70), M.m_frame)
		box(Vector3(1.36, 0.10, 0.006), Vector3(0, 0.055, -I + 0.003), al)
		for x in [-0.23, 0.23]:
			box(Vector3(0.024, 2.28, 0.004), Vector3(x, 1.24, -I + 0.002), al)
		cyl(Vector3(-0.5, 0.92, -I + 0.055), Vector3(0.5, 0.92, -I + 0.055), 0.015, M.m_hand)          # madlo
		for x in [-0.42, 0.42]:
			cyl(Vector3(x, 0.92, -I), Vector3(x, 0.92, -I + 0.055), 0.008, al)
		box(Vector3(1.36, 0.01, 1.38), Vector3(0, 2.388, 0), c(Color(0.90, 0.87, 0.76), 0.6))              # strop
		cyl(Vector3(0, 2.385, 0), Vector3(0, 2.355, 0), 0.15, al, -1, 24)
		if torn:      # rozebraná stěna: rošt, izolace a visící dráty
			box(Vector3(0.006, 1.5, 0.75), Vector3(I - 0.003, 1.35, -0.28), c(Color(0.80, 0.70, 0.35), 1.0))
			for z in [-0.6, -0.28, 0.04]:
				box(Vector3(0.02, 1.55, 0.04), Vector3(I - 0.01, 1.35, z), M.m_grey)
			for i in 6:
				var col: Color = [Color(0.8, 0.1, 0.1), Color(0.1, 0.3, 0.8), Color(0.9, 0.8, 0.1), Color(0.1, 0.5, 0.2), Color(0.1, 0.1, 0.1), Color(0.5, 0.3, 0.2)][i]
				pipe([Vector3(I - 0.01, 1.7, -0.45 + i * 0.05), Vector3(I - 0.07, 1.45 - i * 0.05, -0.47 + i * 0.07), Vector3(I - 0.05, 1.05 + (i % 3) * 0.1, -0.5 + i * 0.09)], 0.004, c(col))
	else:
		var kone := st == 3
		var fl := c(Color(0.16, 0.17, 0.19), 0.35) if kone else c(Color(0.40, 0.43, 0.46), 0.6)
		box(Vector3(1.36, 0.006, 1.38), Vector3(0, 0.003, 0), fl)
		if kone:
			for i in 3:
				box(Vector3(0.003, 0.0065, 1.38), Vector3(-0.34 + i * 0.34, 0.0035, 0), c(Color(0.4, 0.42, 0.45)))
		box(Vector3(1.30, 0.008, 0.05), Vector3(0, 0.005, 0.69), al)
		var pan: Material = c(Color(0.78, 0.80, 0.80), 0.35, 0.1) if kone else c(Color(0.86, 0.83, 0.74), 0.4)
		var acc: Material = c(Color(0.16, 0.30, 0.50), 0.35) if kone else c(Color(0.16, 0.42, 0.29), 0.4)
		for s in [-1, 1]:
			for i in 3:
				if s < 0 and not kone and i == 1:
					box(Vector3(0.008, 0.95, 0.43), Vector3(s * (I - 0.004), 0.62, -0.45 + i * 0.45), pan)     # nouzové okno zůstává volné
				else:
					box(Vector3(0.008, 2.2, 0.43), Vector3(s * (I - 0.004), 1.25, -0.45 + i * 0.45), pan)
			box(Vector3(0.012, 0.12, 1.36), Vector3(s * (I - 0.006), 0.06, 0), M.m_brush)
		for i in 3:
			box(Vector3(0.43, 2.2, 0.008), Vector3(-0.45 + i * 0.45, 1.25, -I + 0.004), acc if i == 1 and not kone else pan)
		box(Vector3(1.36, 0.12, 0.012), Vector3(0, 0.06, -I + 0.006), M.m_brush)
		if kone:
			box(Vector3(1.28, 1.15, 0.006), Vector3(0, 1.68, -I + 0.011), c(Color(0.70, 0.76, 0.80), 0.32, 0.15))    # leštěný panel
			box(Vector3(1.30, 0.012, 0.014), Vector3(0, 1.10, -I + 0.012), M.m_brush)
		cyl(Vector3(-0.56, 0.92, -I + 0.06), Vector3(0.56, 0.92, -I + 0.06), 0.018, M.m_brush, -1, 14)
		for x in [-0.45, 0.45]:
			cyl(Vector3(x, 0.92, -I), Vector3(x, 0.92, -I + 0.06), 0.01, M.m_brush)
		box(Vector3(1.36, 0.012, 1.38), Vector3(0, 2.387, 0), M.m_brush)
		var led := c(Color(0.95, 0.98, 1.0), 0.3, 0.0, 2.2)
		if kone:
			for x in [-0.42, 0.0, 0.42]:
				for z in [-0.4, 0.4]:
					cyl(Vector3(x, 2.382, z), Vector3(x, 2.376, z), 0.05, led, -1, 18)
					ring(Vector3(x, 2.379, z), Vector3.UP, 0.055, 0.005, al)
		else:
			for x in [-0.45, 0.45]:
				box(Vector3(0.05, 0.006, 1.2), Vector3(x, 2.379, 0), led)
	return done(k)

## ovládací panel kabiny; počátek = střed kabiny na podlaze, panel na pravé stěně z 0.18–0.42
func cop(st: int) -> Mesh:
	var k := "cop%d" % st
	if cache.has(k):
		return cache[k]
	var x := 0.676
	if st == 0:
		box(Vector3(0.006, 1.30, 0.20), Vector3(x, 1.32, 0.3), M.m_brush)
		for y in [0.70, 1.32, 1.94]:
			for z in [0.215, 0.385]:
				cyl(Vector3(x, y, z), Vector3(x - 0.006, y, z), 0.007, M.m_grey, -1, 10)
		box(Vector3(0.004, 0.13, 0.20), Vector3(x - 0.002, 2.1, 0.3), c(Color(0.45, 0.08, 0.07), 0.3))      # smaltovaný štítek
		box(Vector3(0.004, 0.115, 0.185), Vector3(x - 0.003, 2.1, 0.3), c(Color(0.94, 0.92, 0.85), 0.25))
	elif st == 2:
		box(Vector3(0.014, 1.62, 0.24), Vector3(x - 0.004, 1.42, 0.3), M.m_brush)
		box(Vector3(0.004, 0.16, 0.18), Vector3(x - 0.012, 2.08, 0.3), c(Color(0.02, 0.03, 0.05), 0.08))
		box(Vector3(0.004, 0.02, 0.24), Vector3(x - 0.012, 1.955, 0.3), c(Color(0.12, 0.42, 0.26), 0.4))
		for f in 14:
			ring(Vector3(x - 0.011, 0.92 + f * 0.075, 0.27), Vector3.RIGHT, 0.028, 0.003, c(Color(0.25, 0.6, 1.0), 0.3, 0.0, 1.3))
	else:
		box(Vector3(0.012, 2.05, 0.26), Vector3(x - 0.004, 1.18, 0.3), c(Color(0.03, 0.035, 0.045), 0.06, 0.2))
		for z in [0.166, 0.434]:
			box(Vector3(0.016, 2.05, 0.008), Vector3(x - 0.004, 1.18, z), M.m_brush)
		for f in 14:
			ring(Vector3(x - 0.010, 0.92 + f * 0.075, 0.27), Vector3.RIGHT, 0.027, 0.002, M.m_brush)
		box(Vector3(0.003, 0.035, 0.10), Vector3(x - 0.011, 0.45, 0.3), c(Color(0.0, 0.30, 0.68), 0.4))
	return done(k)

## shrnovací (nůžková) mříž, střed; šířka 1.36, výška 2.2
func scissor() -> Mesh:
	if cache.has("sciss"):
		return cache["sciss"]
	var m := c(Color(0.52, 0.49, 0.44), 0.4, 0.4)
	var n := 10
	var w := 1.32 / n
	for i in n + 1:
		box(Vector3(0.012 if i % n else 0.03, 2.16, 0.008), Vector3(-0.66 + i * w, 0, 0), m)
	for y in [-0.75, 0.0, 0.75]:
		for i in n:
			var a := Vector3(-0.66 + i * w, y - 0.12, 0)
			for s in [-1, 1]:
				box(Vector3(Vector2(w, 0.24).length(), 0.013, 0.003), a + Vector3(w / 2, 0.12, s * 0.007), m, Vector3(0, 0, s * atan2(0.24, w)))
	box(Vector3(1.36, 0.025, 0.03), Vector3(0, 1.085, 0), M.m_grey)
	box(Vector3(1.36, 0.01, 0.02), Vector3(0, -1.095, 0), M.m_grey)
	box(Vector3(0.03, 0.14, 0.04), Vector3(0.63, -0.1, -0.02), M.m_btn_black)
	return done("sciss")

func light_curtain() -> Mesh:   # světelná závora Helgos (střed kabiny, podlaha)
	if cache.has("lcurt"):
		return cache["lcurt"]
	for s in [-1, 1]:
		box(Vector3(0.022, 2.0, 0.035), Vector3(s * 0.665, 1.08, 0.66), c(Color(0.07, 0.07, 0.08), 0.3))
		for i in 12:
			ball(Vector3(s * 0.654, 0.2 + i * 0.16, 0.66), 0.005, c(Color(1, 0.1, 0.05), 0.3, 0.0, 2.5))
	for i in 12:
		cyl(Vector3(-0.65, 0.2 + i * 0.16, 0.66), Vector3(0.65, 0.2 + i * 0.16, 0.66), 0.0015, c(Color(1, 0.1, 0.05, 0.28), 0.5, 0.0, 1.0), -1, 4)
	return done("lcurt")

## čelo šachty Transporta s portálem (z=0 střed plechu): trubkový rám, plech, nadpraží
func shaft_front() -> Mesh:
	if cache.has("sfront"):
		return cache["sfront"]
	var m: Material = M.m_frame
	for q in [[-0.435, 3.0], [0.435, 3.0]]:
		box(Vector3(0.045, 2.8, 0.06), Vector3(q[0], 1.4, 0), m)
	for y in [0.05, 1.05, 2.12, 2.77]:
		box(Vector3(0.36, 0.05, 0.05), Vector3(-0.6, y, 0.0), m)
	box(Vector3(0.83, 0.05, 0.05), Vector3(0, 2.77, 0), m)
	box(Vector3(0.83, 0.05, 0.02), Vector3(0, 0.01, 0.02), M.m_grey)
	return done("sfront")

# ============================================================ REKONSTRUKCE (vchod C)
func barrier() -> Mesh:
	if cache.has("barr"):
		return cache["barr"]
	var rd := c(Color(0.85, 0.12, 0.08), 0.5)
	var wh := c(Color(0.95, 0.95, 0.93), 0.5)
	for y in [0.62, 0.95]:
		for i in 9:
			box(Vector3(1.35 / 9.0, 0.14, 0.02), Vector3(-0.6 + i * 0.15, y, 0), rd if i % 2 == 0 else wh)
	for s in [-1, 1]:
		for q in [-1, 1]:
			cyl(Vector3(s * 0.6, 1.05, 0.0), Vector3(s * 0.6, 0, q * 0.22), 0.016, M.m_grey, -1, 8)
		box(Vector3(0.05, 0.02, 0.5), Vector3(s * 0.6, 0.01, 0), M.m_btn_black)
	for s in [-1, 1]:
		cyl(Vector3(s * 0.6, 1.02, 0), Vector3(s * 0.6, 1.10, 0), 0.035, c(Color(0.2, 0.2, 0.2)))
		ball(Vector3(s * 0.6, 1.15, 0), 0.055, c(Color(1, 0.55, 0.05), 0.2, 0.0, 2.0))
	return done("barr")

func oos_sign() -> Mesh:    # cedule na řetízku (střed, z=0 záda)
	if cache.has("oos"):
		return cache["oos"]
	box(Vector3(0.58, 0.36, 0.008), Vector3(0, 0, 0.006), c(Color(0.10, 0.10, 0.10)))
	box(Vector3(0.55, 0.33, 0.004), Vector3(0, 0, 0.011), c(Color(0.97, 0.80, 0.08), 0.5))
	for s in [-1, 1]:
		cyl(Vector3(s * 0.24, 0.17, 0.006), Vector3(0, 0.40, 0.006), 0.003, M.m_grey, -1, 5)
	ball(Vector3(0, 0.40, 0.006), 0.012, M.m_grey)
	for s in [-1, 1]:      # páska křížem přes dveře
		for i in 12:
			var t := (i + 0.5) / 12.0
			box(Vector3(0.115, 0.05, 0.002), Vector3((-0.40 + 0.80 * t) * s, -0.95 + 0.62 * t, 0.002 + 0.002 * s), c(Color(0.85, 0.12, 0.08)) if i % 2 else c(Color(0.95, 0.95, 0.93)), Vector3(0, 0, s * atan2(0.62, 0.80)))
	return done("oos")

func scaffold() -> Mesh:   # střed dole; 1.5 × 2.4 × 1.0
	if cache.has("scaf"):
		return cache["scaf"]
	var m := c(Color(0.62, 0.64, 0.64), 0.4, 0.5)
	for x in [-0.7, 0.7]:
		for z in [-0.45, 0.45]:
			cyl(Vector3(x, 0.06, z), Vector3(x, 2.4, z), 0.024, m)
			cyl(Vector3(x, 0, z), Vector3(x, 0.06, z), 0.05, m)
		for y in [0.35, 0.8, 1.25, 1.7, 2.35]:
			cyl(Vector3(x, y, -0.45), Vector3(x, y, 0.45), 0.018, m, -1, 8)
	for z in [-0.45, 0.45]:
		for y in [0.35, 1.25, 1.85, 2.35]:
			cyl(Vector3(-0.7, y, z), Vector3(0.7, y, z), 0.018, m, -1, 8)
	cyl(Vector3(-0.7, 0.35, 0.45), Vector3(0.7, 1.25, 0.45), 0.014, m, -1, 8)
	for i in 4:
		box(Vector3(1.5, 0.04, 0.2), Vector3(0, 1.29, -0.33 + i * 0.22), M.m_wood)
	cyl(Vector3(0.35, 1.31, 0.1), Vector3(0.35, 1.55, 0.1), 0.11, c(Color(0.2, 0.2, 0.22)), 0.14, 16)      # kbelík
	ball(Vector3(-0.3, 1.36, 0.0), 0.14, c(Color(0.95, 0.75, 0.1), 0.4), Vector3(0.8, 0.75, 1.0))           # přilba
	cyl(Vector3(-0.3, 1.31, 0.0), Vector3(-0.3, 1.32, 0.0), 0.15, c(Color(0.95, 0.75, 0.1), 0.4), -1, 18)
	return done("scaf")

func site_stuff() -> Mesh:   # materiál na stavbě, vedle šachty (x 0–2.4, z −0.5–0.5)
	if cache.has("site"):
		return cache["site"]
	# cívka kabelu
	for x in [0.15, 0.45]:
		cyl(Vector3(x - 0.015, 0.3, 0.25), Vector3(x + 0.015, 0.3, 0.25), 0.3, M.m_wood, -1, 24)
	cyl(Vector3(0.15, 0.3, 0.25), Vector3(0.45, 0.3, 0.25), 0.22, c(Color(0.85, 0.35, 0.05), 0.5), -1, 24)
	# pytle s maltou
	for i in 5:
		box(Vector3(0.5, 0.11, 0.34), Vector3(0.9 + 0.02 * (i % 2), 0.055 + i * 0.11, -0.2), c(Color(0.72, 0.68, 0.58), 1.0), Vector3(0, 0.06 * (i % 3 - 1), 0))
		box(Vector3(0.3, 0.004, 0.16), Vector3(0.9 + 0.02 * (i % 2), 0.112 + i * 0.11, -0.2), c(Color(0.75, 0.2, 0.1), 1.0))
	# kufr s nářadím
	box(Vector3(0.48, 0.2, 0.22), Vector3(0.95, 0.10, 0.36), c(Color(0.78, 0.12, 0.08), 0.35))
	box(Vector3(0.44, 0.02, 0.19), Vector3(0.95, 0.205, 0.36), c(Color(0.15, 0.15, 0.15)))
	cyl(Vector3(0.80, 0.235, 0.36), Vector3(1.10, 0.235, 0.36), 0.012, M.m_steel)
	# nová křídla dveří v ochranné fólii opřená o zeď
	for i in 3:
		box(Vector3(0.42, 2.05, 0.03), Vector3(1.7 + i * 0.06, 1.02, -0.28 + i * 0.07), M.m_brush, Vector3(-0.09, 0, 0))
		box(Vector3(0.43, 0.10, 0.034), Vector3(1.7 + i * 0.06, 0.6, -0.245 + i * 0.07), c(Color(0.1, 0.35, 0.75)), Vector3(-0.09, 0, 0))
	# reflektor na stojanu
	for a in 3:
		cyl(Vector3(1.75, 0.55, 0.45), Vector3(1.75 + cos(a * TAU / 3) * 0.3, 0, 0.45 + sin(a * TAU / 3) * 0.3), 0.012, M.m_btn_black, -1, 6)
	cyl(Vector3(1.75, 0.5, 0.45), Vector3(1.75, 1.35, 0.45), 0.014, M.m_grey)
	box(Vector3(0.10, 0.22, 0.3), Vector3(1.72, 1.42, 0.45), c(Color(0.95, 0.75, 0.1), 0.4))
	box(Vector3(0.01, 0.17, 0.25), Vector3(1.665, 1.42, 0.45), c(Color(1, 0.97, 0.85), 0.3, 0.0, 3.0))
	return done("site")

func open_cabinet() -> Mesh:    # otevřený rozvaděč s dráty (záda −z)
	if cache.has("ocab"):
		return cache["ocab"]
	var g := c(Color(0.55, 0.58, 0.55), 0.5, 0.3)
	box(Vector3(0.7, 1.0, 0.02), Vector3(0, 0, 0.01), g)
	for s in [-1, 1]:
		box(Vector3(0.02, 1.0, 0.2), Vector3(s * 0.34, 0, 0.1), g)
		box(Vector3(0.7, 0.02, 0.2), Vector3(0, s * 0.49, 0.1), g)
	box(Vector3(0.02, 0.98, 0.66), Vector3(-0.36, 0, 0.52), g)                    # otevřená dvířka
	for r in 4:
		box(Vector3(0.6, 0.02, 0.02), Vector3(0, 0.35 - r * 0.22, 0.04), M.m_steel)
		for i in 7:
			box(Vector3(0.06, 0.11, 0.07), Vector3(-0.25 + i * 0.083, 0.35 - r * 0.22, 0.075), c([Color(0.12, 0.12, 0.12), Color(0.85, 0.85, 0.8), Color(0.25, 0.25, 0.28)][(i + r) % 3], 0.4))
	for i in 9:
		var col: Color = [Color(0.8, 0.1, 0.1), Color(0.1, 0.3, 0.8), Color(0.9, 0.8, 0.1), Color(0.1, 0.5, 0.2), Color(0.1, 0.1, 0.1)][i % 5]
		pipe([Vector3(-0.24 + i * 0.06, -0.36, 0.10), Vector3(-0.22 + i * 0.055, -0.55, 0.17), Vector3(-0.3 + i * 0.075, -0.72 - (i % 3) * 0.06, 0.14)], 0.005, c(col))
	return done("ocab")

# ============================================================ SKLEP – MÍSTNOSTI
func fire_door() -> Mesh:   # otevřené požární dveře v průchodu mezi vchody (průchod podél x; střed dole, šířka v z 1.2)
	if cache.has("fdr"):
		return cache["fdr"]
	var g := c(Color(0.48, 0.52, 0.50), 0.45, 0.3)
	for s in [-1, 1]:
		box(Vector3(0.16, 2.1, 0.05), Vector3(0, 1.05, s * 0.58), g)
	box(Vector3(0.16, 0.05, 1.2), Vector3(0, 2.08, 0), g)
	box(Vector3(1.05, 2.02, 0.05), Vector3(-0.60, 1.03, 0.625), g)                   # křídlo otevřené ke zdi
	box(Vector3(0.12, 0.03, 0.02), Vector3(-1.0, 1.05, 0.59), M.m_btn_black)
	box(Vector3(0.3, 0.12, 0.003), Vector3(-0.6, 1.6, 0.598), c(Color(0.8, 0.1, 0.08)))
	return done("fdr")

func stall2() -> Mesh:     # kóje bez dvířek: šířka 1.6, hloubka 3, otvor x 0.42–1.22
	if cache.has("stall2"):
		return cache["stall2"]
	var w: Material = M.m_wood
	for i in 23:
		box(Vector3(0.018, 2.12, 0.075), Vector3(0, 1.1, 0.07 + i * 0.13), w)
	for y in [0.25, 1.15, 2.05]:
		box(Vector3(0.05, 0.07, 3.0), Vector3(0.03, y, 1.5), w)
	for z in [0.03, 2.97]:
		box(Vector3(0.07, 2.25, 0.07), Vector3(0.0, 1.125, z), w)
	for q in [[0.05, 3], [1.27, 3]]:
		for i in q[1]:
			box(Vector3(0.075, 2.12, 0.018), Vector3(q[0] + 0.04 + i * 0.125, 1.1, 0.0), w)
		for y in [0.25, 1.15, 2.05]:
			box(Vector3(0.38, 0.07, 0.04), Vector3(q[0] + 0.17, y, 0.025), w)
	for x in [0.40, 1.24]:
		box(Vector3(0.05, 2.25, 0.07), Vector3(x, 1.125, 0.02), w)
	box(Vector3(1.6, 0.06, 0.06), Vector3(0.8, 2.22, 0.02), w)
	return done("stall2")

func stall_door() -> Mesh:   # pant x=0, šířka 0.78
	if cache.has("stalld"):
		return cache["stalld"]
	var w: Material = M.m_wood
	for i in 6:
		box(Vector3(0.085, 2.08, 0.018), Vector3(0.06 + i * 0.132, 1.08, -0.01), w)
	for y in [0.3, 1.8]:
		box(Vector3(0.78, 0.08, 0.025), Vector3(0.39, y, 0.012), w)
	box(Vector3(1.6, 0.07, 0.022), Vector3(0.39, 1.05, 0.012), w, Vector3(0, 0, 1.13))
	for y in [0.3, 1.8]:
		box(Vector3(0.22, 0.03, 0.006), Vector3(0.10, y, -0.022), M.m_grey)
	box(Vector3(0.1, 0.035, 0.006), Vector3(0.72, 1.0, -0.022), M.m_grey)
	box(Vector3(0.05, 0.055, 0.02), Vector3(0.72, 0.94, -0.03), M.m_brass)
	ring(Vector3(0.72, 0.975, -0.03), Vector3.BACK, 0.017, 0.004, M.m_steel)
	box(Vector3(0.16, 0.10, 0.006), Vector3(0.39, 1.55, -0.022), c(Color(0.93, 0.92, 0.86)))
	return done("stalld")

func shelf_jars(v: int) -> Mesh:    # regál 1.4 × 1.8 × 0.4, střed dole, záda +z
	var k := "sjar%d" % v
	if cache.has(k):
		return cache[k]
	var rng := RandomNumberGenerator.new()
	rng.seed = v * 17 + 3
	for x in [-0.68, 0.68]:
		for z in [-0.17, 0.17]:
			box(Vector3(0.04, 1.8, 0.04), Vector3(x, 0.9, z), M.m_wood)
	for y in [0.15, 0.6, 1.05, 1.5]:
		box(Vector3(1.4, 0.025, 0.4), Vector3(0, y, 0), M.m_wood)
	for y in [0.6, 1.05, 1.5]:
		for i in 9:
			if rng.randf() < 0.2:
				continue
			var p := Vector3(-0.58 + i * 0.145, y + 0.0125, rng.randf_range(-0.09, 0.06))
			var col := Color(rng.randf_range(0.5, 0.85), rng.randf_range(0.15, 0.5), rng.randf_range(0.04, 0.15))
			var h := rng.randf_range(0.12, 0.18)
			cyl(p, p + Vector3(0, h, 0), 0.048, c(Color(col.r, col.g, col.b).lerp(Color(0.6, 0.4, 0.1), 0.2), 0.12), -1, 12)
			cyl(p + Vector3(0, h, 0), p + Vector3(0, h + 0.022, 0), 0.044, c([Color(0.85, 0.7, 0.2), Color(0.85, 0.85, 0.85), Color(0.7, 0.15, 0.1)][rng.randi() % 3], 0.35, 0.3), -1, 12)
			box(Vector3(0.05, 0.04, 0.002), p + Vector3(0, h * 0.5, -0.0485), c(Color(0.94, 0.92, 0.84)))
	# demižon a bedna brambor dole
	ball(Vector3(-0.4, 0.32, 0), 0.155, c(Color(0.16, 0.34, 0.2), 0.1))
	cyl(Vector3(-0.4, 0.44, 0), Vector3(-0.4, 0.56, 0), 0.03, c(Color(0.16, 0.34, 0.2), 0.1))
	box(Vector3(0.6, 0.22, 0.34), Vector3(0.2, 0.27, 0), M.m_wood)
	for i in 14:
		ball(Vector3(-0.02 + (i % 7) * 0.073, 0.39, -0.08 + int(i / 7.0) * 0.14), 0.05, c(Color(0.62, 0.48, 0.28), 1.0), Vector3(1.1, 0.8, 0.9))
	return done(k)

func tyres_skis() -> Mesh:     # pneumatiky, lyže a sáňky, střed dole
	if cache.has("tyres"):
		return cache["tyres"]
	for i in 4:
		ring(Vector3(-0.3, 0.09 + i * 0.17, 0.2), Vector3.UP, 0.23, 0.085, c(Color(0.07, 0.07, 0.07), 0.95))
	for i in 2:
		var x := 0.25 + i * 0.1
		box(Vector3(0.075, 1.8, 0.018), Vector3(x, 0.9, 0.36), c(Color(0.75, 0.15, 0.1), 0.3), Vector3(0.10, 0, 0))
		box(Vector3(0.05, 0.05, 0.05), Vector3(x, 0.8, 0.33), M.m_steel)
		cyl(Vector3(x + 0.22, 0, 0.27), Vector3(x + 0.22, 1.2, 0.42), 0.009, M.m_steel, -1, 6)
	for x in [0.2, 0.52]:     # sáňky
		box(Vector3(0.03, 0.03, 0.95), Vector3(x, 0.015, -0.35), M.m_hand)
		cyl(Vector3(x, 0.015, -0.82), Vector3(x, 0.22, -0.95), 0.014, M.m_hand)
		for z in [-0.6, -0.1]:
			box(Vector3(0.03, 0.2, 0.03), Vector3(x, 0.12, z), M.m_hand)
	for i in 5:
		box(Vector3(0.38, 0.015, 0.09), Vector3(0.36, 0.225, -0.72 + i * 0.17), M.m_wood)
	return done("tyres")

func armchair() -> Mesh:   # střed kvádru 0.75 × 0.9 × 0.75
	if cache.has("armch"):
		return cache["armch"]
	var m := c(Color(0.46, 0.24, 0.22), 1.0)
	box(Vector3(0.7, 0.18, 0.65), Vector3(0, -0.2, 0), m)
	box(Vector3(0.5, 0.12, 0.55), Vector3(0, -0.05, -0.05), m)
	box(Vector3(0.6, 0.6, 0.13), Vector3(0, 0.12, 0.28), m, Vector3(0.14, 0, 0))
	for s in [-1, 1]:
		box(Vector3(0.1, 0.28, 0.6), Vector3(s * 0.31, -0.0, -0.02), m)
		cyl(Vector3(s * 0.31, 0.14, -0.32), Vector3(s * 0.31, 0.14, 0.28), 0.06, m)
		for z in [-0.27, 0.27]:
			cyl(Vector3(s * 0.28, -0.28, z), Vector3(s * 0.3, -0.45, z), 0.022, M.m_hand, 0.014)
	return done("armch")

func coal() -> Mesh:
	if cache.has("coal"):
		return cache["coal"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 90:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.6
		var h := maxf(0.02, 0.42 * (1.0 - r / 0.62))
		ball(Vector3(cos(a) * r, h * rng.randf_range(0.5, 1.0), sin(a) * r * 0.8), rng.randf_range(0.06, 0.11), c([Color(0.05, 0.05, 0.055), Color(0.09, 0.09, 0.095), Color(0.03, 0.03, 0.03)][i % 3], 0.45), Vector3(1, 0.75, 0.9))
	cyl(Vector3(0.35, 0.1, -0.45), Vector3(0.62, 1.15, -0.1), 0.015, M.m_hand)        # lopata
	box(Vector3(0.22, 0.02, 0.28), Vector3(0.30, 0.10, -0.52), M.m_grey, Vector3(0.3, 0.3, 0))
	return done("coal")

## výměníková stanice: ležaté výměníky, čerpadla, rozdělovač, manometry; x 0–3.6, z −0.75–0.5
func heat_station() -> Mesh:
	if cache.has("station"):
		return cache["station"]
	var ins := c(Color(0.76, 0.78, 0.76), 0.4, 0.45)
	var red := c(Color(0.75, 0.1, 0.08), 0.4)
	var blue := c(Color(0.1, 0.3, 0.7), 0.4)
	var gr := c(Color(0.25, 0.42, 0.35), 0.45, 0.2)
	for i in 2:
		var y := 0.62 + i * 0.85
		cyl(Vector3(0.15, y, -0.4), Vector3(2.05, y, -0.4), 0.3, ins, -1, 24)
		for x in [0.15, 2.05]:
			ball(Vector3(x, y, -0.4), 0.3, ins, Vector3(0.45, 1, 1))
		for x in [0.45, 1.1, 1.75]:
			cyl(Vector3(x - 0.02, y, -0.4), Vector3(x + 0.02, y, -0.4), 0.306, M.m_grey, -1, 24)
	for x in [0.4, 1.8]:
		for z in [-0.72, -0.08]:
			box(Vector3(0.06, 1.75, 0.06), Vector3(x, 0.875, z), M.m_grey)
		for y in [0.28, 1.13]:
			box(Vector3(0.06, 0.06, 0.7), Vector3(x, y, -0.4), M.m_grey)
	# rozdělovač a sběrač
	for q in [[0.55, red], [0.95, blue]]:
		cyl(Vector3(2.45, q[0], -0.55), Vector3(3.6, q[0], -0.55), 0.085, ins, -1, 14)
		for i in 4:
			var x := 2.6 + i * 0.28
			pipe([Vector3(x, q[0], -0.55), Vector3(x, q[0] + 0.2, -0.55 + 0.02)], 0.03, ins)
	for i in 4:
		var x := 2.6 + i * 0.28
		var cc: Material = red if i % 2 == 0 else blue
		cyl(Vector3(x, 1.0, -0.53), Vector3(x, 2.5, -0.53), 0.032, ins)
		valve(Vector3(x, 1.45, -0.53), Vector3.BACK, Vector3.UP, 0.032, cc, M.m_brass)
		cyl(Vector3(x, 1.9, -0.53), Vector3(x, 1.9, -0.46), 0.008, M.m_brass, -1, 6)
		cyl(Vector3(x, 1.9, -0.46), Vector3(x, 1.9, -0.44), 0.05, c(Color(0.93, 0.93, 0.9)), -1, 16)
		box(Vector3(0.004, 0.04, 0.003), Vector3(x + 0.01, 1.915, -0.438), c(Color(0.8, 0.1, 0.05)), Vector3(0, 0, -0.6))
	for x in [2.5, 3.55]:
		for y in [0.55]:
			box(Vector3(0.05, 1.0, 0.05), Vector3(x, 0.5, -0.55), M.m_grey)
	# napojení na páteřní rozvody (z 1.95/2.2 na x místní; patro y 2.5)
	pipe([Vector3(2.6, 2.5, -0.53), Vector3(2.6, 2.65, -0.53), Vector3(2.6, 2.65, 1.15), Vector3(2.6, 2.5, 1.15)], 0.032, ins)
	pipe([Vector3(2.88, 2.5, -0.53), Vector3(2.88, 2.7, -0.53), Vector3(2.88, 2.7, 1.4), Vector3(2.88, 2.5, 1.4)], 0.032, ins)
	pipe([Vector3(3.16, 2.5, -0.53), Vector3(3.16, 2.62, -0.53), Vector3(3.16, 2.62, -0.75)], 0.032, ins)
	pipe([Vector3(3.44, 2.5, -0.53), Vector3(3.44, 2.62, -0.53), Vector3(3.44, 2.62, -0.75)], 0.032, ins)
	pipe([Vector3(2.05, 1.72, -0.4), Vector3(2.05, 1.95, -0.4), Vector3(2.35, 1.95, -0.4), Vector3(2.35, 0.55, -0.4), Vector3(2.45, 0.55, -0.55)], 0.04, ins)
	# čerpadla na soklu
	box(Vector3(1.7, 0.12, 0.45), Vector3(1.2, 0.06, 0.2), M.m_conc)
	for i in 2:
		var x := 0.75 + i * 0.85
		cyl(Vector3(x - 0.05, 0.32, 0.2), Vector3(x + 0.3, 0.32, 0.2), 0.12, gr, -1, 18)
		cyl(Vector3(x - 0.2, 0.32, 0.2), Vector3(x - 0.05, 0.32, 0.2), 0.16, gr, 0.13, 18)
		box(Vector3(0.45, 0.09, 0.2), Vector3(x + 0.05, 0.165, 0.2), gr)
		pipe([Vector3(x - 0.13, 0.45, 0.2), Vector3(x - 0.13, 0.75, 0.2), Vector3(x - 0.13, 0.75, -0.15)], 0.035, ins)
		flange(Vector3(x - 0.13, 0.5, 0.2), Vector3.UP, 0.06, gr)
	return done("station")

func bike_rack() -> Mesh:   # stojan se 4 koly je složen z rack + bike; délka 2.6 v x
	if cache.has("brack"):
		return cache["brack"]
	for z in [-0.18, 0.18]:
		cyl(Vector3(-1.3, 0.03, z), Vector3(1.3, 0.03, z), 0.02, M.m_grey)
	for i in 9:
		var x := -1.2 + i * 0.3
		pipe([Vector3(x, 0.03, -0.18), Vector3(x, 0.42, -0.1), Vector3(x, 0.42, 0.1), Vector3(x, 0.03, 0.18)], 0.01, M.m_grey)
	return done("brack")

func pram() -> Mesh:
	if cache.has("pram"):
		return cache["pram"]
	var m := c(Color(0.22, 0.30, 0.48), 0.8)
	ball(Vector3(0, 0.72, 0), 0.32, m, Vector3(0.7, 0.55, 1.15))
	box(Vector3(0.42, 0.16, 0.7), Vector3(0, 0.78, 0), m)
	ball(Vector3(0, 0.88, 0.22), 0.27, c(Color(0.28, 0.38, 0.58), 0.8), Vector3(0.82, 0.9, 0.7))
	for s in [-1, 1]:
		for z in [-0.28, 0.28]:
			ring(Vector3(s * 0.24, 0.15, z), Vector3.RIGHT, 0.13, 0.016, c(Color(0.08, 0.08, 0.08)))
		cyl(Vector3(s * 0.22, 0.15, -0.28), Vector3(s * 0.2, 0.62, 0.2), 0.01, M.m_steel, -1, 6)
		cyl(Vector3(s * 0.22, 0.15, 0.28), Vector3(s * 0.2, 0.62, -0.2), 0.01, M.m_steel, -1, 6)
		cyl(Vector3(s * 0.2, 0.7, -0.3), Vector3(s * 0.2, 1.02, -0.6), 0.01, M.m_steel, -1, 6)
	for z in [-0.28, 0.28]:
		cyl(Vector3(-0.25, 0.15, z), Vector3(0.25, 0.15, z), 0.01, M.m_steel, -1, 6)
	cyl(Vector3(-0.2, 1.02, -0.6), Vector3(0.2, 1.02, -0.6), 0.014, M.m_btn_black)
	return done("pram")

func shelter() -> Mesh:   # vybavení úkrytu CO: palandy + regál s maskami a filtrem; x 0–3.6, z −0.4–0.4
	if cache.has("co"):
		return cache["co"]
	var g := c(Color(0.30, 0.36, 0.26), 0.6)
	for x in [0.03, 1.87]:
		for z in [-0.36, 0.36]:
			cyl(Vector3(x, 0, z), Vector3(x, 1.75, z), 0.022, M.m_grey)
	for y in [0.4, 1.3]:
		box(Vector3(1.88, 0.04, 0.74), Vector3(0.95, y, 0), M.m_wood)
		box(Vector3(1.84, 0.09, 0.70), Vector3(0.95, y + 0.065, 0), c(Color(0.42, 0.42, 0.36), 1.0))
		box(Vector3(1.1, 0.06, 0.72), Vector3(1.25, y + 0.135, 0), g)
		ball(Vector3(0.28, y + 0.15, 0), 0.22, c(Color(0.80, 0.78, 0.70), 1.0), Vector3(0.7, 0.3, 1.1))
	# filtroventilace
	cyl(Vector3(2.45, 0.05, -0.1), Vector3(2.45, 0.85, -0.1), 0.24, g, -1, 20)
	for y in [0.1, 0.8]:
		cyl(Vector3(2.45, y - 0.02, -0.1), Vector3(2.45, y + 0.02, -0.1), 0.26, g, -1, 20)
	cyl(Vector3(2.45, 0, -0.1), Vector3(2.45, 0.05, -0.1), 0.2, M.m_grey)
	pipe([Vector3(2.45, 0.85, -0.1), Vector3(2.45, 2.65, -0.1), Vector3(2.45, 2.65, -0.4)], 0.07, M.m_grey)
	pipe([Vector3(2.62, 0.55, 0.05), Vector3(2.8, 0.55, 0.15), Vector3(2.8, 0.75, 0.15)], 0.012, M.m_steel)
	# regál s bednami a maskami
	for x in [3.0, 3.9]:
		for z in [-0.35, 0.0]:
			box(Vector3(0.04, 1.8, 0.04), Vector3(x, 0.9, z), M.m_grey)
	for y in [0.1, 0.65, 1.2, 1.75]:
		box(Vector3(0.94, 0.02, 0.4), Vector3(3.45, y, -0.175), M.m_grey)
	for i in 3:
		box(Vector3(0.27, 0.3, 0.32), Vector3(3.16 + i * 0.29, 0.26, -0.175), g)
		box(Vector3(0.12, 0.05, 0.004), Vector3(3.16 + i * 0.29, 0.30, -0.012), c(Color(0.9, 0.9, 0.8)))
	for y in [0.66, 1.21]:
		for i in 4:
			var p := Vector3(3.12 + i * 0.22, y + 0.11, -0.12)
			ball(p, 0.1, c(Color(0.25, 0.27, 0.24), 0.6), Vector3(0.85, 1.05, 0.9))
			for s in [-1, 1]:
				cyl(p + Vector3(s * 0.035, 0.03, 0.08), p + Vector3(s * 0.035, 0.03, 0.095), 0.025, c(Color(0.5, 0.6, 0.62), 0.05), -1, 12)
			cyl(p + Vector3(0, -0.04, 0.07), p + Vector3(0, -0.06, 0.14), 0.035, g, -1, 12)
	return done("co")

func work_bench() -> Mesh:   # ponk 3 × 0.9 × 0.8 (střed kvádru), záda +z, s tabulí nářadí
	if cache.has("wbench"):
		return cache["wbench"]
	box(Vector3(3.0, 0.07, 0.8), Vector3(0, 0.415, 0), M.m_wood)
	for x in [-1.42, -0.5, 1.42]:
		for z in [-0.33, 0.33]:
			box(Vector3(0.08, 0.83, 0.08), Vector3(x, -0.035, z), M.m_wood)
	box(Vector3(2.9, 0.03, 0.7), Vector3(0, -0.25, 0), M.m_wood)
	box(Vector3(0.9, 0.6, 0.7), Vector3(0.96, 0.08, 0.0), c(Color(0.32, 0.42, 0.40), 0.5, 0.2))
	for i in 3:
		box(Vector3(0.84, 0.17, 0.012), Vector3(0.96, 0.27 - i * 0.19, -0.352), c(Color(0.38, 0.49, 0.46), 0.45, 0.2))
		cyl(Vector3(0.84, 0.27 - i * 0.19, -0.375), Vector3(1.08, 0.27 - i * 0.19, -0.375), 0.007, M.m_steel, -1, 6)
	# svěrák
	var v := c(Color(0.18, 0.32, 0.48), 0.45, 0.2)
	cyl(Vector3(-1.1, 0.45, -0.2), Vector3(-1.1, 0.50, -0.2), 0.09, v, -1, 16)
	box(Vector3(0.12, 0.13, 0.2), Vector3(-1.1, 0.56, -0.16), v)
	box(Vector3(0.12, 0.13, 0.06), Vector3(-1.1, 0.56, -0.34), v)
	cyl(Vector3(-1.1, 0.53, -0.26), Vector3(-1.1, 0.53, -0.46), 0.015, M.m_steel)
	cyl(Vector3(-1.2, 0.53, -0.45), Vector3(-1.0, 0.53, -0.45), 0.007, M.m_steel, -1, 6)
	# bruska
	box(Vector3(0.14, 0.16, 0.14), Vector3(-0.35, 0.53, 0.0), v)
	for s in [-1, 1]:
		cyl(Vector3(-0.35 + s * 0.12, 0.60, 0.0), Vector3(-0.35 + s * 0.16, 0.60, 0.0), 0.095, M.m_grey, -1, 20)
	cyl(Vector3(-0.51, 0.60, 0), Vector3(-0.19, 0.60, 0), 0.03, M.m_steel)
	for i in 5:       # plechovky
		cyl(Vector3(0.35 + i * 0.16, 0.45, 0.25), Vector3(0.35 + i * 0.16, 0.58, 0.25), 0.055, c([Color(0.7, 0.2, 0.1), Color(0.2, 0.4, 0.6), Color(0.8, 0.7, 0.2), Color(0.3, 0.5, 0.3), Color(0.8, 0.8, 0.78)][i], 0.4), -1, 16)
	# tabule s nářadím
	box(Vector3(3.0, 1.1, 0.03), Vector3(0, 1.25, 0.46), c(Color(0.48, 0.36, 0.24), 0.9))
	for i in 6:       # klíče podle velikosti
		var L := 0.16 + i * 0.045
		cyl(Vector3(-1.35 + i * 0.12, 1.65, 0.435), Vector3(-1.35 + i * 0.12, 1.65 - L, 0.435), 0.009, M.m_steel, -1, 6)
		ring(Vector3(-1.35 + i * 0.12, 1.665, 0.435), Vector3.BACK, 0.018, 0.006, M.m_steel)
	for i in 4:       # šroubováky
		cyl(Vector3(-0.45 + i * 0.1, 1.65, 0.43), Vector3(-0.45 + i * 0.1, 1.53, 0.43), 0.014, c([Color(0.8, 0.1, 0.1), Color(0.9, 0.7, 0.1), Color(0.1, 0.4, 0.7), Color(0.1, 0.5, 0.2)][i], 0.4))
		cyl(Vector3(-0.45 + i * 0.1, 1.53, 0.43), Vector3(-0.45 + i * 0.1, 1.38, 0.43), 0.004, M.m_steel, -1, 6)
	for i in 2:       # kladiva
		cyl(Vector3(0.12 + i * 0.22, 1.62, 0.43), Vector3(0.12 + i * 0.22, 1.30, 0.43), 0.012, M.m_hand)
		box(Vector3(0.13, 0.04, 0.035), Vector3(0.12 + i * 0.22, 1.63, 0.43), M.m_grey)
	box(Vector3(0.55, 0.12, 0.004), Vector3(0.95, 1.45, 0.438), M.m_steel, Vector3(0, 0, -0.1))     # pila
	box(Vector3(0.13, 0.13, 0.02), Vector3(1.28, 1.42, 0.434), M.m_hand)
	return done("wbench")

func compressor() -> Mesh:
	if cache.has("compr"):
		return cache["compr"]
	var m := c(Color(0.78, 0.18, 0.1), 0.35)
	cyl(Vector3(-0.35, 0.32, 0), Vector3(0.35, 0.32, 0), 0.19, m, -1, 20)
	for s in [-1, 1]:
		ball(Vector3(s * 0.35, 0.32, 0), 0.19, m, Vector3(0.45, 1, 1))
		ring(Vector3(-0.28, 0.12, s * 0.2), Vector3.BACK, 0.09, 0.028, c(Color(0.07, 0.07, 0.07)))
		cyl(Vector3(0.28, 0.2, s * 0.1), Vector3(0.28, 0, s * 0.12), 0.015, M.m_grey)
	box(Vector3(0.24, 0.2, 0.2), Vector3(-0.12, 0.6, 0), M.m_grey)
	cyl(Vector3(0.05, 0.6, 0), Vector3(0.32, 0.6, 0), 0.09, c(Color(0.12, 0.12, 0.13)), -1, 16)
	return done("compr")

func wash_pipes() -> Mesh:    # přívody a odpady k pračkám + výlevka; zeď +z (z=0), x 1.2–5.2
	if cache.has("wpipes"):
		return cache["wpipes"]
	var cold := c(Color(0.45, 0.6, 0.72), 0.5)
	var grey := c(Color(0.55, 0.55, 0.53), 0.6)
	box(Vector3(5.0, 1.7, 0.012), Vector3(3.4, 0.85, -0.006), M.m_tile)
	pipe([Vector3(1.2, 1.05, -0.06), Vector3(5.4, 1.05, -0.06), Vector3(5.4, 2.3, -0.06)], 0.018, cold)
	cyl(Vector3(1.0, 0.18, -0.08), Vector3(5.6, 0.14, -0.08), 0.04, grey)
	for i in 3:
		var x := 1.5 + i * 0.8
		cyl(Vector3(x, 1.05, -0.06), Vector3(x, 1.05, -0.14), 0.012, M.m_brass)
		ball(Vector3(x, 1.05, -0.14), 0.02, M.m_brass)
		pipe([Vector3(x, 1.05, -0.14), Vector3(x, 0.8, -0.18), Vector3(x, 0.7, -0.3)], 0.011, grey)
		pipe([Vector3(x + 0.2, 0.16, -0.08), Vector3(x + 0.2, 0.55, -0.1), Vector3(x + 0.2, 0.62, -0.3)], 0.016, grey)
	# betonová výlevka s baterií
	box(Vector3(0.9, 0.35, 0.55), Vector3(4.6, 0.65, -0.30), M.m_conc)
	box(Vector3(0.78, 0.01, 0.43), Vector3(4.6, 0.826, -0.30), c(Color(0.25, 0.27, 0.28), 0.2))
	for x in [4.25, 4.95]:
		box(Vector3(0.12, 0.48, 0.45), Vector3(x, 0.24, -0.27), M.m_conc)
	pipe([Vector3(4.6, 1.05, -0.06), Vector3(4.6, 1.05, -0.16), Vector3(4.6, 1.12, -0.2), Vector3(4.6, 1.12, -0.32), Vector3(4.6, 1.04, -0.34)], 0.012, M.m_brass)
	return done("wpipes")

func clothes(i: int) -> Mesh:    # prádlo na šňůře: 0 tričko, 1 ručník, 2 kalhoty, 3 prostěradlo; y=0 šňůra
	var k := "cloth%d" % i
	if cache.has(k):
		return cache[k]
	var cc: Material = c([Color(0.78, 0.22, 0.2), Color(0.86, 0.80, 0.55), Color(0.22, 0.32, 0.52), Color(0.92, 0.92, 0.89), Color(0.32, 0.55, 0.36)][i], 1.0)
	match i:
		0, 4:
			box(Vector3(0.44, 0.55, 0.012), Vector3(0, -0.275, 0), cc)
			for s in [-1, 1]:
				box(Vector3(0.2, 0.17, 0.012), Vector3(s * 0.28, -0.11, 0), cc, Vector3(0, 0, -s * 0.5))
		1:
			box(Vector3(0.42, 0.8, 0.012), Vector3(0, -0.4, 0), cc)
			for y in [-0.68, -0.73]:
				box(Vector3(0.42, 0.02, 0.014), Vector3(0, y, 0), c(Color(0.7, 0.3, 0.2), 1.0))
		2:
			box(Vector3(0.36, 0.22, 0.014), Vector3(0, -0.11, 0), cc)
			for s in [-1, 1]:
				box(Vector3(0.165, 0.75, 0.014), Vector3(s * 0.098, -0.56, 0), cc)
		3:
			for j in 8:
				cyl(Vector3(-0.42 + j * 0.12, 0, 0.01 * (j % 2)), Vector3(-0.42 + j * 0.12, -1.05, 0.02 * (j % 2)), 0.065, cc, -1, 6)
	for s in [-0.17, 0.17]:
		box(Vector3(0.012, 0.06, 0.022), Vector3(s, 0.0, 0), M.m_wood)
	return done(k)
