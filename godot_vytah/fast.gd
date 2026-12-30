extends RefCounted
## Zrychlení kreslení (hlavně pro telefon). Hra o všech předmětech ví dál, jen se kreslí chytřeji:
##  1) dům je rozdělený na buňky (vchod × patro × chodba/byt) a kreslí se jen ty, které může být vidět,
##  2) nehybné kvádry jedné buňky jsou slité do pár velkých sítí,
##  3) textura se čte jednou na pixel (místo 3–6× u triplanaru).
## Když v buňce začne hořet, slitá síť se zruší a předměty se zase kreslí jednotlivě.

const HALL := 0
const SHELL := 4      # stěny a podlahy bytů; 1–3 = jednotlivé byty
const EXT := 5        # fasáda jednoho vchodu
const WORLD := 6      # okolí domu
const BACK := 8       # vchodové dveře a okénka chodby – vidět zevnitř i zvenku
const TALL := 7       # šachta a kabina přes všechna patra

var M: Node3D
var cells := {}       # Vector4i(vchod, patro, zóna, 0) -> {items, lights, batch, on}
var owner_of := {}    # slitý MeshInstance3D -> klíč buňky
var merged := {}      # klíč -> [MeshInstance3D]
var door_cells := []  # [index ve flat_doors, vchod, patro, byt, čas do kdy je vidět]
var backdrop: Array = []
var last_view := []
var _conv := {}
var _vc := {}
var _shaders := {}
var _boxes := {}

func _init(main: Node3D) -> void:
	M = main

# ------------------------------------------------------------ materiály
static func plain(m: Material) -> bool:
	return m is StandardMaterial3D and m.albedo_texture == null and not m.emission_enabled and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED

## společný materiál pro jednobarevné plochy – barva je ve vrcholech
func vc(m: StandardMaterial3D) -> StandardMaterial3D:
	var k := "%s%s" % [m.roughness < 0.5, m.metallic > 0.25]
	if not _vc.has(k):
		var v := StandardMaterial3D.new()
		v.vertex_color_use_as_albedo = true
		v.vertex_color_is_srgb = true
		v.roughness = 0.38 if m.roughness < 0.5 else 0.78
		v.metallic = 0.45 if m.metallic > 0.25 else 0.0
		_vc[k] = v
	return _vc[k]

func _shader(t: int, cull: bool) -> Shader:
	var k := t * 2 + int(cull)
	if not _shaders.has(k):
		var s := Shader.new()
		s.code = """shader_type spatial;
render_mode %s;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 sc = vec3(1.0);
uniform vec3 of = vec3(0.0);
uniform float rough = 0.8;
uniform float metal = 0.0;
uniform float spec = 0.5;
uniform bool world = true;
void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (world) {
		p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		n = MODEL_NORMAL_MATRIX * NORMAL;
	}
	vec3 a = abs(n);
	p = (p * sc + of) * vec3(1.0, -1.0, 1.0);
	if (a.y > a.x && a.y > a.z) { UV = p.xz; }
	else if (a.x > a.z) { UV = p.zy * vec2(-1.0, 1.0); }
	else { UV = p.xy; }
}
void fragment() {
	vec4 c = texture(tex, UV) * tint;
	ALBEDO = c.rgb;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	%s
}""" % ["cull_disabled" if cull else "cull_back", ["", "ALPHA = c.a;", "ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.5;"][t]]
		_shaders[k] = s
	return _shaders[k]

## levná náhrada texturovaného materiálu (ostatní vrátí beze změny)
func conv(m: Material) -> Material:
	if not (m is StandardMaterial3D) or m.albedo_texture == null or not m.uv1_triplanar:
		return m
	if not _conv.has(m):
		var t := 0
		if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			t = 1
		elif m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			t = 2
		var s := ShaderMaterial.new()
		s.shader = _shader(t, m.cull_mode == BaseMaterial3D.CULL_DISABLED)
		_conv[m] = s
		sync(m)
	return _conv[m]

