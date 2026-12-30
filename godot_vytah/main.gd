extends Node3D
## Starý československý výtah Transporta TOV 250 v paneláku – celý svět se staví z kódu.

const N := 14         # podlaží s výtahem: interně 0..13 = -2..11, nad nimi strojovna
const GROUND := 2     # interní index přízemí
const H := 3.0        # výška podlaží
var SPEED := 1.0      # m/s (moderní motor jezdí rychleji)

var cabin: AnimatableBody3D
var target := 0
var moving := false
var stuck := false
var break_at := -1.0
var doors: Array = []
var door_open: Array = []
var indicators: Array = []
var busy_lamps: Array = []
var cab_btns: Array = []
var cab_lamp: MeshInstance3D
var gate_open := false
var gate_mesh: MeshInstance3D
var gate_shape: CollisionShape3D
var gate_area: Area3D
var gate_area_box: BoxShape3D
var bulb: OmniLight3D
var counterweight: Node3D
var rope_cab: MeshInstance3D
var rope_cw: MeshInstance3D
var wheel: Node3D
var player
var hint: Label
var msg: Label
var status: Label
var msg_time := 0.0
var sfx := {}
var oneshot: AudioStreamPlayer
var motor: AudioStreamPlayer3D

# stav výtahu
var health := 100.0
var fires: Array = []        # [{node, floor, t}]
var ext_charge := 0
var burn_by_floor := {}      # patro -> [MeshInstance3D]
var has_ext := false
var repairing := false
var has_axe := false
var has_lighter := false
var door_glass: Array = []     # sklo dveří v každém patře (dá se rozbít)
var style := 0
const STYLES := [
	["Původní hnědá", Color(0.55, 0.33, 0.14), Color(0.4, 0.24, 0.13)],
	["Krémová Transporta", Color(0.86, 0.8, 0.56), Color(0.35, 0.34, 0.3)],
	["Šedá modernizace", Color(0.6, 0.62, 0.64), Color(0.3, 0.3, 0.32)],
	["Zelená jako sokl", Color(0.3, 0.45, 0.35), Color(0.2, 0.3, 0.22)],
	["Červená retro", Color(0.6, 0.15, 0.1), Color(0.35, 0.1, 0.08)],
]
var reset_rect := Rect2()

# --- díly výtahu podle modelu: Transporta TOV 250 / Helgos (modernizovaná Transporta) / KONE; 1 = demontováno
const OLD := 0      # Transporta TOV 250 (1974)
const GONE := 1
const NEW := 2      # Helgos
const KONE := 3     # KONE – automatické posuvné dveře
const MODELS := {0: "Transporta TOV 250", 2: "Helgos", 3: "KONE"}
const MODEL_COLOR := {0: Color(0.55, 0.33, 0.14), 2: Color(0.2, 0.55, 0.3), 3: Color(0.1, 0.3, 0.75)}
const KIND_LABEL := {"door": "šachetní dveře", "gate": "dveře kabiny", "panel": "panel kabiny", "light": "osvětlení kabiny",
	"motor": "motor", "control": "řízení", "ind": "přivolávač + ukazatel"}
var call_btns: Array = []
var kone_doors: Array = []      # [Node3D s dvěma křídly, [levé, pravé]]
var cab_kone: Array = []        # [[mesh, shape], [mesh, shape]]
var cab_kone_open := false
var stop_times: Array = []
var falling := false
var fall_v := 0.0
var crashed := false
var fall_from := 0.0
var escape_glass: MeshInstance3D
var m_kone: StandardMaterial3D
var m_kone_dark: StandardMaterial3D
var parts := {}             # klíč -> stav
var parts_prev := {}        # co bylo před demontáží
var has_wrench := false
var motor_nodes: Array = []
var light_panel: MeshInstance3D
var control_box: Area3D
var curtain: Node3D
const PART_NAMES := {
	"gate": ["shrnovací mříž", "světelná závora"],
	"panel": ["panel s černými tlačítky", "dotykový panel s LED"],
	"light": ["žárovka", "LED svítidlo"],
	"motor": ["motor s převodovkou", "bezpřevodový motor s měničem"],
	"control": ["reléový rozvaděč", "mikroprocesorové řízení"],
	"ind": ["červené ukazatele", "LCD displeje"],
}

var m_wall: StandardMaterial3D
var m_facade: StandardMaterial3D
var m_wall_low: StandardMaterial3D
var m_floor: StandardMaterial3D
var m_mesh: StandardMaterial3D
var m_frame: StandardMaterial3D
var m_btn: StandardMaterial3D
var m_btn_black: StandardMaterial3D
var m_btn_lit: StandardMaterial3D
var m_lamp_off: StandardMaterial3D
var m_lamp_on: StandardMaterial3D
var m_wood: StandardMaterial3D
var m_glass: StandardMaterial3D
var m_grey: StandardMaterial3D
var m_stairs: StandardMaterial3D
var m_ceil: StandardMaterial3D      # vápenný strop
var m_conc: StandardMaterial3D      # beton (sklepy, střecha)
var m_roof: StandardMaterial3D
var m_line: StandardMaterial3D      # linka nad soklem
var m_rail: StandardMaterial3D      # lak zábradlí
var m_hand: StandardMaterial3D      # dřevěná madla
var m_brass: StandardMaterial3D
var m_park: StandardMaterial3D
var m_tile: StandardMaterial3D
var m_brush: StandardMaterial3D      # kartáčovaný nerez
var m_brick: StandardMaterial3D
var old_leaf: Array = []             # dveře: [Transporta, Helgos] po patrech
var stations: Array = []             # přivolávač Helgos po patrech
var cab_walls: Array = []
var cab_trims := {}                  # model -> [obložení, panel]
var cab_plate: Label3D
var cab_fix: Array = []              # pevné čelo kabiny KONE
var m_papers: Array = []
var F                                # fast.gd – zrychlené kreslení
var D                                # detail.gd – stavebnice detailů

# ---------------------------------------------------------------- build
var P: Node3D               # kam se právě staví (dům A = self, dům B = posunutý uzel)
var bnode: Node3D
const SECTIONS := 4
const LETTERS := ["A", "B", "C", "D"]
var lifts: Array = []
var XMAS := false   # vánoční výzdoba a sníh; vypnuto natrvalo, true = zapnout
var xmas_lights: Array = []
var xmas_star: Node3D
const HOME := 13            # náš startovní byt: 11. patro, vchod A, byt uprostřed
var clad: Array = []        # plechové opláštění šachty A po patrech (KONE)

func _ready() -> void:
	randomize()
	P = self
	F = load("res://fast.gd").new(self)
	D = load("res://detail.gd").new(self)
	_materials()
	_env()
	_sounds()
	sb(Vector3(14, 0.2, 14), Vector3(0, -0.1, 3), m_conc)
	for f in N + 1:
		_floor(f)
	_stairs()
	_roof()
	_home()
	for i in range(1, SECTIONS):
		_section(i)
	_outside()
	_shaft()
	_machine_room()
	_axe()
	_wrench()
	_store()
	for k in ["gate", "panel", "light", "motor", "control"]:
		parts[k] = OLD
	for f in N:
		parts["door:%d" % f] = OLD
		parts["ind:%d" % f] = OLD
	_cabin()
	_ui()
	player = CharacterBody3D.new()
	player.set_script(load("res://player.gd"))
	add_child(player)
	player.position = Vector3(-0.3, HOME * H + 0.05, 10.4)
	player.rotation.y = PI
	cabin.position.y = HOME * H
	target = HOME
	if XMAS:
		_xmas()
	_index_burnables()
	F.build()
	_quality()
	player.interacted.connect(_on_act)
	player.tool_used.connect(_on_tool)
	player.ray.collision_mask = 1 | 4
	if OS.has_feature("mobile"):
		_touch_ui()
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(_tick)
	add_child(t)
	say("Jsi doma – náš byt v 11. patře (vchod A). Na stěně nad postelí máš klíč, sekeru, zapalovač i hasičák, na stole plán domu. Výtah stojí u nás v patře.", 7)

func _materials() -> void:
	m_wall = D.tex("omitka", Color(0.93, 0.89, 0.76), 2.5)
	m_wall_low = D.tex("sokl", Color(0.42, 0.58, 0.49), 2.0, true, 0.35)       # olejový sokl
	m_line = D.c(Color(0.20, 0.30, 0.25), 0.4)
	m_ceil = D.tex("omitka", Color(0.97, 0.96, 0.92), 3.0)
	m_floor = D.tex("teraco", Color(0.95, 0.93, 0.90), 1.2, true, 0.45)
	m_conc = D.tex("beton", Color(0.95, 0.94, 0.92), 2.4)
	m_roof = D.tex("beton", Color(0.45, 0.45, 0.46), 3.0)
	m_facade = D.tex("brizolit", Color(1, 1, 1), 3.0, true, 0.95, true)
	m_facade.uv1_scale = Vector3(3.0 / 14.0, 1.0 / 3.0, 3.0 / 14.0)     # panel 4,67 × 3 m – spáry sedí na byty a patra
	m_facade.uv1_offset = Vector3(0.5, 0, 0.5)
	m_frame = D.tex("lak", Color(0.62, 0.38, 0.17), 1.1, false, 0.42)       # hnědý lak
	m_rail = D.c(Color(0.24, 0.33, 0.29), 0.45, 0.2)
	m_hand = D.tex("drevo", Color(0.50, 0.29, 0.15), 0.8, false, 0.4)
	m_brass = D.c(Color(0.72, 0.56, 0.28), 0.35, 0.6)
	m_park = D.tex("parkety", Color(0.95, 0.92, 0.88), 1.4, true, 0.4)
	m_tile = D.tex("kachle", Color(0.96, 0.95, 0.90), 0.9, false, 0.2)
	m_brush = D.tex("nerez", Color(0.95, 0.96, 0.98), 0.6, false, 0.32)
	m_brush.metallic = 0.45
	m_brick = D.tex("cihla", Color(0.95, 0.93, 0.90), 3.0, true, 0.95, true)
	for wc in WALLPAPERS:
		m_papers.append(D.tex("tapeta", wc.lightened(0.25), 1.0))
	m_door_wood = D.tex("drevo", Color(0.62, 0.40, 0.23), 0.9, false, 0.45)
	m_window = mat(Color(0.95, 0.92, 0.75), true)
	m_winglass = mat(Color(0.75, 0.88, 1.0, 0.18))
	m_winglass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_winglass.roughness = 0.05
	m_btn = mat(Color(0.75, 0.75, 0.72))
	m_btn.metallic = 0.6
	m_btn_black = mat(Color(0.08, 0.08, 0.08))
	m_btn_black.roughness = 0.3
	m_btn_lit = mat(Color(1, 0.55, 0.15), true)
	m_lamp_off = mat(Color(0.3, 0.05, 0.05))
	m_lamp_on = mat(Color(1, 0.1, 0.05), true)
	m_lamp_on.emission_energy_multiplier = 3
	m_wood = D.tex("drevo", Color(0.80, 0.60, 0.40), 0.9, false, 0.5)
	m_grey = mat(Color(0.5, 0.52, 0.5))
	m_grey.metallic = 0.4
	m_stairs = D.tex("teraco", Color(0.82, 0.80, 0.78), 1.2, true, 0.5)
	_modern_mats()
	# pletivo šachty – rezavě hnědé
	m_mesh = _grid_mat(Color(0, 0, 0, 0), Color(0.4, 0.24, 0.13), 3, 12, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
	m_mesh.metallic = 0.4
	# staré drátěné sklo – mléčné s jemnou drátěnou mřížkou
	m_glass = _grid_mat(Color(0.82, 0.86, 0.84, 0.55), Color(0.35, 0.35, 0.33, 0.8), 1, 40, BaseMaterial3D.TRANSPARENCY_ALPHA)
	m_glass.roughness = 0.15
	m_glass.metallic_specular = 0.8

## retro textura: zrnitý povrch (teraco/břízolit), volitelně spáry panelů
func _noise_mat(base: Color, sc: float, n: int, seams: float) -> StandardMaterial3D:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = n + int(seams)
	for x in n:
		for y in n:
			var c := base.darkened(rng.randf_range(-0.08, 0.12))
			if rng.randf() < 0.06:
				c = [Color(0.9, 0.88, 0.8), Color(0.3, 0.28, 0.25), Color(0.6, 0.4, 0.3)][rng.randi() % 3]
			if seams > 0 and (x < 2 or y < 2):
				c = base.darkened(0.45)
			if seams > 0 and y >= n - 6 and x % 8 < 1:
				c = base.darkened(0.25)   # stékající šmouhy pod spárou
			img.set_pixel(x, y, c)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(sc, sc, sc)
	m.roughness = 0.95
	return m

func _grid_mat(bg: Color, line: Color, w: int, sc: float, tr) -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	for i in 32:
		for t in w:
			img.set_pixel(i, t, line)
			img.set_pixel(t, i, line)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = tr
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(sc, sc, sc)
	return m

func _env() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.5, 0.85)
	sm.sky_horizon_color = Color(0.75, 0.82, 0.9)
	sm.ground_horizon_color = Color(0.6, 0.65, 0.6)
	sm.ground_bottom_color = Color(0.25, 0.3, 0.22)
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.60, 0.58)
	e.ambient_light_energy = 0.75
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 1.6
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 200, 0)
	sun.light_energy = 0.5
	sun.light_color = Color(1, 0.95, 0.85)
	add_child(sun)
	we.environment = e
	add_child(we)

# schodiště: rameno k vede z patra k do k+1; sudá ramena v pruhu A (stoupá k -z), lichá v pruhu B (k +z)
const ST_A := [-6.6, -5.4]
const ST_B := [-5.4, -4.2]
const ST_Z := [3.3, 7.5]

func fl(f: int) -> String:
	return str(f - GROUND)

func _strip(k: int) -> Array:
	return ST_A if k % 2 == 0 else ST_B

func _floor(f: int) -> void:
	var y := f * H
	var top := f == N
	_slab(f)
	_floor_rest(f)

## podlaha patra f s otvorem pro schodiště, zábradlím a místem pro šachtu (staví do P)
func _slab(f: int) -> void:
	var y := f * H
	if f > 0:
		var hx: Array = _strip(f - 1)
		var zc := (0.8 + 8.95) / 2
		var w: float = hx[1] - hx[0]
		var cx: float = (hx[0] + hx[1]) / 2
		_plate(f, Vector3(hx[0] + 7, 0.2, 8.15), Vector3((-7 + hx[0]) / 2, y - 0.1, zc))
		_plate(f, Vector3(7 - hx[1], 0.2, 8.15), Vector3((hx[1] + 7) / 2, y - 0.1, zc))
		_plate(f, Vector3(w, 0.2, ST_Z[0] - 0.8), Vector3(cx, y - 0.1, (0.8 + ST_Z[0]) / 2))
		_plate(f, Vector3(w, 0.2, 8.95 - ST_Z[1]), Vector3(cx, y - 0.1, (ST_Z[1] + 8.95) / 2))
		# zábradlí kolem otvoru
		D.rail_at(Vector3(0.05, 1.0, ST_Z[1] - ST_Z[0]), Vector3(hx[0], y + 0.5, 5.4))
		D.rail_at(Vector3(0.05, 1.0, ST_Z[1] - ST_Z[0]), Vector3(hx[1], y + 0.5, 5.4))
		var ez: float = ST_Z[1] if (f - 1) % 2 == 0 else ST_Z[0]
		D.rail_at(Vector3(w, 1.0, 0.05), Vector3(cx, y + 0.5, ez))
		for s in [-1, 1]:
			_plate(f, Vector3(6.15, 0.2, 2.1), Vector3(s * 3.925, y - 0.1, -0.25))

## stropní deska: nahoře podlaha podle patra, zespodu omítnutý (ve sklepě betonový) strop
func _plate(f: int, size: Vector3, pos: Vector3) -> void:
	sb(size, pos, m_roof if f > N else (m_conc if f < GROUND else m_floor))
	deco(Vector3(size.x, 0.008, size.z), pos - Vector3(0, 0.104, 0), m_conc if f <= GROUND else m_ceil)

