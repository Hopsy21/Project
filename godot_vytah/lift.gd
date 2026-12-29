extends Node3D
## Funkční výtah pro vchody B, C, D (Transporta TOV 250 – zjednodušená logika).
## Staví se do vlastního uzlu v sekci; šachta je v x=0, dveře na z=0.78.

var M: Node                 # main.gd
var letter := "B"
var kind := "transporta"     # transporta / service (C – rekonstrukce) / kone (D)
var service := false
var panels: Array = []      # KONE: [left, right] pro každé patro
var cabin: AnimatableBody3D
var doors: Array = []       # [pivot, open]
var inds: Array = []
var lamps: Array = []
var cab_lamp: MeshInstance3D
var motor: AudioStreamPlayer3D
var target := 0
var moving := false
const SPEED := 1.1

func build(main: Node, l: String, k := "transporta") -> void:
	M = main
	letter = l
	kind = k
	service = kind == "service"
	var kone := kind == "kone"
	M._modern_mats()
	var wallm: Material = M.m_kone_dark if kone else M.m_mesh
	var N: int = M.N
	var H: float = M.H
	var sh := N * H
	var oldP = M.P
	M.P = self
	M.sb(Vector3(0.05, sh, 1.95), Vector3(-0.8, sh / 2, -0.2), wallm)
	M.sb(Vector3(0.05, sh, 1.95), Vector3(0.8, sh / 2, -0.2), wallm)
	M.sb(Vector3(1.6, sh, 0.05), Vector3(0, sh / 2, -1.17), wallm)
	for x in [-0.8, 0.8]:
		for z in [-1.17, 0.78]:
			M.sb(Vector3(0.07, sh, 0.07), Vector3(x, sh / 2, z), M.m_frame)
	M.sb(Vector3(1.7, 0.2, 2.1), Vector3(0, sh + 0.1, -0.25), M.m_floor)
	M.sb(Vector3(0.04, sh, 0.04), Vector3(-0.3, sh / 2, -0.95), M.m_grey)
	M.sb(Vector3(0.04, sh, 0.04), Vector3(0.3, sh / 2, -0.95), M.m_grey)
	for f in N:
		var y := f * H
		M.sb(Vector3(0.38, H, 0.04), Vector3(-0.6, y + H / 2, 0.78), wallm)
		M.sb(Vector3(0.38, H, 0.04), Vector3(0.6, y + H / 2, 0.78), wallm)
		M.sb(Vector3(0.82, H - 2.1, 0.04), Vector3(0, y + 2.1 + (H - 2.1) / 2, 0.78), wallm)
		if kone:
			var pr: Array = []
			for sx in [-1, 1]:
				var pb := StaticBody3D.new()
				pb.position = Vector3(sx * 0.205, y + 1.05, 0.82)
				add_child(pb)
				M.part(pb, Vector3(0.41, 2.1, 0.04), Vector3.ZERO, M.m_kone, true)
				pb.set_meta("act", ["lift", self, "call", f])
				pb.set_meta("hint", "KONE – automatické dveře (přivolat)")
				pr.append(pb)
			panels.append(pr)
			doors.append([null, false])
		else:
			# hnědé dveře s drátěným sklem
			var pv := Node3D.new()
			pv.position = Vector3(-0.41, y, 0.82)
			add_child(pv)
			var d := StaticBody3D.new()
			pv.add_child(d)
			M.shape(d, Vector3(0.82, 2.1, 0.05), Vector3(0.41, 1.05, 0))
			M.part(d, Vector3(0.82, 0.12, 0.06), Vector3(0.41, 0.06, 0), M.m_frame, false)
			M.part(d, Vector3(0.82, 0.1, 0.06), Vector3(0.41, 2.05, 0), M.m_frame, false)
			M.part(d, Vector3(0.08, 2.1, 0.06), Vector3(0.04, 1.05, 0), M.m_frame, false)
			M.part(d, Vector3(0.08, 2.1, 0.06), Vector3(0.78, 1.05, 0), M.m_frame, false)
			M.part(d, Vector3(0.66, 0.9, 0.06), Vector3(0.41, 0.6, 0), M.m_frame, false)
			M.part(d, Vector3(0.66, 0.95, 0.02), Vector3(0.41, 1.5, 0), M.m_glass, false)
			M.part(d, Vector3(0.05, 0.2, 0.1), Vector3(0.7, 1.0, 0.03), M.m_btn, false)
			d.set_meta("act", ["lift", self, "door", f])
			d.set_meta("hint", "Dveře výtahu %s" % letter)
			doors.append([pv, false])
		# přivolávač, OBSAZENO a ukazatel patra
		M.deco(Vector3(0.14, 0.3, 0.02), Vector3(0.62, y + 1.25, 0.81), M.m_btn)
		M.button(self, Vector3(0.62, y + 1.2, 0.83), "", ["lift", self, "call", f], 0.0, "Přivolat výtah %s" % letter, M.m_btn_black, 0.06)
		lamps.append(M.part(self, Vector3(0.05, 0.05, 0.02), Vector3(0.62, y + 1.33, 0.83), M.m_lamp_off, false)[0])
		var ind: Label3D = M.lbl("0", Vector3(0, y + 2.3, 0.82), 0.004, Color(1, 0.4, 0.1))
		add_child(ind)
		inds.append(ind)
		var plate: Label3D = M.lbl(("KONE  " if kone else "POZOR VÝTAH  ") + letter, Vector3(0, y + 2.45, 0.82), 0.002, Color(0.1, 0.1, 0.1))
		add_child(plate)
	# kabina
	cabin = AnimatableBody3D.new()
	cabin.sync_to_physics = true
	add_child(cabin)
	M.part(cabin, Vector3(1.44, 0.1, 1.44), Vector3(0, -0.05, 0), M.mat(Color(0.25, 0.22, 0.2)), true)
	var cw: Material = M.m_steel if kone else M.m_wood
	M.part(cabin, Vector3(0.04, 2.3, 1.44), Vector3(-0.7, 1.25, 0), cw, true)
	M.part(cabin, Vector3(0.04, 2.3, 1.44), Vector3(0.7, 1.25, 0), cw, true)
	M.part(cabin, Vector3(1.44, 2.3, 0.04), Vector3(0, 1.25, -0.7), M.m_glass if not kone else cw, true)
	M.part(cabin, Vector3(1.44, 0.05, 1.44), Vector3(0, 2.42, 0), M.m_frame, true)
	M.part(cabin, Vector3(0.015, 1.3, 0.2), Vector3(0.675, 1.32, 0.3), M.m_btn, false)
	cab_lamp = M.part(cabin, Vector3(0.02, 0.06, 0.06), Vector3(0.665, 1.9, 0.3), M.m_lamp_off, false)[0]
	for f in N:
		M.button(cabin, Vector3(0.66, 0.92 + f * 0.075, 0.27), M.fl(f), ["lift", self, "go", f], -PI / 2, "Jet do patra " + M.fl(f), (M.m_steel if kone else M.m_btn_black), 0.05)
	var pl: Label3D = M.lbl(("KONE MonoSpace\n8 osob / 630 kg – vchod " if kone else "ZPCHS Pardubice\nTOV 250 – vchod ") + letter, Vector3(0.66, 2.1, 0.3), 0.0008, Color(0.5, 0.1, 0.1))
	pl.rotation.y = -PI / 2
	cabin.add_child(pl)
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(0, 2.25, 0)
	bulb.light_color = Color(1, 0.8, 0.5)
	bulb.omni_range = 2.5
	bulb.light_energy = 0.8
	cabin.add_child(bulb)
	# nosná lana (jedou s kabinou) a vodicí čelisti
	for rx in [-0.06, -0.02, 0.02, 0.06]:
		M.part(cabin, Vector3(0.012, 1.2, 0.012), Vector3(rx, 3.03, 0), M.m_btn_black, false)
	for sx in [-0.3, 0.3]:
		M.part(cabin, Vector3(0.1, 0.12, 0.26), Vector3(sx, 2.5, -0.83), M.m_grey, false)
		M.part(cabin, Vector3(0.1, 0.12, 0.26), Vector3(sx, -0.02, -0.83), M.m_grey, false)
	motor = AudioStreamPlayer3D.new()
	motor.stream = M.sfx["kone_motor" if kind == "kone" else "motor"]
	motor.unit_size = 6
	motor.position.y = 2.6
	cabin.add_child(motor)
	if service:
		# rozpracovaná rekonstrukce: páska, cedule, lešení, nářadí – výtah je hotový, jen vypnutý
		for f in N:
			var y := f * H
			for px in [-0.72, 0.72]:
				M.deco(Vector3(0.04, 1.36, 0.04), Vector3(px, y + 0.68, 1.05), M.m_grey)       # stojany zábrany
				M.deco(Vector3(0.05, 0.03, 0.4), Vector3(px, y + 0.015, 1.05), M.m_grey)
			M.deco(Vector3(1.4, 0.06, 0.02), Vector3(0, y + 1.0, 1.05), M.mat(Color(0.95, 0.85, 0.1)))
			M.deco(Vector3(1.4, 0.06, 0.02), Vector3(0, y + 1.3, 1.05), M.mat(Color(0.1, 0.1, 0.1)))
			M.deco(Vector3(0.6, 0.35, 0.02), Vector3(0, y + 1.6, 0.85), M.mat(Color(0.95, 0.85, 0.1)))
			add_child(M.lbl("MIMO PROVOZ\nPROBÍHÁ REKONSTRUKCE", Vector3(0, y + 1.6, 0.865), 0.0018, Color.BLACK))
		var g: float = M.GROUND * H
		for sx in [-1.2, 1.2]:
			M.deco(Vector3(0.05, 2.6, 0.05), Vector3(sx, g + 1.3, 1.6), M.m_grey)
		M.deco(Vector3(2.4, 0.05, 0.6), Vector3(0, g + 1.4, 1.6), M.m_wood)          # lešení
		M.deco(Vector3(0.5, 0.25, 0.3), Vector3(0.9, g + 0.12, 1.8), M.mat(Color(0.8, 0.15, 0.1)))   # kufr s nářadím
		M.deco(Vector3(0.6, 0.3, 0.6), Vector3(-1.4, g + 0.15, 1.9), M.mat(Color(0.72, 0.58, 0.38)))        # krabice s díly
		var key := StaticBody3D.new()
		key.position = Vector3(-0.72, g + 1.3, 0.83)
		add_child(key)
		M.part(key, Vector3(0.15, 0.2, 0.06), Vector3.ZERO, M.m_grey, true)
		key.set_meta("act", ["lift", self, "key", 0])
		key.set_meta("hint", "Servisní spínač – zapnout/vypnout výtah %s" % letter)
	target = M.GROUND
	cabin.position.y = target * H
	M.P = oldP