## přenese barvu a texturu z původního materiálu (přelakování výtahu)
func sync(m: StandardMaterial3D) -> void:
	if not _conv.has(m):
		return
	var s: ShaderMaterial = _conv[m]
	s.set_shader_parameter("tex", m.albedo_texture)
	s.set_shader_parameter("tint", m.albedo_color)
	s.set_shader_parameter("sc", m.uv1_scale)
	s.set_shader_parameter("of", m.uv1_offset)
	s.set_shader_parameter("rough", m.roughness)
	s.set_shader_parameter("metal", m.metallic)
	s.set_shader_parameter("spec", m.metallic_specular)
	s.set_shader_parameter("world", m.uv1_world_triplanar)

func _colored(mesh: Mesh, surf: int, col: Color) -> ArrayMesh:
	var arr := mesh.surface_get_arrays(surf)
	var pc := PackedColorArray()
	pc.resize(arr[Mesh.ARRAY_VERTEX].size())
	pc.fill(col)
	arr[Mesh.ARRAY_COLOR] = pc
	arr[Mesh.ARRAY_TANGENT] = null
	arr[Mesh.ARRAY_TEX_UV] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

## z {materiál: SurfaceTool} udělá síť s co nejméně povrchy
func compact(st: Dictionary) -> ArrayMesh:
	var out := {}
	var am := ArrayMesh.new()
	for m in st:
		var one: ArrayMesh = st[m].commit()
		if plain(m):
			var v := vc(m)
			if not out.has(v):
				out[v] = SurfaceTool.new()
			out[v].append_from(_colored(one, 0, m.albedo_color), 0, Transform3D.IDENTITY)
		else:
			out[m] = SurfaceTool.new()
			out[m].append_from(one, 0, Transform3D.IDENTITY)
	for m in out:
		out[m].commit(am)
		am.surface_set_material(am.get_surface_count() - 1, conv(m))
	return am

# ------------------------------------------------------------ rozdělení do buněk
func _cell(k: Vector4i) -> Dictionary:
	if not cells.has(k):
		cells[k] = {"items": [], "lights": [], "batch": [], "on": false}
	return cells[k]

func _key(p: Vector3, size: Vector3, facade: bool) -> Vector4i:
	var H: float = M.H
	var G: float = M.GROUND * H
	var f := floori((p.y + 0.15) / H)
	var last: int = M.SECTIONS - 1
	var s := clampi(roundi(p.x / 14.0), 0, last)
	if size.x > 20 or p.x < -7.3 or p.x > last * 14 + 7.3 or p.z > 12.75 or (p.z < -1.45 and f < M.N):
		return Vector4i(0, 0, WORLD, 0)
	if not facade and p.z < -1.2 and p.z - size.z / 2 < -1.32 and f >= M.GROUND and f < M.N and size.x < 1.6 and size.x > 0.0:
		return Vector4i(s, f, BACK, 0)
	if facade or (p.z > 12.3 and f < M.N and p.y > G - 0.5) or absf(p.x + 7.0) > last * 14 + 14.03 or (p.z < -1.34 and f < M.N):
		return Vector4i(s, 0, EXT, 0)
	if size.y > 6.0:
		return Vector4i(s, 0, TALL, 0)
	# společná zeď dvou vchodů: patří oběma (vchod 10+i = mezi i a i+1)
	var wall := roundi((p.x - 7.0) / 14.0)
	var shared := absf(p.x - 7.0 - wall * 14.0) < 0.2 and wall >= 0 and wall < last
	if shared:
		s = 10 + wall
	if p.z > 9.02 and f >= M.GROUND and f < M.N:
		var lx: float = p.x - s * 14.0
		if shared or size.x > 5.0 or absf(absf(lx) - 2.33) < 0.03 or absf(lx) > 6.9:
			return Vector4i(s, f, SHELL, 0)
		return Vector4i(s, f, clampi(roundi(lx / 4.67), -1, 1) + 2, 0)
	return Vector4i(s, f, HALL, 0)