## zadní stěna chodby; v přízemí s vchodem (dveře + prosklená část)
func _back_wall(f: int, entrance_name: String) -> void:
	var y := f * H
	if f < GROUND:
		sb(Vector3(14, H, 0.1), Vector3(0, y + H / 2, -1.3), m_brick)
		return
	if f != GROUND:
		sb(Vector3(14, 1.5, 0.1), Vector3(0, y + 0.75, -1.3), m_wall_low)
		sb(Vector3(14, 1.5, 0.1), Vector3(0, y + 2.25, -1.3), m_wall)
		deco(Vector3(14, H, 0.02), Vector3(0, y + H / 2, -1.36), m_facade)
		return
	deco(Vector3(11.5, H, 0.02), Vector3(-1.25, y + H / 2, -1.36), m_facade)
	deco(Vector3(0.98, H, 0.02), Vector3(6.51, y + H / 2, -1.36), m_facade)
	# vchod mezi x 4.6 a 6.0
	sb(Vector3(11.6, 1.5, 0.1), Vector3(-1.2, y + 0.75, -1.3), m_wall_low)
	sb(Vector3(11.6, 1.5, 0.1), Vector3(-1.2, y + 2.25, -1.3), m_wall)
	sb(Vector3(1.0, H, 0.1), Vector3(6.5, y + H / 2, -1.3), m_wall)
	sb(Vector3(1.4, H - 2.2, 0.1), Vector3(5.3, y + 2.2 + (H - 2.2) / 2, -1.3), m_wall)
	sb(Vector3(0.5, 2.2, 0.03), Vector3(5.75, y + 1.1, -1.3), m_glass)       # pevné drátěné sklo
	deco(Vector3(0.06, 2.2, 0.12), Vector3(5.5, y + 1.1, -1.3), m_frame)
	var pv := Node3D.new()
	pv.position = Vector3(4.6, y, -1.3)
	P.add_child(pv)
	var d := StaticBody3D.new()
	pv.add_child(d)
	shape(d, Vector3(0.9, 2.15, 0.05), Vector3(0.45, 1.075, 0))
	part(d, Vector3(0.9, 0.12, 0.06), Vector3(0.45, 0.06, 0), m_frame, false)
	part(d, Vector3(0.9, 0.1, 0.06), Vector3(0.45, 2.1, 0), m_frame, false)
	part(d, Vector3(0.08, 2.15, 0.06), Vector3(0.04, 1.075, 0), m_frame, false)
	part(d, Vector3(0.08, 2.15, 0.06), Vector3(0.86, 1.075, 0), m_frame, false)
	part(d, Vector3(0.74, 1.95, 0.02), Vector3(0.45, 1.1, 0), m_glass, false)
	part(d, Vector3(0.6, 0.04, 0.12), Vector3(0.45, 1.0, 0), m_btn, false)   # madlo
	d.set_meta("act", ["fdoor", flat_doors.size()])
	part(d, Vector3(0.04, 0.05, 0.14), Vector3(0.18, 1.0, 0), m_btn, false)
	part(d, Vector3(0.04, 0.05, 0.14), Vector3(0.72, 1.0, 0), m_btn, false)
	d.set_meta("hint", "Vchodové dveře – " + entrance_name)
	flat_doors.append([pv, false])
	# zvenku: cedule, stříška, osvětlení, schody dolů na chodník
	var sign := lbl(entrance_name + "\nč. p. 1974", Vector3(5.3, y + 2.6, -1.37), 0.004, Color.WHITE)
	sign.rotation.y = PI
	P.add_child(sign)
	deco(Vector3(0.9, 0.35, 0.02), Vector3(5.3, y + 2.6, -1.36), mat(Color(0.15, 0.25, 0.5)))
	sb(Vector3(2.4, 0.12, 1.6), Vector3(5.3, y + 2.95, -2.1), m_conc)
	D.put(D.lamp(), Vector3(5.3, y + 2.89, -2.2))
	for sx in [4.2, 6.4]:
		deco(Vector3(0.06, 2.95, 0.06), Vector3(sx, y + 1.44, -2.55), m_rail)       # sloupky stříšky
	sb(Vector3(2.4, 0.2, 1.3), Vector3(5.3, y - 0.1, -1.95), m_stairs)           # podesta
	for i in 3:
		deco(Vector3(2.4, 0.2, 0.3), Vector3(5.3, y - 0.3 - i * 0.2, -2.75 - i * 0.3), m_stairs)
	var r := StaticBody3D.new()
	r.position = Vector3(5.3, y - 0.36, -3.05)
	r.rotation.x = -atan2(0.6, 0.9)
	P.add_child(r)
	shape(r, Vector3(2.4, 0.1, 1.1), Vector3.ZERO)
	for sx in [4.1, 6.5]:
		D.rail_at(Vector3(0.05, 1.0, 1.3), Vector3(sx, y + 0.5, -1.95))      # zábradlí podesty

func _hall_light(l: OmniLight3D, y: float) -> void:
	l.position = Vector3(1.0, y + 2.1, 3.8)
	l.light_color = Color(1, 0.88, 0.70)
	l.omni_range = 10
	l.omni_attenuation = 0.8
	l.light_energy = 1.0
	_fade(l, 40)

## světla daleko od hráče se vypínají (výkon na telefonu)
func _fade(l: OmniLight3D, dist: float) -> void:
	l.distance_fade_enabled = true
	l.distance_fade_begin = dist
	l.distance_fade_length = 6

func _pipes(y: float) -> void:
	D.put(D.mains(), Vector3(0, y, 0))

func _floor_rest(f: int) -> void:
	var y := f * H
	var top := f == N
	# stěny chodby
	for s in [-1, 1]:
		if s == 1 and f < GROUND:
			# společné podzemí: průchod do vchodu B
			sb(Vector3(0.1, H, 2.65), Vector3(7, y + H / 2, -0.025), m_brick)
			sb(Vector3(0.1, H, 6.45), Vector3(7, y + H / 2, 5.725), m_brick)
			sb(Vector3(0.1, H - 2.1, 1.2), Vector3(7, y + 2.1 + (H - 2.1) / 2, 1.9), m_brick)
			D.put(D.fire_door(), Vector3(7, y, 1.9), 0, 45)
			add_child(lbl("◄ VCHOD A   |   VCHOD B, C, D ►", Vector3(6.94, y + 2.24, 1.9), 0.0026, Color(0.15, 0.15, 0.15)))
			get_child(get_child_count() - 1).rotation.y = -PI / 2
		else:
			sb(Vector3(0.1, H, 10.3), Vector3(s * 7, y + H / 2, 3.8), m_brick if f < GROUND else m_wall)
		if top:
			sb(Vector3(4, H, 0.1), Vector3(s * 5, y + H / 2, -1.3), m_wall)
	if not top:
		_back_wall(f, "VCHOD A")
	if f >= GROUND:
		_flats(f, top)
	else:
		sb(Vector3(14, H, 0.1), Vector3(0, y + H / 2, 8.95), m_brick)
	D.hall(f, y, true, top, f < GROUND)
	if f < GROUND:
		_pipes(y)
	if f == 0:
		_cellar(y)
		_utilities(y)
	elif f == 1:
		_cellar(y, 25)
	add_child(lbl("STROJOVNA" if top else (fl(f) + ". PP – SKLEP, HUP, HUV" if f == 0 else (fl(f) + ". PP – SKLEPY" if f == 1 else fl(f) + ". NP")), Vector3(-2.5, y + 2.3, -1.24), 0.008, Color(0.2, 0.2, 0.2)))
	var l := OmniLight3D.new()
	_hall_light(l, y)
	add_child(l)
	if top:
		return
	# čelo šachty: vlevo pletivo, vpravo hnědý plech s ovládáním, nahoře pletivo
	sb(Vector3(0.38, H, 0.04), Vector3(-0.6, y + H / 2, 0.78), m_mesh)
	sb(Vector3(0.38, H, 0.04), Vector3(0.6, y + H / 2, 0.78), m_frame)
	sb(Vector3(0.82, H - 2.1, 0.04), Vector3(0, y + 2.1 + (H - 2.1) / 2, 0.78), m_mesh)
	sb(Vector3(0.9, 0.08, 0.08), Vector3(0, y + 2.13, 0.8), m_frame)
	D.put(D.shaft_front(), Vector3(0, y, 0.78), 0, 60)
	# štítek s tlačítkem a lampičkou „obsazeno“
	sb(Vector3(0.07, 0.24, 0.01), Vector3(0.54, y + 1.3, 0.805), m_btn)
	var lamp: MeshInstance3D = part(self, Vector3(0.03, 0.03, 0.02), Vector3(0.54, y + 1.38, 0.815), m_lamp_off, false)[0]
	busy_lamps.append(lamp)
	call_btns.append(button(self, Vector3(0.54, y + 1.27, 0.815), "", ["call", f], 0.0, "Přivolat výtah", m_btn_black, 0.04))
	call_btns[f].mesh = D.round_button(0.022)
	var hs: MeshInstance3D = D.put(D.helgos_station(), Vector3(0.6, y + 1.32, 0.802), 0, 45)
	hs.visible = false
	stations.append(hs)
	var ind := lbl("0", Vector3(0.66, y + 1.6, 0.815), 0.004, Color(1, 0.1, 0.1))
	add_child(ind)
	indicators.append(ind)
	sb(Vector3(0.16, 0.22, 0.01), Vector3(0.62, y + 1.9, 0.805), mat(Color(0.95, 0.95, 0.92)))
	add_child(lbl("NÁVOD\nk obsluze\nvýtahu", Vector3(0.62, y + 1.9, 0.812), 0.0009, Color.BLACK))
	# šachetní dveře – hnědé, se starým drátěným sklem
	var pivot := Node3D.new()
	pivot.position = Vector3(-0.41, y, 0.8)
	add_child(pivot)
	var d := StaticBody3D.new()
	pivot.add_child(d)
	shape(d, Vector3(0.82, 2.08, 0.05), Vector3(0.41, 1.04, 0))
	var g1: MeshInstance3D = part(d, Vector3(0.66, 0.95, 0.01), Vector3(0.41, 1.55, 0), m_glass, false)[0]
	var g2: MeshInstance3D = part(d, Vector3(0.66, 0.8, 0.01), Vector3(0.41, 0.53, 0), m_glass, false)[0]
	door_glass.append([g1, g2])
	var leaf_old: MeshInstance3D = D.put(D.door_old(false), Vector3.ZERO, 0, 60, d)
	var leaf_new: MeshInstance3D = D.put(D.door_helgos(), Vector3.ZERO, 0, 60, d)
	leaf_new.visible = false
	var extras := Node3D.new()
	d.add_child(extras)
	old_leaf.append([leaf_old, leaf_new, extras])
	for side in [1, -1]:
		part(extras, Vector3(0.24, 0.045, 0.004), Vector3(0.41, 1.0, side * 0.026), D.c(Color(0.95, 0.95, 0.9), 0.4), false)
		var pl := lbl("VÝTAH nosnost 250 kg", Vector3(0.41, 1.0, side * 0.0295), 0.0006, Color.BLACK)
		if side < 0:
			pl.rotation.y = PI
		extras.add_child(pl)
	d.add_child(lbl(fl(f), Vector3(0.6, 1.0, 0.0295), 0.0016, Color(0.12, 0.08, 0.04)))
	var mount := Area3D.new()
	pivot.add_child(mount)
	shape(mount, Vector3(0.82, 2.08, 0.08), Vector3(0.41, 1.04, 0))
	mount.set_meta("act", ["door", f])
	mount.set_meta("hint", "Šachetní dveře")
	d.set_meta("act", ["door", f])
	d.set_meta("hint", "Šachetní dveře")
	doors.append(pivot)
	door_open.append(false)
	# posuvné dveře KONE (schované, dokud se nenamontují)
	if not m_kone:
		m_kone = mat(Color(0.78, 0.8, 0.83))
		m_kone.metallic = 0.8
		m_kone.roughness = 0.25
		m_kone_dark = mat(Color(0.25, 0.27, 0.3))
	var kn := Node3D.new()
	kn.position = Vector3(0, y, 0.8)
	add_child(kn)
	var leaves := []
	for sx in [-1, 1]:
		var lf := StaticBody3D.new()
		lf.position = Vector3(sx * 0.205, 0, 0)
		kn.add_child(lf)
		shape(lf, Vector3(0.41, 2.08, 0.04), Vector3(0, 1.04, 0))
		D.put(D.door_kone(sx), Vector3.ZERO, 0, 60, lf)
		lf.set_meta("act", ["door", f])
		lf.set_meta("hint", "Automatické dveře KONE")
		leaves.append(lf)
	kn.visible = false
	_solid(kn, false)
	kone_doors.append([kn, leaves])
	# evakuační plán a zelené EXIT nad schodištěm
	sb(Vector3(0.9, 0.6, 0.02), Vector3(-3.0, y + 1.5, -1.24), mat(Color(0.97, 0.97, 0.95)))
	add_child(lbl("EVAKUAČNÍ PLÁN – patro %s\n◄◄ ÚNIKOVÁ CESTA: SCHODIŠTĚ ◄◄\nPři požáru výtah NEPOUŽÍVEJ!\n(stará Transporta jede i tak)\nV nouzi: urvi sklo v kabině a prolez" % fl(f), Vector3(-3.0, y + 1.5, -1.225), 0.0012, Color(0.05, 0.4, 0.15)))
	var ex_sign := mat(Color(0.1, 0.8, 0.3), true)
	sb(Vector3(0.5, 0.18, 0.04), Vector3(-5.4, y + 2.6, 3.2), ex_sign)
	for ch in [-5.6, -5.2]:
		deco(Vector3(0.008, 0.13, 0.008), Vector3(ch, y + 2.74, 3.2), m_grey)
	add_child(lbl("EXIT ⇧", Vector3(-5.4, y + 2.6, 3.23), 0.004, Color.WHITE))
	# hasicí přístroj na zdi
	var ex := Area3D.new()
	ex.position = Vector3(-1.4, y + 0.85, -1.13)
	add_child(ex)
	part(ex, Vector3(0.12, 0.03, 0.1), Vector3(0, 0.1, -0.07), m_grey, false)      # držák na zdi
	part(ex, Vector3(0.05, 0.05, 0.05), Vector3(0, 0.3, 0), m_btn_black, false)
	part(ex, Vector3(0.02, 0.02, 0.14), Vector3(0, 0.33, 0.03), m_btn_black, false)
	part(ex, Vector3(0.1, 0.16, 0.004), Vector3(0, 0.02, 0.09), D.c(Color(0.95, 0.94, 0.9)), false)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.09
	cm.bottom_radius = 0.09
	cm.height = 0.55
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat(Color(0.8, 0.05, 0.05))
	ex.add_child(mi)
	shape(ex, Vector3(0.2, 0.55, 0.2), Vector3.ZERO)
	ex.set_meta("act", ["ext"])
	ex.set_meta("hint", "Hasicí přístroj")

func _wrench() -> void:
	var a := Area3D.new()
	a.position = Vector3(3.3, GROUND * H + 1.2, -1.2)
	add_child(a)
	part(a, Vector3(0.5, 0.7, 0.04), Vector3(0, 0, -0.02), mat(Color(0.2, 0.3, 0.55)), false)
	part(a, Vector3(0.05, 0.35, 0.02), Vector3(0, 0.05, 0.01), m_grey, false)
	part(a, Vector3(0.14, 0.06, 0.02), Vector3(0, 0.24, 0.01), m_grey, false)
	shape(a, Vector3(0.5, 0.7, 0.1), Vector3.ZERO)
	a.add_child(lbl("NÁŘADÍ\nrekonstrukce", Vector3(0, -0.25, 0.01), 0.0016, Color.WHITE))
	a.set_meta("act", ["wrench"])
	a.set_meta("hint", "Montážní klíč – rozebírání dílů")

func _axe() -> void:
	var a := Area3D.new()
	a.position = Vector3(2.5, GROUND * H + 1.2, -1.2)
	add_child(a)
	part(a, Vector3(0.05, 0.7, 0.04), Vector3.ZERO, mat(Color(0.45, 0.28, 0.12)), false)
	part(a, Vector3(0.2, 0.12, 0.02), Vector3(0.08, 0.3, 0), m_grey, false)
	part(a, Vector3(0.4, 0.9, 0.02), Vector3(0, 0, -0.03), mat(Color(0.8, 0.1, 0.1)), false)
	shape(a, Vector3(0.4, 0.9, 0.1), Vector3.ZERO)
	a.add_child(lbl("SEKERA", Vector3(0, -0.38, 0.02), 0.002, Color.WHITE))
	a.set_meta("act", ["axe"])
	a.set_meta("hint", "Požární sekera")
	# zapalovač – požár jen na vyžádání
	var z := Area3D.new()
	z.position = Vector3(3.3, GROUND * H + 1.2, -1.2)
	add_child(z)
	part(z, Vector3(0.35, 0.35, 0.03), Vector3(0, 0, -0.03), mat(Color(0.2, 0.2, 0.2)), false)
	part(z, Vector3(0.06, 0.14, 0.03), Vector3(0, 0, 0), mat(Color(0.9, 0.5, 0.1)), false)
	z.add_child(lbl("ZAPALOVAČ\n(simulace požáru)", Vector3(0, -0.28, 0.02), 0.0015, Color(0.1, 0.1, 0.1)))
	shape(z, Vector3(0.35, 0.4, 0.1), Vector3.ZERO)
	z.set_meta("act", ["lighter"])
	z.set_meta("hint", "Zapalovač – zapálit požár")

const SURNAMES := ["Novák", "Svoboda", "Dvořák", "Černý", "Procházka", "Kučera", "Veselý", "Horák", "Němec", "Pokorný", "Marek", "Pospíšil", "Hájek", "Jelínek", "Král", "Růžička", "Beneš", "Fiala"]
var flat_doors: Array = []
var m_door_wood: StandardMaterial3D
var m_window: StandardMaterial3D

func furn(size: Vector3, pos: Vector3, m: Material) -> StaticBody3D:
	var b := sb(size, pos, m)
	b.set_meta("burnable", true)
	return b

const WALLPAPERS := [Color(0.85, 0.78, 0.6), Color(0.7, 0.8, 0.72), Color(0.82, 0.7, 0.62), Color(0.68, 0.74, 0.85), Color(0.9, 0.85, 0.72), Color(0.78, 0.7, 0.8)]
var m_winglass: StandardMaterial3D