func _at(f: int) -> bool:
	return not moving and absf(cabin.position.y - f * M.H) < 0.02

func _kone_set(f: int, open: bool) -> void:
	doors[f][1] = open
	var pr: Array = panels[f]
	for i in 2:
		var sx := -1 if i == 0 else 1
		create_tween().tween_property(pr[i], "position:x", sx * (0.62 if open else 0.205), 0.8)
		pr[i].get_child(1).disabled = open
	M.play("door")

func handle(cmd: String, f: int) -> void:
	if cmd == "key":
		service = not service
		M.play("relay")
		M.say("Servisní spínač: výtah %s %s." % [letter, "VYPNUT – rekonstrukce pokračuje" if service else "ZAPNUT – montéři ho můžou zkoušet, jezdí!"], 5)
		return
	if service:
		M.play("buzz")
		M.say("Výtah %s je MIMO PROVOZ – probíhá rekonstrukce. Servisní spínač je v přízemí vedle šachty." % letter, 5)
		return
	if kind == "kone" and cmd in ["call", "go"]:
		M.play("kone_btn")
		if moving:
			M.say("KONE: výtah jede, čekejte prosím.")
		elif _at(f):
			_kone_set(f, true)
		else:
			for i in doors.size():
				if doors[i][1]:
					_kone_set(i, false)
			await get_tree().create_timer(0.9).timeout
			_go(f)
		return
	match cmd:
		"door":
			var dd: Array = doors[f]
			if not dd[1] and not _at(f):
				M.play("buzz")
				M.say("Dveře jsou zamčené – kabina není v patře. Zmáčkni přivolávač.")
				return
			dd[1] = not dd[1]
			create_tween().tween_property(dd[0], "rotation:y", -1.6 if dd[1] else 0.0, 0.5)
			M.play("door")
		"call", "go":
			M.play("relay")
			if moving:
				M.say("Výtah %s už jede – svítí OBSAZENO." % letter)
			elif _at(f):
				M.say("Výtah tu stojí. Otevři dveře." if cmd == "call" else "Už jsi v patře %s." % M.fl(f))
			else:
				_go(f)