func _walk(n: Node, tall: int, root: Node, body: Node, fixed: bool) -> void:
	for c in n.get_children():
		if c == M.player or c is CanvasLayer:
			continue
		var t := tall
		if t < 0 and c is AnimatableBody3D:
			t = clampi(roundi(c.global_position.x / 14.0), 0, M.SECTIONS - 1)
		if c in through:
			t = 0
		if c is Area3D:
			c.monitoring = false       # tlačítka jen čekají na paprsek hráče
		if c is OmniLight3D:
			var lk := Vector4i(t, 0, TALL, 0) if t >= 0 else _key(c.global_position, Vector3.ZERO, false)
			_cell(lk).lights.append(c)
		elif c is GeometryInstance3D and not c is CPUParticles3D:
			var bb: AABB = c.global_transform * c.get_aabb()
			var mo: Material = c.material_override
			var k := Vector4i(t, 0, TALL, 0) if t >= 0 else _key(bb.get_center(), bb.size, mo == M.m_facade)
			var can: bool = c is MeshInstance3D and fixed and t < 0 and c.is_visible_in_tree() and not c in keep and (c.mesh is BoxMesh and mo != null or (k.z == EXT and mo == null and c.mesh is ArrayMesh))
			if c is MeshInstance3D and mo != null:
				c.set_meta("cheap", true)
				c.material_override = conv(mo)
			if can:
				if not merged.has(k):
					merged[k] = []
				merged[k].append([c, mo])
				owner_of[c] = k
				c.layers = 0
			else:
				_cell(k).items.append(c)
				c.layers = 0
		var is_root: bool = c in roots
		var ok_body: bool = c is StaticBody3D and not c is AnimatableBody3D and n in roots and not c in keep and not c.has_meta("act")
		_walk(c, t, root, c, is_root or ok_body)

var keep := []
var roots := []
var through := []     # lana a závaží jezdí celou šachtou

func build() -> void:
	roots = [M]
	keep = [M.rope_cab, M.rope_cw, M.counterweight, M.wheel, M.control_box] + M.busy_lamps + M.stations + M.motor_nodes
	through = [M.rope_cab, M.rope_cw, M.counterweight]
	for c in M.get_children():
		if c.get_script() == null and c.get_class() == "Node3D" and c.has_meta("section"):
			roots.append(c)
	for l in M.lifts:
		roots.append(l)
		keep += l.lamps
	_walk(M, -1, M, null, true)
	for k in merged:
		_batch(k)
	# tmavé pozadí za okny při pohledu zvenku
	var G: float = M.GROUND * M.H
	for s in M.SECTIONS:
		var bd := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(14, M.N * M.H - G, 0.02)
		bd.mesh = bm
		bd.material_override = M.D.c(Color(0.13, 0.11, 0.09), 1.0)
		bd.position = Vector3(s * 14, (M.N * M.H + G) / 2, 9.1)
		bd.visible = false
		M.add_child(bd)
		backdrop.append(bd)
	for i in M.flat_doors.size():
		var pv: Node3D = M.flat_doors[i][0]
		var p := pv.global_position
		if absf(p.z - 8.95) < 0.05 and p.y > G - 0.1:
			var s := clampi(roundi(p.x / 14.0), 0, M.SECTIONS - 1)
			door_cells.append([i, s, roundi(p.y / M.H), clampi(roundi((p.x + 0.45 - s * 14.0) / 4.67), -1, 1) + 2, 0])

func _batch(k: Vector4i) -> void:
	var st := {}
	for it in merged[k]:
		var mi: MeshInstance3D = it[0]
		var mo: Material = it[1]
		if mi.mesh is BoxMesh:
			var xf := mi.global_transform * Transform3D(Basis.from_scale(mi.mesh.size), Vector3.ZERO)
			var pl := plain(mo)
			var m: Material = vc(mo) if pl else conv(mo)
			var bk: Color = mo.albedo_color if pl else Color.WHITE
			if not _boxes.has(bk):
				_boxes[bk] = _colored(BoxMesh.new(), 0, bk)
			if not st.has(m):
				st[m] = SurfaceTool.new()
			st[m].append_from(_boxes[bk], 0, xf)
		else:
			for i in mi.mesh.get_surface_count():
				var m: Material = mi.mesh.surface_get_material(i)
				if not st.has(m):
					st[m] = SurfaceTool.new()
				st[m].append_from(mi.mesh, i, mi.global_transform)
	var am := ArrayMesh.new()
	for m in st:
		st[m].commit(am)
		am.surface_set_material(am.get_surface_count() - 1, m)
	var b := MeshInstance3D.new()
	b.mesh = am
	b.visible = false
	b.add_to_group("batch")
	M.add_child(b)
	_cell(k).batch.append(b)

