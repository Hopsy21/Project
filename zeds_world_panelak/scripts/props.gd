extends Node3D
## Oživlé předměty. Občas v domě něco ožije — pozná se podle očí a zvuku.
## Zneškodní se sekerou.

## ALIVER oživuje techniku — kánon Edice 2.5, odd. 1.
## Každý tvor má vlastní model ve složce zive/.
const DRUHY := ["pracka_oziva", "televize_oziva", "lednice_oziva", "radio_oziva",
	"sporak_oziva", "vysavac_oziva", "radiator_oziva", "telefon_ozivy",
	"kabely_cipy_ozivle", "ventilace_oziva", "potrubi_ozivle", "kohoutek_ozivy",
	"zarivka_oziva", "rozvadec_ozivy", "schranky_ozivle", "zidle_oziva",
	"berusky_toxicke"]
const CESTA := "res://assets/models/zive/%s.glb"

var zvuk: Node
var hrac: CharacterBody3D
var _cas_do_dalsiho := 40.0

func _process(delta: float) -> void:
	_cas_do_dalsiho -= delta
	if _cas_do_dalsiho <= 0.0:
		_cas_do_dalsiho = randf_range(45.0, 140.0)
		_oziv()

func _oziv() -> void:
	if hrac == null:
		return
	var druh: String = DRUHY[randi() % DRUHY.size()]
	var scn := load(CESTA % druh) as PackedScene
	if scn == null:
		return
	var model: Node3D = scn.instantiate()

	var p := preload("res://scripts/prop_alive.gd").new()
	p.zvuk = zvuk
	p.hrac = hrac
	add_child(p)
	p.add_child(model)
	# objeví se kousek za hráčem, v jeho patře
	var uhel := randf() * TAU
	p.global_position = hrac.global_position \
		+ Vector3(cos(uhel) * randf_range(5.0, 11.0), 0, sin(uhel) * randf_range(5.0, 11.0))
	p.global_position.y = ZWConfig.floor_y(ZWConfig.y_to_floor(hrac.global_position.y))