func deco(size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	return part(P, size, pos, m, false)[0]

func _flats(f: int, top: bool) -> void:
	var y := f * H
	_modern_mats()
	# podlaha bytů (a strop nejvyššího patra)
	_plate(f, Vector3(14, 0.2, 3.6), Vector3(0, y - 0.1, 10.75))
	if top:
		sb(Vector3(14, H, 0.1), Vector3(0, y + H / 2, 8.95), m_wall)
		return
	var cxs := [-4.67, 0.0, 4.67]
	var edges := [-7.0]
	for c in cxs:
		edges.append(c - 0.5)
		edges.append(c + 0.5)
	edges.append(7.0)
	for i in range(0, edges.size(), 2):
		var a: float = edges[i]
		var b: float = edges[i + 1]
		sb(Vector3(b - a, H, 0.1), Vector3((a + b) / 2, y + H / 2, 8.95), m_wall)
	for c in cxs:
		sb(Vector3(1.0, H - 2.1, 0.1), Vector3(c, y + 2.1 + (H - 2.1) / 2, 8.95), m_wall)
		D.put(D.door_frame(), Vector3(c, y, 8.95), 0, 60)
	# obvodové a dělicí stěny
	for x in [-7.0, 7.0, -2.33, 2.33]:
		sb(Vector3(0.1, H, 3.6), Vector3(x, y + H / 2, 10.75), m_wall)
	# fasáda s opravdovými okny (sklo, rám, výhled ven)
	var wx := [-7.0]
	for c in cxs:
		wx.append(c - 0.9)
		wx.append(c + 0.9)
	wx.append(7.0)
	for i in range(0, wx.size(), 2):
		sb(Vector3(wx[i + 1] - wx[i], H, 0.12), Vector3((wx[i] + wx[i + 1]) / 2, y + H / 2, 12.55), m_facade)
	for c in cxs:
		sb(Vector3(1.8, 0.85, 0.12), Vector3(c, y + 0.425, 12.55), m_facade)
		sb(Vector3(1.8, H - 2.25, 0.12), Vector3(c, y + 2.25 + (H - 2.25) / 2, 12.55), m_facade)
		# barevný pás pod okny – typický retro panelák
		deco(Vector3(1.9, 0.62, 0.03), Vector3(c, y + 0.46, 12.62), D.c([Color(0.72, 0.32, 0.18), Color(0.25, 0.45, 0.58), Color(0.82, 0.64, 0.26)][f % 3], 0.6))
		sb(Vector3(1.8, 1.4, 0.02), Vector3(c, y + 1.55, 12.55), m_winglass)
		D.put(D.window(), Vector3(c, y + 1.55, 12.55))
	for c in cxs:
		var idx := flat_doors.size()
		var rng := RandomNumberGenerator.new()
		rng.seed = f * 31 + idx * 7
		var paper: Material = m_papers[rng.randi() % m_papers.size()]
		# tapety a parkety
		for side in [[c - 2.27, 3.5], [c + 2.27, 3.5]]:
			deco(Vector3(0.01, H - 0.05, side[1]), Vector3(side[0], y + H / 2, 10.75), paper)
		deco(Vector3(1.4, H - 0.05, 0.01), Vector3(c - 1.6, y + H / 2, 12.48), paper)
		deco(Vector3(1.4, H - 0.05, 0.01), Vector3(c + 1.6, y + H / 2, 12.48), paper)
		deco(Vector3(4.55, 0.01, 3.5), Vector3(c, y + 0.005, 10.75), m_park)
		var fl_l := OmniLight3D.new()
		fl_l.position = Vector3(c, y + 2.2, 10.6)
		fl_l.light_color = Color(1, 0.82, 0.58)
		fl_l.omni_range = 4.0
		fl_l.light_energy = 0.8
		_fade(fl_l, 16)
		P.add_child(fl_l)
		D.put(D.curtains(), Vector3(c, y + 2.42, 12.39))
		# dveře bytu s cedulkou
		var pv := Node3D.new()
		pv.position = Vector3(c - 0.45, y, 8.95)
		P.add_child(pv)
		var d := StaticBody3D.new()
		pv.add_child(d)
		shape(d, Vector3(0.9, 2.05, 0.05), Vector3(0.45, 1.025, 0))
		D.put(D.flat_door(), Vector3.ZERO, 0, 60, d)
		part(d, Vector3(0.34, 0.12, 0.006), Vector3(0.45, 1.62, -0.028), D.c(Color(0.20, 0.17, 0.14), 0.4), false)
		var nm: String = SURNAMES[(f * 3 + idx) % SURNAMES.size()]
		if P == self and f == HOME and c == 0.0:
			nm = "NÁŠ BYT"
		d.add_child(lbl("%s\nbyt %d" % [nm, idx + 1], Vector3(0.45, 1.62, -0.033), 0.0011, Color(0.95, 0.9, 0.75)))
		d.get_child(d.get_child_count() - 1).rotation.y = PI
		d.set_meta("act", ["fdoor", idx])
		d.set_meta("hint", "Dveře bytu – " + nm)
		d.set_meta("burnable", true)
		flat_doors.append([pv, false])
		# rohož před dveřmi
		deco(Vector3(0.7, 0.01, 0.45), Vector3(c, y + 0.005, 8.6), mat(Color(0.3, 0.25, 0.2)))
		var white: Material = D.c(Color(0.93, 0.93, 0.9), 0.3)
		var steel: Material = m_steel
		D.furnish(c, y, rng.randi() % 16)
		# lednice Calex: otvírací dveře, police, pití uvnitř
		var fx: float = c - 1.95
		furn(Vector3(0.04, 1.8, 0.6), Vector3(fx - 0.28, y + 0.9, 10.0), white)
		furn(Vector3(0.6, 1.8, 0.04), Vector3(fx, y + 0.9, 9.72), white)
		furn(Vector3(0.6, 1.8, 0.04), Vector3(fx, y + 0.9, 10.28), white)
		furn(Vector3(0.6, 0.04, 0.6), Vector3(fx, y + 1.78, 10.0), white)
		furn(Vector3(0.6, 0.1, 0.6), Vector3(fx, y + 0.05, 10.0), white)
		deco(Vector3(0.5, 0.01, 0.5), Vector3(fx, y + 0.6, 10.0), m_clear)
		deco(Vector3(0.5, 0.01, 0.5), Vector3(fx, y + 1.15, 10.0), white)
		var fl_ := OmniLight3D.new()
		fl_.position = Vector3(fx, y + 1.6, 10.0)
		fl_.omni_range = 0.6
		fl_.light_energy = 0.5
		_fade(fl_, 8)
		P.add_child(fl_)
		var drinks := [["Kofola", Color(0.25, 0.1, 0.05)], ["pivo Plzeň", Color(0.2, 0.45, 0.15)], ["mléko", Color(0.97, 0.97, 0.97)], ["džus", Color(1, 0.6, 0.1)], ["Vinea", Color(0.9, 0.85, 0.4)], ["minerálka", Color(0.6, 0.8, 1.0)]]
		for di in 4:
			var dk: Array = drinks[(di + rng.randi()) % drinks.size()]
			var da := Area3D.new()
			da.position = Vector3(fx - 0.05 + (di % 2) * 0.18, y + 0.73 + int(di / 2) * 0.55, 9.85 + (di % 2) * 0.18)
			P.add_child(da)
			D.put(D.drink(drinks.find(dk)), Vector3.ZERO, 0, 12, da)
			shape(da, Vector3(0.12, 0.3, 0.12), Vector3.ZERO)
			da.set_meta("act", ["drink", dk[0]])
			da.set_meta("hint", "Napít se: " + dk[0])
		var fpv := Node3D.new()
		fpv.position = Vector3(fx + 0.3, y, 10.3)
		P.add_child(fpv)
		var fd := StaticBody3D.new()
		fpv.add_child(fd)
		part(fd, Vector3(0.04, 1.76, 0.6), Vector3(0, 0.9, -0.3), white, true)
		part(fd, Vector3(0.03, 0.4, 0.04), Vector3(0.03, 1.1, -0.55), steel, false)
		var cx_ := lbl("CALEX", Vector3(0.025, 1.6, -0.3), 0.0015, Color(0.2, 0.2, 0.5))
		cx_.rotation.y = PI / 2
		fd.add_child(cx_)
		fd.set_meta("act", ["fdoor", flat_doors.size()])
		fd.set_meta("hint", "Lednice – otevřít / zavřít")
		flat_doors.append([fpv, false, 1.5])
## vánoční výzdoba: kabina, věnce na dveřích, stromeček v přízemí, sníh venku
func _xball(parent: Node, r: float, pos: Vector3, c: Color, glow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	var mt := mat(c, glow)
	if glow:
		mt.emission_energy_multiplier = 3
	mi.material_override = mt
	mi.position = pos
	parent.add_child(mi)
	return mi

func _xtree(parent: Node, pos: Vector3, sc: float) -> Node3D:
	var tr := Node3D.new()
	tr.position = pos
	tr.scale = Vector3.ONE * sc
	parent.add_child(tr)
	part(tr, Vector3(0.06, 0.2, 0.06), Vector3(0, 0.1, 0), mat(Color(0.4, 0.25, 0.1)), false)
	for j in 3:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.24 - j * 0.06
		cm.height = 0.32
		mi.mesh = cm
		mi.material_override = mat(Color(0.08, 0.4 - j * 0.04, 0.12))
		mi.position = Vector3(0, 0.32 + j * 0.2, 0)
		tr.add_child(mi)
	var cols := [Color(1, 0.1, 0.1), Color(0.1, 1, 0.2), Color(1, 0.8, 0.1), Color(0.2, 0.4, 1)]
	for j in 9:
		var a := j * 2.4
		var rr := 0.2 - (j % 3) * 0.055
		xmas_lights.append(_xball(tr, 0.022, Vector3(cos(a) * rr, 0.25 + (j % 3) * 0.2, sin(a) * rr), cols[j % 4], true))
	return tr

func _xmas() -> void:
	var cols := [Color(1, 0.1, 0.1), Color(0.1, 1, 0.2), Color(1, 0.8, 0.1), Color(0.2, 0.4, 1)]
	# kabina: nápis, řetěz, stromeček, dárky
	var t1 := lbl("MERRY CHRISTMAS", Vector3(0, 1.9, -0.67), 0.0019, Color(1, 0.15, 0.15))
	t1.outline_size = 8
	t1.font_size = 64
	cabin.add_child(t1)
	var t2 := lbl("Veselé Vánoce", Vector3(0, 1.7, -0.67), 0.0014, Color(1, 0.85, 0.2))
	t2.outline_size = 6
	t2.outline_modulate = Color(0.1, 0.3, 0.1)
	t2.font_size = 64
	cabin.add_child(t2)
	var k := 0
	for i in 15:
		xmas_lights.append(_xball(cabin, 0.022, Vector3(-0.66 + i * 0.094, 2.28 - 0.05 * sin(i * 0.9), -0.66), cols[k % 4], true))
		k += 1
	for sx in [-1, 1]:
		for i in 14:
			xmas_lights.append(_xball(cabin, 0.022, Vector3(sx * 0.66, 2.28 - 0.05 * sin(i * 0.9), -0.62 + i * 0.09), cols[k % 4], true))
			k += 1
	var ct := _xtree(cabin, Vector3(-0.45, 0, -0.45), 1.0)
	xmas_star = _xball(ct, 0.04, Vector3(0, 0.90, 0), Color(1, 0.9, 0.2), true)
	for g in [[Vector3(0.4, 0.09, -0.45), Color(0.1, 0.3, 0.9)], [Vector3(0.15, 0.09, -0.5), Color(0.9, 0.2, 0.6)]]:
		part(cabin, Vector3(0.2, 0.18, 0.2), g[0], mat(g[1]), false)
		part(cabin, Vector3(0.21, 0.03, 0.21), g[0] + Vector3(0, 0.06, 0), mat(Color(1, 0.85, 0.2)), false)
	# věnce na šachetních dveřích všech vchodů
	var green := mat(Color(0.1, 0.45, 0.15))
	var red := mat(Color(0.9, 0.1, 0.1))
	for sx in SECTIONS - 1:       # KONE ve vchodu D má hladký portál, tam věnec není
		for f in N:
			var wr := Node3D.new()
			wr.position = Vector3(sx * 14 - 0.6, f * H + 1.6, 0.828)   # na pletivu vedle dveří
			add_child(wr)
			for j in 10:
				var a := j * TAU / 10
				part(wr, Vector3(0.08, 0.08, 0.05), Vector3(cos(a) * 0.13, sin(a) * 0.13, 0), green, false)
			part(wr, Vector3(0.06, 0.06, 0.03), Vector3(0, -0.13, 0.03), red, false)
	# velký stromeček v přízemí každého vchodu + řetěz nad vchodem
	for sx in SECTIONS:
		var bt := _xtree(self, Vector3(sx * 14 - 4.5, GROUND * H - 0.01, 0.2), 2.6)
		var wire: Material = D.c(Color(0.08, 0.2, 0.08))
		for i in 20:
			var wp := func(q): return Vector3(sx * 14 + 3.8 + q * 0.12, GROUND * H + 2.63 - 0.08 * sin(q * 0.8), -1.215)
			D.cyl(wp.call(i - 0.5), wp.call(i + 0.5), 0.004, wire, -1, 5)
		for q in [0.0, 19.0]:
			D.cyl(Vector3(sx * 14 + 3.8 + q * 0.12, GROUND * H + 2.63 - 0.08 * sin(q * 0.8), -1.255), Vector3(sx * 14 + 3.8 + q * 0.12, GROUND * H + 2.63 - 0.08 * sin(q * 0.8), -1.21), 0.006, wire, -1, 5)
		D.put(D.done("wire%d" % sx), Vector3.ZERO, 0, 0, self)
		for i in 20:
			xmas_lights.append(_xball(self, 0.03, Vector3(sx * 14 + 3.8 + i * 0.12, GROUND * H + 2.6 - 0.08 * sin(i * 0.8), -1.2), cols[i % 4], true))
	# sníh venku (jen kolem domu, ne skrz byty)
	for zone in [[Vector3(21, 0, 26), Vector3(45, 0.5, 12)], [Vector3(21, 0, -12), Vector3(45, 0.5, 9.5)]]:
		var sn := CPUParticles3D.new()
		sn.amount = 300
		sn.lifetime = 8.0
		sn.preprocess = 8.0
		sn.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		sn.emission_box_extents = zone[1]
		sn.direction = Vector3(0, -1, 0)
		sn.spread = 15
		sn.initial_velocity_min = 0.8
		sn.initial_velocity_max = 1.4
		sn.gravity = Vector3(0, -0.2, 0)
		var qm := QuadMesh.new()
		qm.size = Vector2(0.07, 0.07)
		var smt := StandardMaterial3D.new()
		smt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		smt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qm.material = smt
		sn.mesh = qm
		sn.position = zone[0] + Vector3(0, GROUND * H + 10, 0)
		add_child(sn)

## startovní byt v 11. patře: nářadí, plán, krabice s díly, lampička
func _home() -> void:
	var y := HOME * H
	var wx := -2.24
	deco(Vector3(0.03, 0.9, 1.8), Vector3(wx, y + 1.65, 11.5), mat(Color(0.55, 0.4, 0.25)))   # perforovaná deska na nářadí
	var items := [["wrench", "Montážní klíč 🔧", Color(0.6, 0.6, 0.62)], ["axe", "Sekera 🪓", Color(0.8, 0.1, 0.1)], ["lighter", "Zapalovač 🔥", Color(0.9, 0.5, 0.1)], ["ext", "Hasicí přístroj", Color(0.85, 0.05, 0.05)]]
	for k in items.size():
		var a := Area3D.new()
		a.position = Vector3(wx + 0.06, y + 1.65, 10.85 + k * 0.43)
		add_child(a)
		var it: Array = items[k]
		part(a, Vector3(0.08, 0.5 if it[0] != "ext" else 0.6, 0.12), Vector3.ZERO, mat(it[2]), false)
		shape(a, Vector3(0.15, 0.6, 0.35), Vector3.ZERO)
		var l := lbl(it[1], Vector3(0.06, -0.38, 0), 0.0016, Color(0.1, 0.1, 0.1))
		l.rotation.y = PI / 2
		a.add_child(l)
		a.set_meta("act", [it[0]])
		a.set_meta("hint", it[1] + " – vzít / vrátit")
	var t := lbl("NAŠE DÍLNIČKA", Vector3(wx + 0.03, y + 2.2, 11.5), 0.003, Color(0.15, 0.1, 0.05))
	t.rotation.y = PI / 2
	add_child(t)
	# plán domu na stole
	deco(Vector3(0.5, 0.005, 0.35), Vector3(0.6, y + 0.78, 10.05), mat(Color(0.95, 0.95, 0.88)))
	var pl := lbl("PLÁN DOMU 1974\nvchody A B C D\n-2 sklepy, HUP, HUV,\n   prádelna, dílna\n-1 sklepy\n11. patro = DOMA\nstrojovna + díly výtahů nahoře\nstřecha po schodech", Vector3(0.6, y + 0.785, 10.05), 0.0007, Color(0.1, 0.1, 0.4))
	pl.rotation.x = -PI / 2
	add_child(pl)
	# lampička a krabice s náhradními díly (každý druh – Helgos i KONE)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, y + 2.4, 10.8)
	lamp.light_color = Color(1, 0.85, 0.6)
	lamp.omni_range = 4
	add_child(lamp)
	var kinds := ["door", "panel", "ind"]
	for sy in [0.415]:
		deco(Vector3(0.5, 0.03, 1.55), Vector3(1.9, y + sy, 11.1), m_hand)
		for sx in [1.67, 2.13]:
			for sz in [10.34, 11.86]:
				deco(Vector3(0.03, 0.9, 0.03), Vector3(sx, y + 0.45, sz), m_hand)
	for k in kinds.size():
		for mo in 2:
			var b := Area3D.new()
			b.position = Vector3(1.9, y + 0.19 + mo * 0.43, 10.6 + k * 0.5)
			add_child(b)
			var model: int = [NEW, KONE][mo]
			part(b, Vector3(0.45, 0.38, 0.4), Vector3.ZERO, mat(Color(0.72, 0.58, 0.38)), true)
			part(b, Vector3(0.46, 0.07, 0.41), Vector3.ZERO, _kind_mat(model), false)
			var nm := _kind_name(kinds[k], model)
			b.set_meta("act", ["take", kinds[k], model])
			b.set_meta("hint", "Vzít krabici: " + nm)

## střecha domu A (P = self) nebo B: deska s otvorem pro poslední rameno schodů, atika, antény
func _roof(sides: Array = [-7.0]) -> void:
	var y := (N + 1) * H
	_slab(N + 1)
	_plate(N + 1, Vector3(14, 0.2, 3.6), Vector3(0, y - 0.1, 10.75))
	var att: Material = m_conc
	for cz in [12.6, -1.35]:
		deco(Vector3(14, 0.03, 0.28), Vector3(0, y + 1.015, cz), m_grey)            # oplechování atiky
	sb(Vector3(14.1, 1.0, 0.15), Vector3(0, y + 0.5, 12.6), att)
	sb(Vector3(14.1, 1.0, 0.15), Vector3(0, y + 0.5, -1.35), att)
	for side in sides:
		sb(Vector3(0.15, 1.0, 14), Vector3(side, y + 0.5, 5.6), att)
	for i in 3:
		D.put(D.antenna(), Vector3(-4.0 + i * 3.5, y, 10.5), 0.4 * i)
	for vx in [-2.0, 3.5]:
		D.solid(D.vent(), Vector3(0.6, 0.9, 0.6), Vector3(vx, y + 0.45, 6.5))               # větrací komínky
	P.add_child(lbl("STŘECHA – pozor, nepřelézat atiku!", Vector3(-6.0, y + 1.2, 2.5), 0.004, Color(0.6, 0.1, 0.1)))

## druhá polovina paneláku: vchod B se schodištěm, byty a nefunkčním výtahem
func _section(i: int) -> void:
	var L: String = LETTERS[i]
	var last := i == SECTIONS - 1
	bnode = Node3D.new()
	bnode.position = Vector3(14 * i, 0, 0)
	bnode.set_meta("section", i)
	add_child(bnode)
	P = bnode
	sb(Vector3(14, 0.2, 14), Vector3(0, -0.1, 3), m_conc)
	for f in N + 1:
		var y := f * H
		var top := f == N
		_slab(f)
		if f < GROUND and not last:
			# společné podzemí: průchod do dalšího vchodu
			sb(Vector3(0.1, H, 2.65), Vector3(7, y + H / 2, -0.025), m_brick)
			sb(Vector3(0.1, H, 6.45), Vector3(7, y + H / 2, 5.725), m_brick)
			sb(Vector3(0.1, H - 2.1, 1.2), Vector3(7, y + 2.1 + (H - 2.1) / 2, 1.9), m_brick)
			D.put(D.fire_door(), Vector3(7, y, 1.9), 0, 45)
			var sg := lbl("◄ VCHOD %s   |   VCHOD %s ►" % [L, LETTERS[i + 1]], Vector3(6.94, y + 2.24, 1.9), 0.0026, Color(0.15, 0.15, 0.15))
			sg.rotation.y = -PI / 2
			P.add_child(sg)
		else:
			sb(Vector3(0.1, H, 10.3), Vector3(7, y + H / 2, 3.8), m_brick if f < GROUND else m_wall)
		if top:
			sb(Vector3(14, H, 0.1), Vector3(0, y + H / 2, -1.3), m_wall)
			deco(Vector3(14, H, 0.02), Vector3(0, y + H / 2, -1.36), m_facade)
		else:
			_back_wall(f, "VCHOD " + L)
		if f >= GROUND:
			_flats(f, top)
		else:
			sb(Vector3(14, H, 0.1), Vector3(0, y + H / 2, 8.95), m_brick)
		D.hall(f, y, false, top, f < GROUND)
		if f < GROUND:
			_pipes(y)
		if f == 0:
			match i:
				1: _laundry(y)
				2: _workshop(y)
				_: _cellar(y, 7)
		elif f == 1:
			_cellar(y, 25 + i * 6)
		var name_ := "STŘECHA ↑" if top else (fl(f) + ". PP" if f < GROUND else fl(f) + ". NP")
		P.add_child(lbl("VCHOD %s · %s" % [L, name_], Vector3(-2.5, y + 2.3, -1.24), 0.008, Color(0.2, 0.2, 0.2)))
		var l := OmniLight3D.new()
		_hall_light(l, y)
		P.add_child(l)
	var lift := Node3D.new()
	lift.set_script(load("res://lift.gd"))
	bnode.add_child(lift)
	lift.build(self, L, ["", "transporta", "service", "kone"][i])
	lifts.append(lift)
	_stairs()
	_roof([7.0] if last else [])
	P = self

func _outside() -> void:
	var gy := GROUND * H - 0.6         # terén je níž než přízemí – ke vchodům vedou schody
	var grass: Material = D.tex("teren", Color(1.0, 1.02, 1.06) if XMAS else Color(0.42, 0.62, 0.30), 6.0, true, 1.0)   # v prosinci sníh
	# pevný trávník kolem obou polovin domu (x -7..21, z -1.3..12.55)
	sb(Vector3(200, 0.4, 260), Vector3(-107.1, gy - 0.2, 0), grass)
	sb(Vector3(200, 0.4, 260), Vector3(149.1, gy - 0.2, 0), grass)
	sb(Vector3(56.2, 0.4, 120), Vector3(21, gy - 0.2, 72.6), grass)
	sb(Vector3(56.2, 0.4, 120), Vector3(21, gy - 0.2, -61.35), grass)
	# sokl domu
	var plinth: Material = m_conc
	deco(Vector3(56.3, 0.7, 0.1), Vector3(21, gy + 0.25, 12.68), plinth)
	deco(Vector3(56.3, 0.7, 0.1), Vector3(21, gy + 0.25, -1.37), plinth)
	deco(Vector3(0.1, 0.7, 14), Vector3(-7.07, gy + 0.25, 5.6), plinth)
	deco(Vector3(0.1, 0.7, 14), Vector3(49.07, gy + 0.25, 5.6), plinth)
	# štítové stěny s břízolitem
	var eh := (N + 1) * H - gy + 1.0
	for ex in [-7.08, 49.08]:
		deco(Vector3(0.02, eh, 13.9), Vector3(ex, gy + eh / 2, 5.6), m_facade)
	# chodník za domem ke vchodům a kolem domu k ulici
	var walk: Material = m_conc
	deco(Vector3(60, 0.03, 1.6), Vector3(21, gy + 0.01, -4.3), walk)
	deco(Vector3(1.6, 0.03, 23), Vector3(50.8, gy + 0.01, 7.2), walk)
	deco(Vector3(1.6, 0.03, 23), Vector3(-8.8, gy + 0.01, 7.2), walk)
	for bx in [0.0, 14.0, 28.0, 42.0]:
		D.solid(D.bench(), Vector3(1.3, 0.44, 0.4), Vector3(bx, gy + 0.22, -5.6))
		D.put(D.street_lamp(), Vector3(bx + 4.0, gy, -5.6))
		D.put(D.street_lamp(), Vector3(bx, gy, 14.6))
	D.put(D.bins(), Vector3(10.5, gy, -5.9))
	D.put(D.bins(), Vector3(38.5, gy, -5.9))
	D.put(D.klepadlo(), Vector3(21, gy, -9))
	# dešťové svody na rozhraní vchodů
	for dx in [-6.9, 7.0, 21.0, 35.0, 48.9]:
		D.put(D.downspout((N + 1) * H - gy + 0.5), Vector3(dx, gy, 12.72))
	# chodník, silnice, parkoviště
	deco(Vector3(200, 0.03, 2), Vector3(0, gy + 0.01, 14), m_conc)
	deco(Vector3(200, 0.03, 7), Vector3(0, gy + 0.01, 19), D.tex("teren", Color(0.30, 0.30, 0.32), 3.0))
	deco(Vector3(40, 0.03, 6), Vector3(0, gy + 0.005, 24.5), D.tex("teren", Color(0.36, 0.36, 0.37), 3.0))
	for i in 20:
		deco(Vector3(2, 0.035, 0.15), Vector3(-95 + i * 10, gy + 0.02, 19), mat(Color(0.95, 0.95, 0.9)))
	var car_cols := [Color(0.8, 0.1, 0.1), Color(0.9, 0.85, 0.7), Color(0.2, 0.3, 0.6), Color(0.3, 0.5, 0.3), Color(0.85, 0.85, 0.85)]
	for i in 6:
		var cx := -14 + i * 5.5
		D.put(D.car(car_cols[i % car_cols.size()]), Vector3(cx, gy + 0.02, 24.5), PI * (i % 2))
	# stromy
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 26:
		var p := Vector3(rng.randf_range(-40, 40), gy, rng.randf_range(28, 45))
		if i < 8:
			p = Vector3(rng.randf_range(-12, 12), gy, rng.randf_range(15.5, 16.5) if false else 16.0)
			p.x = -12 + i * 3.4
		D.put(D.tree(i % 4, XMAS), p, i * 1.3)
	# sousední paneláky s okny
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.82, 0.8, 0.74))
	for xx in range(3, 13):
		for yy in range(4, 12):
			img.set_pixel(xx, yy, Color(0.35, 0.45, 0.55))
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = ImageTexture.create_from_image(img)
	pm.uv1_triplanar = true
	pm.uv1_scale = Vector3(0.33, 0.33, 0.33)
	pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for b in [[-45, 85, 40, 36], [45, 95, 30, 45], [95, 70, 14, 42], [-80, 10, 14, 39], [100, -15, 14, 36], [20, -70, 40, 42]]:
		deco(Vector3(b[2], b[3], 12), Vector3(b[0], gy + b[3] / 2, b[1]), pm)
	# fasáda našeho domu zvenku: střecha s atikou