func _go(f: int) -> void:
	for dd in doors:
		if dd[1]:
			M.play("buzz")
			M.say("Nic. Šachetní dveře jsou otevřené – bezpečnostní kontakt nesepnul.")
			return
	if M.fires.size() > 0:
		if kind == "kone":
			M.play("buzz")
			M.say("KONE: POŽÁRNÍ REŽIM – výtah mimo provoz, použijte schodiště.", 5)
			return
		M.say("Hoří, ale stará Transporta %s jede dál – relé cvakají!" % letter, 4)
	target = f
	moving = true
	M.play("kone_start" if kind == "kone" else "start")
	get_tree().create_timer(1.0).timeout.connect(_motor_on)

func _motor_on() -> void:
	if moving:
		motor.play()

func _physics_process(delta: float) -> void:
	if cabin == null:
		return
	if moving:
		var ty: float = target * M.H
		cabin.position.y = move_toward(cabin.position.y, ty, SPEED * delta)
		if is_equal_approx(cabin.position.y, ty):
			moving = false
			motor.stop()
			M.play("kone_brake" if kind == "kone" else "brake")
			if kind == "kone":
				M.say("KONE: patro %s." % M.fl(target))
				_kone_set(target, true)
			else:
				M.say("Výtah %s zabrzdil – patro %s." % [letter, M.fl(target)])
	var t: String = M.fl(clampi(roundi(cabin.position.y / M.H), 0, M.N - 1))
	for i in inds:
		i.text = t
	for l in lamps:
		l.material_override = M.m_lamp_on if moving else M.m_lamp_off
	cab_lamp.material_override = M.m_lamp_on if moving else M.m_lamp_off