## předmět se bude měnit (hoří) – jeho buňka se přestane kreslit slitá
func release(mi: MeshInstance3D) -> void:
	if not owner_of.has(mi):
		return
	var k: Vector4i = owner_of[mi]
	var c: Dictionary = cells[k]
	for b in c.batch:
		b.queue_free()
	c.batch.clear()
	for it in merged[k]:
		owner_of.erase(it[0])
		if is_instance_valid(it[0]):
			it[0].layers = 1 if c.on else 0
			c.items.append(it[0])
	merged.erase(k)

# ------------------------------------------------------------ co je právě vidět
func _set_on(c: Dictionary, on: bool) -> void:
	if c.on == on:
		return
	c.on = on
	var gone := false
	for i in c.items:
		if is_instance_valid(i):
			i.layers = 1 if on else 0
		else:
			gone = true
	if gone:
		c.items = c.items.filter(func(x): return is_instance_valid(x))
	for b in c.batch:
		b.visible = on
	for l in c.lights:
		if is_instance_valid(l):
			l.visible = on

func update(force := false) -> void:
	var cam := M.get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	var H: float = M.H
	var last: int = M.SECTIONS - 1
	var f := floori(p.y / H)
	var roof: bool = p.y > (M.N + 1) * H - 1.2
	var inside: bool = not roof and p.x > -7.0 and p.x < last * 14 + 7.0 and p.z < 12.5 and (p.z > -1.3 or (f >= M.N and p.z > -3.0))
	var s := clampi(roundi(p.x / 14.0), 0, last)
	var lx := p.x - s * 14.0
	var entr := clampi(roundi((p.x - 5.3) / 14.0), 0, last)       # nejbližší vchod
	var in_flat := clampi(roundi(lx / 4.67), -1, 1) + 2 if (inside and p.z > 8.8 and f >= M.GROUND and f < M.N) else 0
	# otevřené dveře bytů v mém patře (po zavření ještě chvíli, než dojedou)
	var now := Time.get_ticks_msec()
	var flats := [in_flat] if in_flat > 0 else []
	if inside and f >= M.GROUND and f < M.N:
		for d in door_cells:
			if d[1] == s and d[2] == f:
				var fd: Array = M.flat_doors[d[0]]
				if fd[1] or fd[0].get_child_count() == 0:
					d[4] = now + 900
				if d[4] > now and not d[3] in flats:
					flats.append(d[3])
	flats.sort()
	var view := [f, s, inside, roof, flats, p.z < 0, 0 if inside else entr]
	if view == last_view and not force:
		return
	last_view = view
	var under: bool = inside and f < M.GROUND
	var ground: bool = inside and f == M.GROUND
	for k in cells:
		var on := false
		var near: bool = k.x == s or (k.x >= 10 and (k.x - 10 == s or k.x - 9 == s))
		if inside:
			match k.z:
				HALL, BACK:
					on = absi(k.y - f) <= 1 and near
					if under and k.y == f:
						on = true                     # sklepem je vidět skrz otevřené průchody
				SHELL:
					on = near and k.y == f and flats.size() > 0
				EXT:
					on = near and (flats.size() > 0 or ground or f >= M.N)
				WORLD:
					on = flats.size() > 0 or ground or f >= M.N
				TALL:
					on = near or under
				_:
					on = k.x == s and k.y == f and k.z in flats
		else:
			match k.z:
				EXT, WORLD:
					on = true
				HALL:
					on = k.y >= M.N if roof else (k.y == M.GROUND and k.x == entr and p.z < 0)
				BACK:
					on = p.z < 0
				TALL:
					on = k.x == entr and p.z < 0 and not roof
		_set_on(cells[k], on)
	for b in backdrop:
		b.visible = not inside