## sklep: kóje z laťek s obsahem, trubky pod stropem, holé žárovky (staví do P)
func _cellar(y: float, first := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = first * 13
	D.put(D.huv(), Vector3(6.8, y, 1.0), 0, 45)
	P.add_child(lbl("HUV – HLAVNÍ UZÁVĚR VODY", Vector3(6.94, y + 1.95, 0.35), 0.0022, Color(0.1, 0.1, 0.4)))
	P.get_child(P.get_child_count() - 1).rotation.y = -PI / 2
	for lx in [-1.0, 3.0]:
		var bulb_l := OmniLight3D.new()
		bulb_l.position = Vector3(lx, y + 2.4, 5.4)
		bulb_l.light_color = Color(1, 0.78, 0.5)
		bulb_l.light_energy = 0.8
		bulb_l.omni_range = 5
		P.add_child(bulb_l)
		D.put(D.bulb_cage(), Vector3(lx, y + 2.8, 5.4), 0, 45)
		_fade(bulb_l, 25)
	for i in 6:
		_stall(y, -2.6 + i * 1.6, first + i)
	# žluté značení chodby a kanálek
	deco(Vector3(9.4, 0.003, 0.06), Vector3(2.2, y + 0.002, 5.0), D.c(Color(0.85, 0.68, 0.1), 0.8))
	deco(Vector3(0.35, 0.006, 0.35), Vector3(1.6, y + 0.003, 3.2), m_grey)
	if first == 1:
		_heat_room(y)
	elif first == 25:
		_shelter_room(y)
	else:
		_bike_room(y)

## laťková kóje s otevíracími dvířky a věcmi uvnitř
func _stall(y: float, x0: float, num: int) -> void:
	D.put(D.stall2(), Vector3(x0, y, 5.9), 0, 45)
	D.solid(null, Vector3(0.06, 2.2, 3.0), Vector3(x0, y + 1.1, 7.4))
	D.solid(null, Vector3(0.40, 2.2, 0.06), Vector3(x0 + 0.21, y + 1.1, 5.9))
	D.solid(null, Vector3(0.36, 2.2, 0.06), Vector3(x0 + 1.42, y + 1.1, 5.9))
	var pv := Node3D.new()
	pv.position = Vector3(x0 + 0.43, y, 5.9)
	P.add_child(pv)
	var d := StaticBody3D.new()
	pv.add_child(d)
	shape(d, Vector3(0.78, 2.1, 0.04), Vector3(0.39, 1.06, 0))
	D.put(D.stall_door(), Vector3.ZERO, 0, 45, d)
	var l := lbl(str(num), Vector3(0.39, 1.55, -0.027), 0.0022, Color(0.15, 0.15, 0.15))
	l.rotation.y = PI
	d.add_child(l)
	d.set_meta("act", ["fdoor", flat_doors.size()])
	d.set_meta("hint", "Sklepní kóje %d – %s" % [num, SURNAMES[num * 5 % SURNAMES.size()]])
	d.set_meta("burnable", true)
	flat_doors.append([pv, false, 1.7])
	var cx := x0 + 0.8
	match num % 5:
		0:
			D.solid(D.shelf_jars(num % 3), Vector3(1.4, 1.8, 0.4), Vector3(cx, y + 0.9, 8.66), true, 30).get_child(1).position.y = -0.9
			D.put(D.pram(), Vector3(cx + 0.3, y, 7.3), 0.6, 30)
		1:
			D.solid(D.shelf_jars(num % 3), Vector3(1.4, 1.8, 0.4), Vector3(cx, y + 0.9, 8.66), true, 30).get_child(1).position.y = -0.9
			D.put(D.bike(), Vector3(cx + 0.45, y, 7.35), 0, 30)
		2:
			D.put(D.tyres_skis(), Vector3(cx, y, 8.3), 0, 30)
			D.put(D.pram(), Vector3(cx + 0.35, y, 6.9), 2.8, 30)
		3:
			D.solid(D.armchair(), Vector3(0.75, 0.9, 0.75), Vector3(cx - 0.3, y + 0.45, 8.4), true, 30)
			var by := y
			for j in 4:
				var bs := Vector3(0.6 - j * 0.09, 0.38 - j * 0.05, 0.5 - j * 0.06)
				furn(bs, Vector3(cx + 0.42, by + bs.y / 2, 8.2), D.c(Color(0.72, 0.58, 0.38), 0.95))
				deco(Vector3(0.06, 0.004, bs.z), Vector3(cx + 0.42, by + bs.y, 8.2), D.c(Color(0.55, 0.42, 0.25)))
				by += bs.y
		4:
			D.put(D.coal(), Vector3(cx, y, 8.2), 0, 30)
			D.solid(D.washer(), Vector3(0.6, 0.85, 0.6), Vector3(x0 + 0.42, y + 0.425, 6.65), true, 30, PI)

func _room_sign(t: String, x: float, y: float, col := Color(0.12, 0.25, 0.45)) -> void:
	deco(Vector3(1.9, 0.26, 0.015), Vector3(x, y + 2.25, -1.243), D.c(Color(0.95, 0.94, 0.88), 0.5))
	P.add_child(lbl(t, Vector3(x, y + 2.25, -1.234), 0.0032, col))

func _heat_room(y: float) -> void:
	D.solid(D.heat_station(), Vector3(3.6, 1.8, 1.1), Vector3(3.7, y + 0.9, -0.5), false, 50).get_child(1).position = Vector3(-1.8, -0.9, 0.05)
	_room_sign("VÝMĚNÍKOVÁ STANICE", 3.4, y)
	for px in [1.7, 5.75]:       # řetízek kolem stanice
		deco(Vector3(0.05, 1.0, 0.05), Vector3(px, y + 0.5, 0.45), D.c(Color(0.9, 0.7, 0.1), 0.5))
	deco(Vector3(4.05, 0.012, 0.012), Vector3(3.725, y + 0.95, 0.45), D.c(Color(0.75, 0.1, 0.1), 0.5))

func _shelter_room(y: float) -> void:
	D.solid(D.shelter(), Vector3(1.9, 1.8, 0.76), Vector3(2.55, y + 0.9, -0.85), true, 50).get_child(1).position = Vector3(-0.95, -0.9, 0)
	D.solid(null, Vector3(1.6, 1.8, 0.6), Vector3(4.75, y + 0.9, -0.95))
	_room_sign("ÚKRYT CO – 60 OSOB", 2.6, y, Color(0.6, 0.1, 0.08))

func _bike_room(y: float) -> void:
	D.put(D.bike_rack(), Vector3(3.2, y, -0.45), 0, 45)
	for k in 4:
		D.put(D.bike(), Vector3(2.2 + k * 0.62, y, -0.40), 0.05 * k, 40)
	D.put(D.pram(), Vector3(5.3, y, -0.6), 0.4, 40)
	_room_sign("KOLÁRNA A KOČÁRKÁRNA", 3.2, y)

## prádelna a sušárna (B, -1)
func _laundry(y: float) -> void:
	P.add_child(lbl("PRÁDELNA A SUŠÁRNA", Vector3(3.5, y + 2.0, 8.88), 0.005, Color(0.2, 0.2, 0.2)))
	P.get_child(P.get_child_count() - 1).rotation.y = PI
	for i in 3:
		D.solid(D.washer(), Vector3(0.6, 0.85, 0.6), Vector3(1.5 + i * 0.8, y + 0.425, 8.5), true, 40)
	var cols := [Color(0.8, 0.2, 0.2), Color(0.2, 0.4, 0.8), Color(0.95, 0.95, 0.9), Color(0.3, 0.6, 0.3)]
	for lz in [3.0, 4.5, 6.0]:
		deco(Vector3(5.5, 0.01, 0.01), Vector3(3.8, y + 2.0, lz), D.c(Color(0.9, 0.9, 0.9)))
		for px in [1.05, 6.55]:
			deco(Vector3(0.05, 2.8, 0.05), Vector3(px, y + 1.4, lz), m_rail)      # sloupky na šňůry
		for k in 5:
			D.put(D.clothes((k + int(lz * 2)) % 5), Vector3(1.65 + k * 1.1, y + 2.0, lz), 0, 40)
	D.put(D.wash_pipes(), Vector3(0, y, 8.9), 0, 45)
	_bike_room(y)

func _stairs() -> void:
	var L := sqrt(4.2 * 4.2 + H * H)
	var ang := atan2(H, 4.2)
	for k in N + 1:
		var y := k * H
		var s: Array = _strip(k)
		var w: float = s[1] - s[0] - 0.04
		var cx: float = (s[0] + s[1]) / 2
		var up_neg := k % 2 == 0
		# neviditelná rampa pro chůzi
		var r := StaticBody3D.new()
		r.position = Vector3(cx, y + H / 2 - 0.06, 5.4)
		r.rotation.x = ang if up_neg else -ang
		P.add_child(r)
		shape(r, Vector3(w, 0.1, L), Vector3.ZERO)
		D.put(D.flight(w, 1.0 if up_neg else -1.0, not up_neg), Vector3(cx, y, 5.4), 0.0 if up_neg else PI, 60)

func _shaft() -> void:
	var sh := N * H
	sb(Vector3(0.05, sh, 1.95), Vector3(-0.8, sh / 2, -0.2), m_mesh)
	sb(Vector3(0.05, sh, 1.95), Vector3(0.8, sh / 2, -0.2), m_mesh)
	sb(Vector3(1.6, sh, 0.05), Vector3(0, sh / 2, -1.17), m_mesh)
	for x in [-0.8, 0.8]:
		for z in [-1.17, 0.78]:
			sb(Vector3(0.07, sh, 0.07), Vector3(x, sh / 2, z), m_frame)
	for f in N:
		sb(Vector3(1.6, 0.06, 0.06), Vector3(0, f * H + 2.5, -1.17), m_frame)
	# opláštění šachty (KONE) – skryté, dokud se v patře nenamontují dveře KONE
	for f in N:
		var cn := Node3D.new()
		cn.visible = false
		add_child(cn)
		var cy := f * H + H / 2
		for pc in [[Vector3(0.02, H, 2.06), Vector3(-0.845, cy, -0.19)], [Vector3(0.02, H, 2.06), Vector3(0.845, cy, -0.19)], [Vector3(1.71, H, 0.02), Vector3(0, cy, -1.215)]]:
			part(cn, pc[0], pc[1], m_wall, false)
		for sx in [-1, 1]:
			part(cn, Vector3(0.012, 1.5, 2.04), Vector3(sx * 0.858, f * H + 0.75, -0.19), m_wall_low, false)
		D.put(D.kone_portal(true), Vector3(0, f * H, 0.852), 0, 0, cn)
		clad.append(cn)
	# vodítka a závaží
	sb(Vector3(0.04, sh, 0.04), Vector3(-0.3, sh / 2, -0.95), m_grey)
	sb(Vector3(0.04, sh, 0.04), Vector3(0.3, sh / 2, -0.95), m_grey)
	counterweight = Node3D.new()
	add_child(counterweight)
	part(counterweight, Vector3(0.5, 1.2, 0.16), Vector3.ZERO, mat(Color(0.25, 0.25, 0.25)), false)
	for i in 6:
		part(counterweight, Vector3(0.52, 0.02, 0.17), Vector3(0, -0.5 + i * 0.2, 0), m_frame, false)
	rope_cab = part(self, Vector3(0.05, 1, 0.03), Vector3.ZERO, mat(Color(0.15, 0.15, 0.15)), false)[0]
	rope_cw = part(self, Vector3(0.05, 1, 0.03), Vector3.ZERO, mat(Color(0.15, 0.15, 0.15)), false)[0]

func _machine_room() -> void:
	var y := N * H
	sb(Vector3(6, 0.2, 3.8), Vector3(0, y - 0.1, -1.1), m_floor)
	sb(Vector3(0.1, H, 0.4), Vector3(-3, y + H / 2, -2.8), m_wall)
	sb(Vector3(0.1, H, 2.4), Vector3(-3, y + H / 2, -0.4), m_wall)
	sb(Vector3(0.1, H - 2.1, 1.0), Vector3(-3, y + 2.1 + (H - 2.1) / 2, -2.1), m_wall)
	sb(Vector3(0.1, H, 3.8), Vector3(3, y + H / 2, -1.1), m_wall)
	sb(Vector3(6, H, 0.1), Vector3(0, y + H / 2, -3.0), m_wall)
	sb(Vector3(6, 0.2, 1.75), Vector3(0, y + H - 0.1, -2.15), m_wall)
	sb(Vector3(1.7, 0.2, 2.1), Vector3(0, y + H - 0.1, -0.25), m_wall)
	deco(Vector3(10.1, H + 0.2, 0.02), Vector3(-2.0, y + H / 2 - 0.1, -3.06), m_facade)
	for ex in [-7.06, 3.06]:
		deco(Vector3(0.02, H + 0.2, 1.75), Vector3(ex, y + H / 2 - 0.1, -2.18), m_facade)
	deco(Vector3(3.9, H, 0.02), Vector3(5.04, y + H / 2, -1.36), m_facade)
	# motor s převodovkou a žlutým kladkovým kolem (podle fotky)
	motor_nodes.append(D.solid(D.motor_frame(), Vector3(1.8, 0.35, 0.7), Vector3(-0.5, y + 0.175, -0.48)))
	motor_nodes.append(D.solid(D.motor_el(), Vector3(0.6, 0.55, 0.55), Vector3(-1.05, y + 0.62, -0.48)))
	motor_nodes.append(D.solid(D.gearbox(), Vector3(0.45, 0.55, 0.5), Vector3(-0.45, y + 0.62, -0.48)))
	var ma := Area3D.new()
	ma.position = Vector3(-0.6, y + 0.6, -0.48)
	add_child(ma)
	shape(ma, Vector3(2.0, 1.2, 0.8), Vector3.ZERO)
	ma.set_meta("act", ["motor"])
	ma.set_meta("hint", "Motor výtahu")
	motor_nodes.append(D.put(D.bearing(), Vector3(0.18, y, -0.48)))
	wheel = Node3D.new()
	wheel.position = Vector3(0, y + 0.8, -0.48)
	add_child(wheel)
	D.put(D.sheave(), Vector3.ZERO, 0, 0, wheel)
	# rozvaděč
	var rv := Area3D.new()
	control_box = rv
	rv.position = Vector3(2.75, y + 1.2, -2.3)
	add_child(rv)
	part(rv, Vector3(0.4, 1.4, 0.8), Vector3.ZERO, m_grey, true)
	part(rv, Vector3(0.012, 1.3, 0.72), Vector3(-0.205, 0, 0), D.c(Color(0.62, 0.65, 0.62), 0.45, 0.3), false)
	for k in 3:
		part(rv, Vector3(0.02, 0.05, 0.05), Vector3(-0.215, 0.1, -0.2 + k * 0.2), D.c([Color(0.9, 0.1, 0.1), Color(0.95, 0.8, 0.1), Color(0.1, 0.8, 0.2)][k], 0.3, 0.0, 1.0), false)
	part(rv, Vector3(0.06, 0.9, 0.12), Vector3(0.1, 1.14, 0), m_grey, false)          # kabelový žlab ke stropu
	var rl := lbl("ROZVADĚČ\n⚡ 380 V", Vector3(-0.216, 0.4, 0), 0.0025, Color.BLACK)
	rl.rotation.y = -PI / 2
	rv.add_child(rl)
	rv.set_meta("act", ["repair"])
	rv.set_meta("hint", "Rozvaděč – opravit výtah")
	# rekonstrukční pult
	var rk := Area3D.new()
	rk.position = Vector3(-2.73, y + 1.0, -0.2)
	for lz in [-0.55, 0.15]:
		deco(Vector3(0.34, 0.5, 0.05), Vector3(-2.73, y + 0.25, lz), m_grey)
	add_child(rk)
	part(rk, Vector3(0.4, 1.0, 0.8), Vector3.ZERO, mat(Color(0.3, 0.35, 0.5)), true)
	var rkl := lbl("REKONSTRUKCE", Vector3(0.21, 0.3, 0), 0.0025, Color.WHITE)
	rkl.rotation.y = PI / 2
	rk.add_child(rkl)
	rk.set_meta("act", ["rebuild"])
	rk.set_meta("hint", "Rekonstrukce výtahu – změnit vzhled")
	var l := OmniLight3D.new()
	l.position = Vector3(0, y + 2.6, -1.2)
	l.omni_range = 6
	add_child(l)

func _cabin() -> void:
	cabin = AnimatableBody3D.new()
	cabin.sync_to_physics = true
	add_child(cabin)
	part(cabin, Vector3(1.44, 0.1, 1.44), Vector3(0, -0.05, 0), mat(Color(0.25, 0.22, 0.2)), true)
	cab_walls.append(part(cabin, Vector3(0.04, 2.3, 1.44), Vector3(-0.7, 1.25, 0), m_wood, true)[0])
	cab_walls.append(part(cabin, Vector3(0.04, 2.3, 1.44), Vector3(0.7, 1.25, 0), m_wood, true)[0])
	cab_walls.append(part(cabin, Vector3(1.44, 2.3, 0.04), Vector3(0, 1.25, -0.7), m_wood, true)[0])
	for st in [OLD, NEW, KONE]:
		var tn: MeshInstance3D = D.put(D.cab_trim(st), Vector3.ZERO, 0, 0, cabin)
		var cn: MeshInstance3D = D.put(D.cop(st), Vector3.ZERO, 0, 0, cabin)
		tn.visible = st == OLD
		cn.visible = st == OLD
		cab_trims[st] = [tn, cn]
	part(cabin, Vector3(1.44, 0.05, 1.44), Vector3(0, 2.42, 0), m_frame, true)
	# nouzové okno z drátěného skla v levé stěně
	escape_glass = part(cabin, Vector3(0.02, 0.7, 0.7), Vector3(-0.67, 1.5, 0), m_glass, false)[0]
	var ea := Area3D.new()
	ea.position = Vector3(-0.64, 1.5, 0)
	cabin.add_child(ea)
	shape(ea, Vector3(0.06, 0.7, 0.7), Vector3.ZERO)
	ea.set_meta("act", ["escape"])
	ea.set_meta("hint", "Nouzové okno – urvat sklo / prolézt")
	# shrnovací mříž
	var g := part(cabin, Vector3(1.36, 2.2, 0.03), Vector3(0, 1.2, 0.66), m_mesh, true)
	gate_mesh = g[0]
	gate_mesh.mesh = D.scissor()
	gate_mesh.material_override = null
	gate_shape = g[1]
	gate_area = Area3D.new()
	gate_area.position = Vector3(0, 1.2, 0.66)
	cabin.add_child(gate_area)
	gate_area_box = BoxShape3D.new()
	gate_area_box.size = Vector3(1.36, 2.2, 0.12)
	var gs := CollisionShape3D.new()
	gs.shape = gate_area_box
	gate_area.add_child(gs)
	gate_area.set_meta("act", ["gate"])
	gate_area.set_meta("hint", "Shrnovací mříž kabiny")
	# nerezový panel s černými tlačítky (podle fotky)
	cab_lamp = part(cabin, Vector3(0.02, 0.06, 0.06), Vector3(0.665, 1.9, 0.3), m_lamp_off, false)[0]
	for f in N:
		var b := button(cabin, Vector3(0.66, 0.92 + f * 0.075, 0.27), fl(f), ["go", f], -PI / 2, "Jet do patra " + fl(f), m_btn_black, 0.05)
		b.mesh = D.round_button(0.024)
		cab_btns.append(b)
	button(cabin, Vector3(0.66, 0.78, 0.27), "STOP", ["stop"], -PI / 2, "STOP", D.c(Color(0.75, 0.08, 0.06), 0.3), 0.05).mesh = D.round_button(0.028)
	var pl := lbl("ZPCHS Pardubice\nTyp: TOV\nNosnost 250 kg\n3 osoby", Vector3(0.669, 2.1, 0.3), 0.0008, Color(0.5, 0.1, 0.1))
	cab_plate = pl
	pl.rotation.y = -PI / 2
	cabin.add_child(pl)
	bulb = OmniLight3D.new()
	bulb.light_specular = 0.0
	bulb.position = Vector3(0, 2.25, 0)
	bulb.light_color = Color(1, 0.8, 0.5)
	bulb.omni_range = 2.5
	bulb.light_energy = 0.8
	cabin.add_child(bulb)
	light_panel = part(cabin, Vector3(0.18, 0.03, 0.18), Vector3(0, 2.345, 0), D.c(Color(1, 0.9, 0.7), 0.4, 0.0, 1.8), false)[0]
	var la := Area3D.new()
	la.position = Vector3(0, 2.35, 0)
	cabin.add_child(la)
	shape(la, Vector3(0.4, 0.1, 0.4), Vector3.ZERO)
	la.set_meta("act", ["light"])
	la.set_meta("hint", "Světlo v kabině")
	# světelná závora (moderní náhrada mříže) – zatím schovaná
	curtain = Node3D.new()
	curtain.visible = false
	cabin.add_child(curtain)
	D.put(D.light_curtain(), Vector3.ZERO, 0, 0, curtain)
	for sx in [-1, 1]:
		var pr := part(cabin, Vector3(0.42, 2.2, 0.03), Vector3(sx * 0.21, 1.1, 0.66), m_kone, true)
		pr[0].mesh = D.door_kone(sx, 0.42, 2.2)
		pr[0].material_override = null
		pr[0].position.y = 0.01
		var fx := part(cabin, Vector3(0.28, 2.38, 0.02), Vector3(sx * 0.56, 1.19, 0.625), m_brush, true)      # pevné čelo, za které zajíždějí dveře
		fx[0].visible = false
		fx[1].disabled = true
		cab_fix.append(fx)
		pr[0].visible = false
		pr[1].disabled = true
		cab_kone.append(pr)
	motor = AudioStreamPlayer3D.new()
	motor.stream = sfx["motor"]
	motor.unit_size = 6
	motor.position.y = 2.6
	cabin.add_child(motor)

func _ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var cross := Label.new()
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.position -= Vector2(5, 12)
	cl.add_child(cross)
	hint = Label.new()
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	hint.position += Vector2(-150, 30)
	hint.size = Vector2(300, 30)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.add_child(hint)
	msg = Label.new()
	msg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	msg.offset_top = -90
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD
	msg.add_theme_font_size_override("font_size", 20)
	msg.add_theme_color_override("font_outline_color", Color.BLACK)
	msg.add_theme_constant_override("outline_size", 6)
	cl.add_child(msg)
	status = Label.new()
	status.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	status.position += Vector2(-260, 10)
	status.size = Vector2(250, 60)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.add_theme_color_override("font_outline_color", Color.BLACK)
	status.add_theme_constant_override("outline_size", 5)
	cl.add_child(status)
	var help := Label.new()
	help.text = "WASD chůze · myš rozhled · LMB/E použít · RMB/F nástroj (sekera/klíč) · R reset · Esc myš"
	help.position = Vector2(10, 10)
	help.modulate = Color(1, 1, 1, 0.6)
	cl.add_child(help)

# ---------------------------------------------------------------- dotykové ovládání
var joy_knob: Panel
var tool_btn: Panel
var tool_lbl: Label
var was_inside := false
var touch_layer: CanvasLayer

func _round_panel(sz: float, c: Color, border: Color) -> Panel:
	var p := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = c
	st.border_color = border
	st.set_border_width_all(4)
	st.set_corner_radius_all(int(sz / 2))
	p.add_theme_stylebox_override("panel", st)
	p.size = Vector2(sz, sz)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _touch_ui() -> void:
	touch_layer = CanvasLayer.new()
	add_child(touch_layer)
	_layout_touch()
	get_viewport().size_changed.connect(_layout_touch)

func _layout_touch() -> void:
	for c in touch_layer.get_children():
		c.queue_free()
	var vs := get_viewport().get_visible_rect().size
	var base := _round_panel(240, Color(0, 0, 0, 0.3), Color(0.55, 0.33, 0.14, 0.8))
	base.position = Vector2(60, vs.y - 300)
	touch_layer.add_child(base)
	joy_knob = _round_panel(100, Color(0.55, 0.33, 0.14, 0.9), Color(0.2, 0.2, 0.2))
	touch_layer.add_child(joy_knob)
	player.joy_center = base.position + Vector2(120, 120)
	var b := _round_panel(200, Color(0.75, 0.75, 0.72, 0.85), Color(0.35, 0.35, 0.35))
	b.position = Vector2(vs.x - 260, vs.y - 280)
	touch_layer.add_child(b)
	var l := Label.new()
	l.text = "POUŽÍT"
	l.add_theme_font_size_override("font_size", 36)
	l.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
	l.size = b.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(l)
	player.use_rect = Rect2(b.position, b.size)
	tool_btn = _round_panel(150, Color(0.7, 0.2, 0.1, 0.85), Color(0.25, 0.1, 0.05))
	tool_btn.position = Vector2(vs.x - 235, vs.y - 470)
	touch_layer.add_child(tool_btn)
	tool_lbl = Label.new()
	tool_lbl.size = tool_btn.size
	tool_lbl.add_theme_font_size_override("font_size", 24)
	tool_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tool_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tool_btn.add_child(tool_lbl)
	player.tool_rect = Rect2(tool_btn.position, tool_btn.size)
	var rb := _round_panel(110, Color(0.6, 0.1, 0.1, 0.8), Color(0.2, 0.2, 0.2))
	rb.position = Vector2(vs.x - 140, 170)
	touch_layer.add_child(rb)
	var rlb := Label.new()
	rlb.text = "RESET"
	rlb.size = rb.size
	rlb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rlb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rb.add_child(rlb)
	reset_rect = Rect2(rb.position, rb.size)
	var info := Label.new()
	info.text = "táhni pravou stranou pro rozhled"
	info.modulate = Color(1, 1, 1, 0.5)
	info.position = Vector2(vs.x - 330, vs.y - 40)
	touch_layer.add_child(info)

# ---------------------------------------------------------------- helpers
func mat(c: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	if glow:
		m.emission_enabled = true
		m.emission = c
	return m

func shape(n: Node, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	n.add_child(cs)

func part(n: Node, size: Vector3, pos: Vector3, m: Material, col: bool) -> Array:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	n.add_child(mi)
	var cs: CollisionShape3D = null
	if col:
		cs = CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = pos
		n.add_child(cs)
	return [mi, cs]

func sb(size: Vector3, pos: Vector3, m: Material) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	P.add_child(b)
	part(b, size, Vector3.ZERO, m, true)
	return b

func lbl(t: String, pos: Vector3, px: float, c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.position = pos
	l.pixel_size = px
	l.modulate = c
	l.outline_size = 0
	l.font_size = 32
	l.visibility_range_end = 30
	l.double_sided = false       # nápisy neprosvítají zrcadlově z druhé strany
	return l

## tlačítko: Area3D s hmatníkem; číslo je vlevo na panelu. Vrací mesh hmatníku (kvůli podsvícení).
func button(parent: Node, pos: Vector3, t: String, act: Array, rot: float, h: String, m: Material, sz := 0.09) -> MeshInstance3D:
	var a := Area3D.new()
	a.position = pos
	a.rotation.y = rot
	parent.add_child(a)
	var mi: MeshInstance3D = part(a, Vector3(sz, sz, 0.03), Vector3.ZERO, m, false)[0]
	shape(a, Vector3(max(sz, 0.07), max(sz, 0.07), 0.05), Vector3.ZERO)
	if t != "":
		a.add_child(lbl(t, Vector3(-sz / 2 - 0.035, 0, 0.0), 0.0014 if t.length() < 3 else 0.0008, Color(0.1, 0.1, 0.1)))
	a.set_meta("act", act)
	a.set_meta("hint", h)
	return mi

func say(t: String, secs := 4.0) -> void:
	msg.text = t
	msg_time = secs

# ---------------------------------------------------------------- sounds
const SR := 22050

func _sounds() -> void:
	sfx["relay"] = _gen_relay()
	sfx["start"] = _gen_relay()
	sfx["enter"] = _gen_noise(0.3, 0.05, 2.0, 0.6)
	sfx["door"] = _gen_noise(0.7, 0.04, 2.5, 1.0)
	sfx["gate"] = _gen_rattle()
	sfx["brake"] = _gen_noise(0.45, 0.02, 2.0, 0.9)
	sfx["buzz"] = _gen_buzz()
	sfx["motor"] = _gen_motor()
	sfx["fire"] = _gen_crackle()
	sfx["spray"] = _gen_noise(1.5, 0.6, 0.5, 0.5)
	sfx["ding"] = _gen_ding()
	for pre in ["helgos_", "kone_"]:
		sfx[pre + "btn"] = sfx["relay"]
		sfx[pre + "start"] = sfx["start"]
		sfx[pre + "motor"] = sfx["motor"]
		sfx[pre + "brake"] = sfx["brake"]
	for k in sfx.keys():
		for ext in ["ogg", "wav", "mp3"]:
			var p := "res://sounds/%s.%s" % [k, ext]
			if ResourceLoader.exists(p):
				var s = load(p)
				if (k.ends_with("motor") or k == "fire") and "loop" in s:
					s.loop = true
				sfx[k] = s
				break
	oneshot = AudioStreamPlayer.new()
	oneshot.max_polyphony = 8
	add_child(oneshot)

## předpona zvuků podle namontovaného dílu (Transporta = původní nahrávky)
func _pre(k: String) -> String:
	return {NEW: "helgos_", KONE: "kone_"}.get(parts[k], "")

signal sound_played(k: String)

func play(k: String) -> void:
	sound_played.emit(k)
	oneshot.stream = sfx[k]
	oneshot.play()

func _to_wav(s: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	var b := PackedByteArray()
	b.resize(s.size() * 2)
	for i in s.size():
		b.encode_s16(i * 2, int(clamp(s[i], -1.0, 1.0) * 32000))
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = s.size()
	return w

func _gen_noise(dur: float, a: float, decay: float, vol: float) -> AudioStreamWAV:
	var n := int(dur * SR)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		y += a * (randf_range(-1, 1) - y)
		s[i] = y * pow(1.0 - float(i) / n, decay) * vol / sqrt(a) * 0.6
	return _to_wav(s)

func _gen_relay() -> AudioStreamWAV:
	var n := int(0.18 * SR)
	var s := PackedFloat32Array()
	s.resize(n)
	for c in [0, int(0.07 * SR)]:
		for i in int(0.03 * SR):
			s[c + i] += randf_range(-1, 1) * pow(1.0 - i / (0.03 * SR), 4) * 0.8
	return _to_wav(s)

func _gen_rattle() -> AudioStreamWAV:
	var n := int(0.9 * SR)
	var s := PackedFloat32Array()
	s.resize(n)
	for k in 12:
		var c := int((k * 0.065 + randf() * 0.02) * SR)
		for i in int(0.025 * SR):
			if c + i < n:
				s[c + i] += randf_range(-1, 1) * pow(1.0 - i / (0.025 * SR), 3) * 0.5
	return _to_wav(s)

func _gen_crackle() -> AudioStreamWAV:
	var n := SR * 2
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		y += 0.05 * (randf_range(-1, 1) - y)
		s[i] = y * 1.5
	for k in 60:
		var c := randi() % (n - 300)
		for i in 200:
			s[c + i] += randf_range(-1, 1) * (1.0 - i / 200.0) * 0.6
	return _to_wav(s, true)

func _gen_ding() -> AudioStreamWAV:
	var n := int(1.0 * SR)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / SR
		s[i] = (sin(TAU * 880 * t) * (1.0 if t < 0.35 else 0.0) + sin(TAU * 698 * t) * (1.0 if t >= 0.35 else 0.0)) * exp(-fmod(t, 0.35) * 5) * 0.3
	return _to_wav(s)

func _gen_buzz() -> AudioStreamWAV:
	var n := int(0.5 * SR)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		s[i] = (0.25 if fmod(i * 100.0 / SR, 1.0) < 0.5 else -0.25)
	return _to_wav(s)

func _gen_motor() -> AudioStreamWAV:
	var n := SR * 2
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / SR
		var saw := fmod(t * 50.0, 1.0) * 2 - 1 + 0.6 * (fmod(t * 100.0, 1.0) * 2 - 1)
		y += 0.15 * (saw - y)
		var tick := 0.0
		var ph := fmod(t, 0.5)
		if ph < 0.01:
			tick = randf_range(-1, 1) * (1.0 - ph / 0.01) * 0.3
		s[i] = y * 0.45 + randf_range(-0.03, 0.03) + tick
	return _to_wav(s, true)

# ---------------------------------------------------------------- požár
func _particles(amount: int, life: float, c0: Color, c1: Color, sz: float, vel: float, add: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.direction = Vector3.UP
	p.spread = 15
	p.gravity = Vector3(0, 0.5, 0)
	p.initial_velocity_min = vel * 0.5
	p.initial_velocity_max = vel
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(sz, sz)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	p.color_ramp = g
	return p

var m_scorch: StandardMaterial3D
var m_char: StandardMaterial3D

func _index_burnables() -> void:
	m_scorch = mat(Color(0.25, 0.18, 0.12))
	m_char = mat(Color(0.05, 0.045, 0.04))
	m_char.roughness = 1.0
	var all: Array = []
	_collect_meshes(self, all)
	for mi in all:
		if cabin.is_ancestor_of(mi) or player.is_ancestor_of(mi):
			continue
		var f := int(floor(mi.global_position.y / H + 0.01))
		if not burn_by_floor.has(f):
			burn_by_floor[f] = []
		burn_by_floor[f].append(mi)

func _fire_floors() -> String:
	var a := []
	for fr in fires:
		var t := fl(fr.floor)
		if not t in a:
			a.append(t)
	return ", ".join(a)

func start_fire(pos = null, floor_i := -1) -> void:
	if fires.size() >= 6:
		return
	if floor_i < 0:
		floor_i = randi_range(GROUND, N - 1)
	if pos == null:
		pos = Vector3(randf_range(-6, 48), 0, randf_range(9.5, 12)) if randf() < 0.7 else Vector3(randf_range(1.5, 6) + 14.0 * randi_range(0, SECTIONS - 1), 0, randf_range(2, 7))
	var node := Node3D.new()
	node.position = Vector3(pos.x, floor_i * H, pos.z)
	add_child(node)
	var flame := _particles(40, 0.9, Color(1, 0.8, 0.2), Color(0.8, 0.1, 0, 0), 0.5, 1.2, true)
	flame.name = "F"
	node.add_child(flame)
	var smoke := _particles(25, 3.0, Color(0.2, 0.2, 0.2, 0.7), Color(0.4, 0.4, 0.4, 0), 0.9, 0.6, false)
	smoke.position.y = 0.6
	node.add_child(smoke)
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.5, 0.1)
	l.light_energy = 2
	l.omni_range = 5
	l.position.y = 0.6
	l.name = "L"
	node.add_child(l)
	var a := Area3D.new()
	a.position.y = 0.5
	node.add_child(a)
	shape(a, Vector3(1.2, 1.2, 1.2), Vector3.ZERO)
	a.set_meta("act", ["fire", node])
	a.set_meta("hint", "Oheň – uhasit")
	var snd := AudioStreamPlayer3D.new()
	snd.stream = sfx["fire"]
	snd.unit_size = 4
	snd.autoplay = true
	node.add_child(snd)
	fires.append({"node": node, "floor": floor_i, "t": 0.0})
	if _old_school():
		say("HOŘÍ! Požár v patře %s. Stará Transporta ale jede dál – vezmi hasicí přístroj!" % fl(floor_i), 7)
	else:
		if moving:
			_emergency_stop()
		say("HOŘÍ! Požár v patře %s. Moderní řízení výtah vypnulo. Vezmi hasicí přístroj!" % fl(floor_i), 7)

## oheň roste, okolí černá a hořlavé věci se rozpadají
func _burn_step(fr: Dictionary) -> void:
	fr.t += 1.0
	var radius: float = min(1.0 + fr.t * 0.08, 7.0)
	var node: Node3D = fr.node
	var flame: CPUParticles3D = node.get_node("F")
	flame.emission_sphere_radius = min(0.35 + fr.t * 0.02, 1.6)
	flame.amount = int(min(40 + fr.t, 120))
	if int(fr.t) % 2 != 0:
		return
	var c := node.global_position
	for ff in [fr.floor, fr.floor + 1]:
		var r: float = radius if ff == fr.floor else radius * 0.5
		var lst: Array = burn_by_floor.get(ff, [])
		for mi in lst:
			if not is_instance_valid(mi) or not mi.is_visible_in_tree():
				continue
			var d: float = mi.global_position.distance_to(c)
			if d > r:
				continue
			var st: int = mi.get_meta("burnt", 0)
			if st == 0:
				F.release(mi)
				mi.set_meta("burnt", 1)
				mi.material_override = m_scorch
			elif st == 1 and d < r - 1.0:
				mi.set_meta("burnt", 2)
				mi.material_override = m_char
			elif st == 2 and randf() < 0.12:
				var body: Node = mi.get_parent()
				if body is StaticBody3D and body.has_meta("burnable"):
					_debris([body])
					body.queue_free()
	# šíření
	if int(fr.t) % 30 == 0 and randf() < 0.6:
		if randf() < 0.5 and fr.floor + 1 < N:
			start_fire(Vector3(c.x + randf_range(-1, 1), 0, c.z), fr.floor + 1)   # kouř a plameny stoupají nahoru
		else:
			start_fire(Vector3(clampf(c.x + randf_range(-3, 3), -6.5, 14.0 * SECTIONS - 7.5), 0, clampf(c.z + randf_range(-2, 2), 1.2, 12.2)), fr.floor)

func _freefall() -> void:
	if moving:
		_emergency_stop()
	stuck = false
	falling = true
	fall_v = 0.0
	fall_from = cabin.position.y
	play("brake")
	say("Cvak… cvak… CVAK! Brzda povolila – kabina se řítí volným pádem dolů!!!", 4)

func _crash() -> void:
	falling = false
	crashed = true
	health = 0
	play("door")
	play("brake")
	_modern_mats()
	for k in ["light", "panel", "gate"]:
		_destroy(k)
	if escape_glass.visible:
		_shards(escape_glass)
		escape_glass.visible = false
	player.velocity.y = 2.0
	if fall_from > 6 * H or parts["motor"] == GONE:
		start_fire(Vector3(1.6, 0, 1.6), 0)   # rozbitá kabina na dně jiskří a chytne sklep
	say("OBROVSKÁ RÁNA o dno šachty! Přežil jsi, ale výtah je na kusy. Vylez oknem, oprav ho v rozvaděči a namontuj nové díly z dílny údržbáře u strojovny.", 7)

func _emergency_stop() -> void:
	moving = false
	motor.stop()
	play("brake")

# ---------------------------------------------------------------- logic
func at_floor(f: int) -> bool:
	return not moving and not stuck and abs(cabin.position.y - f * H) < 0.02

func _part_key(act: Array) -> String:
	match act[0]:
		"door": return "door:%d" % act[1]
		"gate": return "gate"
		"go", "stop": return "panel"
		"call": return "ind:%d" % act[1]
		"repair": return "control"
		"motor": return "motor"
		"light": return "light"
	return ""

func _part_name(k: String, st: int) -> String:
	return "%s – %s" % [MODELS.get(st, "?"), KIND_LABEL[_kind(k)]]

func _old_school() -> bool:
	# Transporta: stará relé a motor s převodovkou vydrží i poškození a požár
	return parts["motor"] == OLD and parts["control"] == OLD

func _escape() -> void:
	if escape_glass.visible:
		_shards(escape_glass)
		escape_glass.visible = false
		play("door")
		say("Zabereš za rám a urveš drátěné sklo! Střepy padají do šachty. Teď můžeš prolézt.", 5)
		return
	if moving or falling:
		say("Za jízdy ven nelez!")
		return
	var f := clampi(roundi(cabin.position.y / H), 0, N - 1)
	if absf(cabin.position.y - f * H) < 0.05 and fires.size() == 0 and not stuck:
		say("Kabina stojí v patře – na to jsou dveře.")
		return
	player.global_position = Vector3(0, f * H + 0.05, 2.2)
	player.velocity = Vector3.ZERO
	say("Prolezl jsi rozbitým oknem, po vodítkách šachty ses dostal k dveřím a odjistil je zevnitř. Jsi v patře %s. Utíkej po schodech!" % fl(f), 6)

## nástroj (F / pravé tlačítko / tlačítko na mobilu): klíč má přednost před sekerou
func _on_tool(act: Array) -> void:
	if has_lighter:
		var p: Vector3 = player.ray.get_collision_point() if player.ray.is_colliding() else player.global_position - player.global_transform.basis.z * 1.5
		var fi := clampi(int(floor((player.global_position.y + 0.3) / H)), 0, N)
		start_fire(Vector3(p.x, 0, p.z), fi)
		return
	var k := _part_key(act)
	if has_wrench:
		if k != "":
			_wrench_part(k)
		else:
			say("Klíčem tady není co povolit.")
	elif has_axe:
		if act[0] == "escape":
			_escape()
		elif act[0] in ["door", "gate", "go", "call", "stop", "repair", "motor", "light"]:
			_hit(act)
		else:
			say("Sekáš do prázdna.")
	else:
		say("Nemáš nástroj – sekera a klíč visí v přízemí u výtahu.")

func _on_act(act: Array) -> void:
	if act[0] == "lift":
		act[1].handle(act[2], act[3])
		return
	if act[0] == "escape":
		_escape()
		return
	if act[0] in ["motor", "light"]:
		say("Tohle se jen tak nepoužívá – s klíčem nebo sekerou zmáčkni NÁSTROJ (F / pravé tlačítko).")
		return
	if act[0] == "call" and parts["ind:%d" % act[1]] == GONE:
		say("Přivolávač tu chybí – každé patro se musí osadit ručně (krabice v dílně údržbáře u strojovny).")
		return
	if act[0] in ["go", "stop"] and parts["panel"] == GONE:
		say("Panel je demontovaný, z díry trčí dráty.")
		return
	match act[0]:
		"call":
			play(_pre("ind:%d" % act[1]) + "btn" if _pre("ind:%d" % act[1]) != "" else "relay")
			if moving:
				say("Výtah už jede – svítí OBSAZENO.")
			elif at_floor(act[1]):
				if parts["door:%d" % act[1]] == KONE:
					_auto_open(act[1])
				else:
					say("Výtah tu stojí. Otevři dveře.")
			else:
				start(act[1])
		"go":
			play(_pre("panel") + "btn" if _pre("panel") != "" else "relay")
			if stuck:
				say("Tlačítko nereaguje… kabina uvízla.")
			elif not moving and not at_floor(act[1]):
				start(act[1])
		"stop":
			play(_pre("panel") + "btn" if _pre("panel") != "" else "relay")
			var now := Time.get_ticks_msec() / 1000.0
			stop_times.append(now)
			while stop_times.size() > 0 and now - stop_times[0] > 3.0:
				stop_times.pop_front()
			if stop_times.size() >= 4 and not falling and cabin.position.y > 0.5:
				stop_times.clear()
				_freefall()
				return
			if moving:
				_emergency_stop()
				health = max(health - 4, 0)
				say("STOP! Prudké zabrzdění mezi patry, kabina se otřese. (opotřebení +)", 5)
		"door":
			var f: int = act[1]
			if parts["door:%d" % f] == GONE:
				say("Dveře chybí – zeje tu díra do šachty!")
				return
			if not at_floor(f):
				play("buzz")
				say("Dveře nejdou otevřít – kabina tu není, zámek drží.")
				return
			if parts["door:%d" % f] == KONE:
				if door_open[f]:
					_auto_close()
				else:
					_auto_open(f)
				return
			door_open[f] = not door_open[f]
			var tw := create_tween()
			tw.tween_property(doors[f], "rotation:y", -1.75 if door_open[f] else 0.0, 0.7).set_trans(Tween.TRANS_SINE)
			if door_open[f]:
				play("door")
				say("Zabereš za kliku, těžké dveře s drátěným sklem zaskřípou.")
			else:
				tw.tween_callback(play.bind("door"))
				say("Zavírač dveře přitáhne – BOUCH!")
		"gate":
			if moving or stuck:
				return
			if parts["gate"] == NEW:
				say("Mříž tu už není – kabinu hlídá moderní světelná závora.")
				return
			if parts["gate"] == KONE:
				_kone_cab(not cab_kone_open)
				return
			if parts["gate"] == GONE:
				say("Kabina je bez mříže – tak jako u spousty Transport, Helgosů i KONE. Výtah jede i tak, jen se nedotýkej šachty za jízdy!", 5)
				return
			gate_open = not gate_open
			play("gate")
			gate_shape.disabled = gate_open
			# když je mříž shrnutá, „chytá“ se jen u boku, ať jde sáhnout na dveře
			gate_area.position.x = 0.6 if gate_open else 0.0
			gate_area_box.size.x = 0.2 if gate_open else 1.36
			var tw := create_tween().set_parallel()
			tw.tween_property(gate_mesh, "scale:x", 0.08 if gate_open else 1.0, 0.5)
			tw.tween_property(gate_mesh, "position:x", 0.62 if gate_open else 0.0, 0.5)
			say("Mříž se s rachotem shrne do strany." if gate_open else "Řinč-řinč… zatáhneš mříž, kontakt cvakne.")
		"fdoor":
			var fd: Array = flat_doors[act[1]]
			fd[1] = not fd[1]
			var ang: float = fd[2] if fd.size() > 2 else -1.5
			create_tween().tween_property(fd[0], "rotation:y", ang if fd[1] else 0.0, 0.5)
			play("door")
		"drop":
			_drop()
		"drink":
			play("enter")
			say({"Kofola": "Glo glo… Kofola! Když ji miluješ, není co řešit.", "pivo Plzeň": "Lok plzeňského. Ale za řízení výtahu raději ne!", "mléko": "Studené mléko z lednice. Mňam.", "džus": "Pomerančový džus – vitamíny pro údržbáře.", "Vinea": "Vinea – bublinky jako za starých časů.", "minerálka": "Mattoni, osvěžení po šroubování."}.get(act[1], "Napil ses."), 4)
		"take":
			if carry:
				say("Ruce máš plné – nejdřív díl odlož.")
			else:
				_set_carry({"kind": act[1], "mod": act[2]})
				say("Bereš z dílny údržbáře: %s." % _kind_name(act[1], act[2]))
		"pickup":
			if carry:
				say("Ruce máš plné.")
			else:
				_set_carry({"kind": act[1], "mod": act[2]})
				act[3].queue_free()
				say("Zvedáš: %s." % _kind_name(act[1], act[2]))
		"wrench":
			has_lighter = false
			has_wrench = not has_wrench
			say("Bereš montážní klíč. Teď můžeš výtah rozebírat po dílech a montovat moderní náhrady." if has_wrench else "Vracíš nářadí.", 5)
		"lighter":
			has_lighter = not has_lighter
			if has_lighter:
				has_axe = false
				has_wrench = false
			say("Bereš zapalovač. NÁSTROJ (F / pravé tlačítko) = zapálit oheň tam, kam se díváš. Požár vznikne jen když ho zapálíš ty." if has_lighter else "Vracíš zapalovač.", 6)
		"axe":
			has_lighter = false
			has_axe = not has_axe
			say("Sundáš ze zdi požární sekeru. Teď můžeš do výtahu sekat (zpátky ji vrátíš tady)." if has_axe else "Vrátíš sekeru na místo.")
		"rebuild":
			if fires.size() > 0:
				say("Nejdřív uhas požár!")
				return
			style = (style + 1) % STYLES.size()
			m_frame.albedo_color = STYLES[style][1]
			F.sync(m_frame)
			var tex: ImageTexture = m_mesh.albedo_texture
			var img := tex.get_image()
			for i in 32:
				for t in 3:
					img.set_pixel(i, t, STYLES[style][2])
					img.set_pixel(t, i, STYLES[style][2])
			tex.update(img)
			for pair in door_glass:
				for gm in pair:
					gm.visible = true
			health = 100
			play("relay")
			say("Rekonstrukce hotová: %s. Výtah má nové sklo a je jako nový." % STYLES[style][0], 5)
		"ext":
			if has_ext:
				say("Jeden hasičák už neseš.")
			else:
				has_ext = true
				ext_charge = 3
				say("Sundáš ze zdi hasicí přístroj (vystačí na 3 ohně).")
		"fire":
			if not has_ext:
				say("Holýma rukama to neuhasíš! Hasicí přístroj visí u každých dveří výtahu.")
				return
			play("spray")
			var node: Node3D = act[1]
			for fr in fires:
				if fr.node == node:
					fires.erase(fr)
					break
			node.queue_free()
			ext_charge -= 1
			if ext_charge <= 0:
				has_ext = false
			if fires.size() > 0:
				say("Pšššš! Jeden oheň je uhašený, ale hoří ještě v patře %s!" % _fire_floors(), 5)
			else:
				say("Pšššš! Všechno je uhašené. Zůstala jen černá spáleniště. Výtah oprav v rozvaděči.", 6)
		"repair":
			if fires.size() > 0:
				say("Nejdřív uhas požár!")
			elif repairing:
				pass
			elif health >= 100:
				say("V rozvaděči všechno cvaká, jak má. Výtah je v pořádku.")
			else:
				repairing = true
				play("relay")
				say("Vyměňuješ pojistky a čistíš stykače…", 3)
				await get_tree().create_timer(3.0).timeout
				health = 100
				crashed = false
				escape_glass.visible = true
				repairing = false
				play("relay")
				say("Hotovo! Výtah je opravený.")

func _hit(act: Array) -> void:
	play("door")
	health = max(health - 10, 0)
	var k := _part_key(act)
	if act[0] == "door":
		var pair: Array = door_glass[act[1]]
		if parts[k] != GONE and (pair[0].visible or pair[1].visible):
			for gm in pair:
				_shards(gm)
				gm.visible = false
			say("PRÁSK! Drátěné sklo se roztříští a střepy letí na zem.")
		elif _destroy(k):
			say("Dveře se utrhnou z pantů a s rachotem padají na zem!")
		else:
			say("Tady už nic není.")
	elif k == "motor" and _destroy(k):
		if cabin.position.y > 0.5 and not falling:
			_freefall()
			say("Rozsekl jsi motor! Kladka se volně roztočí, lana sviští – kabina padá dolů!", 5)
		else:
			say("Motor je na kusy.")
	elif k != "" and _destroy(k):
		var nm := _part_name(k, parts_prev.get(k, OLD))
		say("KŘACH! %s se rozpadá a kusy padají na zem." % (nm.substr(0, 1).to_upper() + nm.substr(1)), 5)
	else:
		say("Sekáš do prázdna – tady už nic není.")
	if moving and randf() < 0.4:
		_breakdown()
	if health <= 0:
		say("Výtah je úplně zničený. Oprav ho v rozvaděči nebo přines nové díly z dílny údržbáře u strojovny.", 5)

# ---------------------------------------------------------------- fyzikální úlomky (ragdoll)
var debris: Array = []

func _part_nodes(k: String) -> Array:
	if k.begins_with("door:"):
		var f := int(k.split(":")[1])
		return [doors[f].get_child(0), kone_doors[f][0]]
	if k.begins_with("ind:"):
		var f2 := int(k.split(":")[1])
		return [busy_lamps[f2], call_btns[f2]]
	match k:
		"gate": return [gate_mesh]
		"panel":
			var a: Array = [cab_lamp]
			for b in cab_btns:
				a.append(b.get_parent())
			return a
		"light": return [light_panel]
		"motor": return motor_nodes + [wheel]
		"control": return [control_box]
		"ind": return []
	return []

func _collect_meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D and n.is_visible_in_tree():
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)

func _spawn_body(mesh: Mesh, m: Material, xf: Transform3D, size: Vector3) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 2          # hráč úlomky neblokují, ale padají na podlahu
	rb.collision_mask = 1 | 2
	add_child(rb)
	rb.global_transform = xf
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	rb.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(max(size.x, 0.03), max(size.y, 0.03), max(size.z, 0.03))
	cs.shape = bs
	rb.add_child(cs)
	rb.mass = clampf(size.x * size.y * size.z * 400.0, 0.2, 60.0)
	var away: Vector3 = (xf.origin - player.global_position)
	away.y = 0
	rb.apply_central_impulse((away.normalized() * 1.5 + Vector3(randf_range(-1, 1), randf_range(0, 1.5), randf_range(-1, 1))) * rb.mass)
	rb.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * rb.mass * 0.3)
	debris.append(rb)
	while debris.size() > 160:
		var old = debris.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	return rb

func _debris(nodes: Array) -> void:
	var meshes: Array = []
	for n in nodes:
		_collect_meshes(n, meshes)
	for mi in meshes:
		var sz: Vector3 = mi.get_aabb().size * mi.global_transform.basis.get_scale()
		_spawn_body(mi.mesh, mi.material_override, mi.global_transform.orthonormalized(), sz)

func _shards(mi: MeshInstance3D) -> void:
	if not mi.is_visible_in_tree():
		return
	var sz: Vector3 = mi.get_aabb().size
	for i in 10:
		var bm := BoxMesh.new()
		var piece := Vector3(sz.x * randf_range(0.15, 0.35), sz.y * randf_range(0.12, 0.3), 0.01)
		bm.size = piece
		var xf := mi.global_transform
		xf.origin += xf.basis * Vector3(randf_range(-0.4, 0.4) * sz.x, randf_range(-0.4, 0.4) * sz.y, 0)
		_spawn_body(bm, mi.material_override, xf, piece)

func _destroy(k: String) -> bool:
	if parts[k] == GONE:
		return false
	_modern_mats()
	_debris(_part_nodes(k))
	parts_prev[k] = parts[k]
	parts[k] = GONE
	_apply_part(k)
	return true

# ---------------------------------------------------------------- nošení dílů a sklad
var carry = null                 # {"kind": "door"/"gate"/…, "mod": OLD/NEW}
var carry_mesh: MeshInstance3D

func _kind(k: String) -> String:
	return k.split(":")[0]

func _kind_name(kind: String, mod: int) -> String:
	return "%s – %s" % [MODELS.get(mod, "?"), KIND_LABEL[kind]]

const KIND_SIZE := {
	"door": Vector3(0.45, 0.9, 0.04), "gate": Vector3(0.5, 0.7, 0.05), "panel": Vector3(0.12, 0.5, 0.03),
	"light": Vector3(0.25, 0.05, 0.25), "motor": Vector3(0.5, 0.4, 0.4), "control": Vector3(0.3, 0.45, 0.2),
	"ind": Vector3(0.2, 0.15, 0.05),
}

func _kind_mat(mod: int) -> Material:
	return mat(MODEL_COLOR[mod])

func _set_carry(c) -> void:
	carry = c
	if carry_mesh:
		carry_mesh.queue_free()
		carry_mesh = null
	if c:
		carry_mesh = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 0.3, 0.3)
		carry_mesh.mesh = bm
		carry_mesh.material_override = m_box
		var stripe := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.41, 0.06, 0.31)
		stripe.mesh = sm
		stripe.material_override = _kind_mat(c.mod)
		carry_mesh.add_child(stripe)
		carry_mesh.position = Vector3(0.35, -0.35, -0.75)
		player.cam.add_child(carry_mesh)

func _drop() -> void:
	if carry == null:
		return
	var xf: Transform3D = player.cam.global_transform
	xf.origin += -xf.basis.z * 0.8
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.4, 0.4)
	var rb := RigidBody3D.new()
	rb.collision_layer = 4          # odložené díly jdou zase zvednout
	rb.collision_mask = 1 | 2 | 4
	add_child(rb)
	rb.global_transform = xf
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m_box
	rb.add_child(mi)
	part(rb, Vector3(0.51, 0.08, 0.41), Vector3.ZERO, _kind_mat(carry.mod), false)
	shape(rb, bm.size, Vector3.ZERO)
	var name_: String = _kind_name(carry.kind, carry.mod)
	rb.set_meta("act", ["pickup", carry.kind, carry.mod, rb])
	rb.set_meta("hint", "Zvednout: " + name_)
	say("Odkládáš: %s." % name_)
	_set_carry(null)

var m_box: StandardMaterial3D

func _store() -> void:
	# dílna údržbáře vedle strojovny (nahoře u motoru): regály s krabicemi dílů
	m_box = mat(Color(0.72, 0.58, 0.38))
	var y := N * H
	var P0 = P
	P = self
	sb(Vector3(4, 0.2, 1.7), Vector3(-5, y - 0.1, -2.15), m_floor)
	sb(Vector3(4, 0.2, 1.7), Vector3(-5, y + H - 0.1, -2.15), m_wall)
	sb(Vector3(4, H, 0.1), Vector3(-5, y + H / 2, -3.0), m_wall)
	sb(Vector3(0.1, H, 1.7), Vector3(-7, y + H / 2, -2.15), m_wall)
	sb(Vector3(4, H, 0.1), Vector3(-5, y + H / 2, -1.3), m_wall)
	var l := OmniLight3D.new()
	l.position = Vector3(-5, y + 2.6, -2.1)
	l.omni_range = 4
	add_child(l)
	add_child(lbl("DÍLNA ÚDRŽBÁŘE – DÍLY VÝTAHŮ\nTransporta · Helgos · KONE", Vector3(-5, y + 2.5, -2.94), 0.004, Color(0.2, 0.2, 0.2)))
	var kinds := ["door", "gate", "panel", "light", "motor", "control", "ind"]
	var models := [OLD, NEW, KONE]
	for c in models.size():
		deco(Vector3(3.9, 0.04, 0.5), Vector3(-5, y + c * 0.6, -2.7), m_wood)    # police regálu
		for r in kinds.size():
			var a := Area3D.new()
			a.position = Vector3(-6.65 + r * 0.55, y + 0.22 + c * 0.6, -2.7)
			add_child(a)
			part(a, Vector3(0.5, 0.4, 0.4), Vector3.ZERO, m_box, true)
			part(a, Vector3(0.51, 0.08, 0.41), Vector3.ZERO, _kind_mat(models[c]), false)
			var nm := _kind_name(kinds[r], models[c])
			var lb := lbl(nm.replace(" – ", "\n"), Vector3(0, 0, 0.21), 0.0011, Color(0.1, 0.1, 0.1))
			a.add_child(lb)
			a.set_meta("act", ["take", kinds[r], models[c]])
			a.set_meta("hint", "Vzít krabici: " + nm)
	P = P0

## -2: plynové a vodní uzávěry (HUP, HUV) s potrubím
func _utilities(y: float) -> void:
	D.put(D.hup(), Vector3(-6.85, y, 0))
	var g := lbl("HUP – HLAVNÍ UZÁVĚR PLYNU", Vector3(-6.94, y + 1.75, 0.55), 0.0022, Color(0.45, 0.28, 0.0))
	g.rotation.y = PI / 2
	P.add_child(g)

## -2 v C: dílna s ponkem
func _workshop(y: float) -> void:
	P.add_child(lbl("DÍLNA", Vector3(3.5, y + 2.0, 8.88), 0.005, Color(0.2, 0.2, 0.2)))
	P.get_child(P.get_child_count() - 1).rotation.y = PI
	D.solid(D.work_bench(), Vector3(3.0, 0.9, 0.8), Vector3(3.5, y + 0.45, 8.42), true, 45)
	D.solid(D.wardrobe(), Vector3(1.2, 1.9, 0.55), Vector3(6.6, y + 0.95, 7.3), true, 45, -PI / 2)
	D.solid(D.compressor(), Vector3(0.9, 0.7, 0.4), Vector3(1.0, y + 0.35, 8.3), false, 45).get_child(1).position.y = -0.35
	D.solid(D.shelf_jars(2), Vector3(1.4, 1.8, 0.4), Vector3(-1.2, y + 0.9, 8.66), true, 40).get_child(1).position.y = -0.9
	_bike_room(y)
	var bl := OmniLight3D.new()
	bl.position = Vector3(3.5, y + 2.5, 7.0)
	bl.light_color = Color(0.9, 0.95, 1.0)
	bl.omni_range = 6
	P.add_child(bl)

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_R:
		get_tree().reload_current_scene()
	elif e is InputEventScreenTouch and e.pressed and reset_rect.has_point(e.position):
		get_tree().reload_current_scene()

var m_steel: StandardMaterial3D
var m_clear: StandardMaterial3D
var m_led: StandardMaterial3D
var m_blue: StandardMaterial3D

func _modern_mats() -> void:
	if m_steel:
		return
	m_steel = mat(Color(0.78, 0.8, 0.82))
	m_steel.metallic = 0.9
	m_steel.roughness = 0.3
	m_clear = mat(Color(0.7, 0.85, 0.95, 0.3))
	m_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_clear.roughness = 0.05
	m_led = mat(Color(0.2, 0.6, 1.0), true)
	m_led.emission_energy_multiplier = 3
	m_blue = mat(Color(0.2, 0.35, 0.6))
	m_blue.metallic = 0.5

## nastaví materiál všem meshům pod uzlem (null = vrátí původní)
func _skin(n: Node, m: Material) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			if not c.has_meta("orig"):
				c.set_meta("orig", c.material_override if c.material_override else false)      # false = vlastní barvy sítě
			var orig = c.get_meta("orig")
			c.material_override = m if m else (orig if orig is Material else null)
		_skin(c, m)

func _solid(n: Node, on: bool) -> void:
	for c in n.get_children():
		if c is CollisionShape3D and not (n is Area3D):
			c.disabled = not on
		_solid(c, on)

func _wrench_part(k: String) -> void:
	if moving or stuck:
		say("Za jízdy nic nerozebírej!")
		return
	_modern_mats()
	var st: int = parts[k]
	var kind := _kind(k)
	if st != GONE:
		if carry:
			say("Ruce máš plné – nejdřív díl odlož (POUŽÍT do prázdna).")
			return
		parts_prev[k] = st
		parts[k] = GONE
		_apply_part(k)
		_set_carry({"kind": kind, "mod": st})
		play("gate")
		say("Povoluješ šrouby… odmontováno: %s. Neseš ho v rukou. Odlož ho a přines náhradu z dílny údržbáře vedle strojovny." % _part_name(k, st), 6)
	else:
		if carry == null:
			say("Tady chybí díl. Přines ho – nové i staré díly jsou v dílně údržbáře nahoře u strojovny.", 5)
			return
		if carry.kind != kind:
			say("Tohle sem nepasuje – neseš %s." % _kind_name(carry.kind, carry.mod))
			return
		parts[k] = carry.mod
		_apply_part(k)
		play("relay")
		say("Namontováno: %s." % _part_name(k, carry.mod) + (" Vítej v 21. století!" if carry.mod == NEW else " Zpátky v roce 1974."), 5)
		_set_carry(null)

func _apply_part(k: String) -> void:
	_modern_mats()
	var st: int = parts[k]
	var here := st != GONE
	if k.begins_with("door:") or k.begins_with("ind:"):
		var f := int(k.split(":")[1])
		if k.begins_with("door:"):
			clad[f].visible = st == KONE   # KONE má šachtu zakrytou plechem – pletivo není vidět
		if k.begins_with("ind:"):
			indicators[f].visible = here
			indicators[f].modulate = {OLD: Color(1, 0.1, 0.1), NEW: Color(0.3, 0.9, 1.0), KONE: Color(1, 1, 1), GONE: Color.WHITE}[st]
			busy_lamps[f].visible = here
			call_btns[f].get_parent().visible = here
			stations[f].visible = st == NEW
			call_btns[f].get_parent().position = {OLD: Vector3(0.54, f * H + 1.27, 0.815), NEW: Vector3(0.6, f * H + 1.29, 0.822), KONE: Vector3(0.62, f * H + 1.16, 0.868), GONE: Vector3(0.54, f * H + 1.27, 0.815)}[st]
			busy_lamps[f].position = {OLD: Vector3(0.54, f * H + 1.38, 0.815), NEW: Vector3(0.6, f * H + 1.20, 0.812), KONE: Vector3(0.62, f * H + 1.30, 0.862), GONE: Vector3(0.54, f * H + 1.38, 0.815)}[st]
			indicators[f].position = {OLD: Vector3(0.66, f * H + 1.6, 0.815), NEW: Vector3(0.6, f * H + 1.45, 0.82), KONE: Vector3(0, f * H + 2.29, 0.862), GONE: Vector3(0.66, f * H + 1.6, 0.815)}[st]
			indicators[f].pixel_size = 0.0022 if st == NEW else 0.004
			call_btns[f].material_override = {OLD: m_btn_black, NEW: m_steel, KONE: m_kone, GONE: m_btn_black}[st]
			return
		var d: Node3D = doors[f].get_child(0)
		var swing := st == OLD or st == NEW
		d.visible = swing
		_solid(d, swing)
		old_leaf[f][0].visible = st == OLD
		old_leaf[f][1].visible = st == NEW
		old_leaf[f][2].visible = st == OLD
		for gm in door_glass[f]:
			gm.material_override = m_glass
			gm.visible = st == OLD
		var kn: Array = kone_doors[f]
		kn[0].visible = st == KONE
		_solid(kn[0], st == KONE)
		door_open[f] = false
		doors[f].rotation.y = 0
		kn[1][0].position.x = -0.205
		kn[1][1].position.x = 0.205
		return
	match k:
		"gate":
			gate_mesh.visible = st == OLD
			gate_shape.disabled = st != OLD or gate_open
			curtain.visible = st == NEW
			for pr in cab_kone:
				pr[0].visible = st == KONE
				pr[1].disabled = st != KONE
			for fx in cab_fix:
				fx[0].visible = st == KONE
				fx[1].disabled = st != KONE
			cab_kone_open = false
			_cab_kone_pos(0.0)
		"panel":
			for b in cab_btns:
				b.get_parent().visible = here
			cab_lamp.visible = here
			for m in cab_trims:       # celá kabina se přestrojí podle modelu panelu
				cab_trims[m][0].visible = m == (st if here else parts_prev.get("panel", OLD))
				cab_trims[m][1].visible = here and m == st
			for w in cab_walls:
				w.material_override = m_wood if st in [OLD, GONE] else m_brush
			cab_plate.text = {OLD: "ZPCHS Pardubice\nTyp: TOV\nNosnost 250 kg\n3 osoby", NEW: "HELGOS\n250 kg / 3 osoby", KONE: "KONE\n320 kg / 4 osoby", GONE: ""}[st]
			cab_plate.position.x = 0.669 if st == OLD else 0.658
			cab_plate.modulate = Color(0.5, 0.1, 0.1) if st == OLD else Color(0.6, 0.85, 1.0)
			for b in cab_btns:
				for lc in b.get_parent().get_children():
					if lc is Label3D:
						lc.modulate = Color(0.92, 0.95, 1.0) if st == KONE else Color(0.1, 0.1, 0.1)
		"light":
			if not light_panel.has_meta("orig"):
				light_panel.set_meta("orig", light_panel.material_override)
			light_panel.visible = here
			light_panel.material_override = light_panel.get_meta("orig") if st == OLD else mat(Color(0.95, 0.97, 1), true)
			light_panel.scale = Vector3(3, 1, 1) if st == KONE else Vector3.ONE
			bulb.light_color = Color(1, 0.8, 0.5) if st == OLD else Color(0.95, 0.97, 1)
		"motor":
			for n in motor_nodes:
				n.visible = here
				if n is StaticBody3D:
					_solid(n, here)
					_skin(n, {OLD: null, NEW: m_blue, KONE: m_kone, GONE: null}[st])
			wheel.visible = here
			_skin(wheel, null if st == OLD else m_steel)
			SPEED = {OLD: 1.0, NEW: 1.6, KONE: 2.2, GONE: 1.0}[st]
			motor.pitch_scale = {OLD: 1.0, NEW: 1.4, KONE: 1.8, GONE: 1.0}[st]
			motor.volume_db = 0.0 if st == OLD else -12.0
		"control":
			control_box.visible = here
			_skin(control_box, {OLD: null, NEW: mat(Color(0.92, 0.92, 0.9)), KONE: m_kone, GONE: null}[st])

# ---------------------------------------------------------------- automatické dveře KONE
func _cab_kone_pos(o: float) -> void:
	for i in 2:
		var sx := -1 if i == 0 else 1
		var x := sx * (0.21 + o * 0.35)
		cab_kone[i][0].position.x = x
		cab_kone[i][1].position.x = x

func _kone_floor(f: int, open: bool) -> void:
	if door_open[f] == open:
		return
	door_open[f] = open
	var lv: Array = kone_doors[f][1]
	var tw := create_tween().set_parallel()
	tw.tween_property(lv[0], "position:x", -0.6 if open else -0.205, 0.9)
	tw.tween_property(lv[1], "position:x", 0.6 if open else 0.205, 0.9)
	play("relay")

func _kone_cab(open: bool) -> void:
	if cab_kone_open == open:
		return
	cab_kone_open = open
	create_tween().tween_method(_cab_kone_pos, 0.0 if open else 1.0, 1.0 if open else 0.0, 0.9)

func _auto_open(f: int) -> void:
	if parts["door:%d" % f] == KONE:
		_kone_floor(f, true)
	if parts["gate"] == KONE:
		_kone_cab(true)
	if parts["door:%d" % f] == KONE or parts["gate"] == KONE:
		play("ding")

func _auto_close() -> bool:
	var any := false
	for f in N:
		if door_open[f] and parts["door:%d" % f] == KONE:
			_kone_floor(f, false)
			any = true
	if cab_kone_open:
		_kone_cab(false)
		any = true
	return any

func start(f: int) -> void:
	if falling:
		return
	if crashed:
		play("buzz")
		say("Výtah po pádu nežije. Oprav ho v rozvaděči ve strojovně.", 5)
		return
	if health <= 0 and not _old_school():
		play("buzz")
		say("VÝTAH MIMO PROVOZ – moderní elektronika po poškození odmítá jet. Oprav ho v rozvaděči.", 6)
		return
	if fires.size() > 0 and not _old_school():
		play("buzz")
		say("Při požáru moderní řízení výtah zablokovalo! Hoří v patře %s. Utíkej po schodech." % _fire_floors())
		return
	if (fires.size() > 0 or health <= 0) and _old_school():
		say("Stará Transporta se i tak rozjede – jiskří to, smrdí spálenina, ale jede!", 4)
	var closing := _auto_close()
	if true in door_open:
		play("buzz")
		say("Nic. Šachetní dveře jsou otevřené – bezpečnostní kontakt nesepnul.")
		return
	var missing := []
	for k in parts:
		if parts[k] == GONE and k != "gate":   # mříž není povinná – Transporta, Helgos i KONE jezdí i bez ní
			var t: String = KIND_LABEL[_kind(k)]
			if ":" in k:
				t += " (patro %s)" % fl(int(k.split(":")[1]))
			missing.append(t)
	if missing.size() > 0:
		play("buzz")
		say("Výtah nepojede, chybí: " + ", ".join(missing.slice(0, 5)) + (" …" if missing.size() > 5 else ""), 6)
		return
	if gate_open and parts["gate"] == OLD:
		play("buzz")
		say("Nic. Mříž v kabině není zatažená.")
		return
	target = f
	moving = true
	break_at = -1.0
	var p := 0.07 + (100.0 - health) / 250.0
	if parts["control"] == NEW:
		p *= 0.2
	if parts["motor"] == NEW:
		p *= 0.5
	if fires.size() > 0 and _old_school():
		p = min(p, 0.08)   # při požáru Transporta jezdí – relé a motor to vydrží
	if randf() < p and absf(cabin.position.y - f * H) > H:
		break_at = lerpf(cabin.position.y, f * H, randf_range(0.3, 0.7))
	if closing:
		moving = false
		await get_tree().create_timer(1.0).timeout
		moving = true
	play(_pre("motor") + "start")
	motor.stream = sfx[_pre("motor") + "motor"]
	get_tree().create_timer(1.0).timeout.connect(_motor_on)

func _motor_on() -> void:
	if moving:
		motor.play()

func _breakdown() -> void:
	_emergency_stop()
	stuck = true
	health = max(health - 8, 0)
	say("Rána, cvaknutí… a ticho. PORUCHA! Kabina uvízla mezi patry, žárovka bliká.", 6)
	await get_tree().create_timer(randf_range(5.0, 9.0)).timeout
	if (fires.size() > 0 or health <= 0) and not _old_school():
		stuck = false
		return
	stuck = false
	moving = true
	play("start")
	get_tree().create_timer(0.8).timeout.connect(_motor_on)
	say("Něco ve strojovně naskočilo a kabina se škubnutím rozjede dál.")

func _tick() -> void:
	if fires.size() > 0:
		for fr in fires.duplicate():
			_burn_step(fr)
		health = max(health - fires.size() * 0.5, 0)

func _physics_process(delta: float) -> void:
	if falling:
		fall_v = min(fall_v + 14.0 * delta, 22.0)
		var prevf := cabin.position.y
		cabin.position.y = max(cabin.position.y - fall_v * delta, 0.0)
		wheel.rotation.x += (cabin.position.y - prevf) * 2.1
		player.shake = true
		if cabin.position.y <= 0.0:
			_crash()
	elif moving:
		var ty := target * H
		var prev := cabin.position.y
		cabin.position.y = move_toward(cabin.position.y, ty, SPEED * delta * (0.6 if health <= 0 else 1.0))
		wheel.rotation.x += (cabin.position.y - prev) * 2.1
		if break_at >= 0 and absf(cabin.position.y - break_at) <= SPEED * delta:
			break_at = -1.0
			_breakdown()
		elif is_equal_approx(cabin.position.y, ty):
			moving = false
			motor.stop()
			play(_pre("motor") + "brake")
			say("Zabrzdění – patro %s. Kabina se ještě zhoupne na lanech." % fl(target))
			_auto_open(target)
	# lana a závaží
	var cy := cabin.position.y
	var top := N * H + 0.8
	counterweight.position = Vector3(0, (N - 1) * H + 1.2 - cy, -0.95)
	rope_cab.position = Vector3(0, (cy + 2.45 + top) / 2, -0.04)
	rope_cab.scale.y = top - cy - 2.45
	var cwt := counterweight.position.y + 0.6
	rope_cw.position = Vector3(0, (cwt + top) / 2, -0.93)
	rope_cw.scale.y = top - cwt
	var fls := fl(clampi(roundi(cy / H), 0, N - 1))
	for i in indicators:
		i.text = fls
	for l in busy_lamps:
		_set_mat(l, m_lamp_on if (moving or stuck) else m_lamp_off)
	_set_mat(cab_lamp, m_lamp_on if (moving or stuck) else m_lamp_off)
	for f in N:
		var pm: int = parts["panel"]
		_set_mat(cab_btns[f], (m_btn_lit if pm == OLD else m_led) if ((moving or stuck) and f == target) else (m_steel if pm == NEW else (m_kone if pm == KONE else m_btn_black)))
	var inside: bool = absf(player.position.x) < 0.7 and absf(player.position.z) < 0.7 and absf(player.position.y - cy) < 1.0
	player.shake = moving and inside
	if inside != was_inside and not moving:
		if inside:
			play("enter")
		was_inside = inside

## kreslí se jen to, co může být z místa kamery vidět (fast.gd)
func _floor_cull() -> void:
	F.update()

func _set_mat(mi: GeometryInstance3D, m: Material) -> void:
	if mi.material_override != m:
		mi.material_override = m

# ---------------------------------------------------------------- plynulost
var fps_shown := 60
var fps_t := 0.0
var slow_s := 0

## telefon: 3D se počítá nejvýš v 720p (ovládání a texty zůstávají ostré)
func _quality() -> void:
	if OS.has_feature("mobile"):
		var h: float = minf(get_window().size.x, get_window().size.y)
		get_viewport().scaling_3d_scale = clampf(720.0 / maxf(h, 1.0), 0.45, 1.0)

## když je hra i tak pomalá, sama ubírá rozlišení
func _adapt(delta: float) -> void:
	fps_t += delta
	if fps_t < 1.0:
		return
	fps_t = 0.0
	fps_shown = int(Engine.get_frames_per_second())
	if not OS.has_feature("mobile"):
		return
	slow_s = slow_s + 1 if fps_shown < 40 else 0
	if slow_s >= 3:
		slow_s = 0
		var vp := get_viewport()
		vp.scaling_3d_scale = maxf(vp.scaling_3d_scale * 0.85, 0.35)

func _process(delta: float) -> void:
	_floor_cull()
	if XMAS and xmas_lights.size() > 0:
		var tt := Time.get_ticks_msec() / 333
		for i in xmas_lights.size():
			xmas_lights[i].visible = ((i + tt) % 3) != 0
		xmas_star.scale = Vector3.ONE * (1.0 + 0.2 * sin(Time.get_ticks_msec() / 160.0))
	if joy_knob:
		joy_knob.position = player.joy_center + player.touch_move * 90 - Vector2(50, 50)
	var c: Object = player.looked_at()
	var ht: String = ("[E] " + c.get_meta("hint")) if c else ""
	if has_lighter:
		ht += "   [F] zapálit"
	elif c and (has_axe or has_wrench):
		ht += "   [F] " + ("šroubovat" if has_wrench else "sekat")
	hint.text = ht
	if tool_btn:
		tool_btn.visible = has_axe or has_wrench or has_lighter
		player.tool_rect = Rect2(tool_btn.position, tool_btn.size) if tool_btn.visible else Rect2()
		tool_lbl.text = "ZAPÁLIT" if has_lighter else ("ŠROUBOVAT" if has_wrench else "SEKAT")
	if msg_time > 0:
		msg_time -= delta
		if msg_time <= 0:
			msg.text = ""
	# blikání žárovky při poruše / poškození
	if parts["light"] == GONE:
		bulb.light_energy = 0.0
	elif parts["light"] == NEW:
		bulb.light_energy = 1.3
	elif stuck or health < 40 or fires.size() > 0:
		bulb.light_energy = 0.8 if randf() > 0.15 else 0.05
	else:
		bulb.light_energy = 0.8
	for fr in fires:
		var fll: OmniLight3D = fr.node.get_node("L")
		fll.light_energy = randf_range(1.5, 2.6)
	_adapt(delta)
	var st := "Stav výtahu: %d %%   ·   %d FPS" % [int(health), fps_shown]
	if health <= 0:
		st += "  ✖ MIMO PROVOZ"
	if fires.size() > 0:
		st += "\n🔥 POŽÁR – patro %s (%d ohňů)" % [_fire_floors(), fires.size()]
	if has_ext:
		st += "\nNeseš hasicí přístroj (%d×)" % ext_charge
	if has_lighter:
		st += "\nNeseš zapalovač 🔥"
	if has_axe:
		st += "\nNeseš sekeru 🪓"
	if has_wrench:
		st += "\nNeseš montážní klíč 🔧"
	if carry:
		st += "\nV rukou: " + _kind_name(carry.kind, carry.mod)
	var cnt := {OLD: 0, NEW: 0, KONE: 0, GONE: 0}
	for k in parts:
		cnt[parts[k]] += 1
	if cnt[OLD] < parts.size():
		st += "\nDíly: Transporta %d · Helgos %d · KONE %d · chybí %d" % [cnt[OLD], cnt[NEW], cnt[KONE], cnt[GONE]]
	status.text = st
