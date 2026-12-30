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
var cab_doors: Array = []    # KONE: posuvné dveře kabiny [mesh, kolize]
var cab_ind: Label3D
var works: Node3D            # stavba ve vchodu C – zmizí, když se výtah zapne
var moving := false
const SPEED := 1.1

func build(main: Node, l: String, k := "transporta") -> void:
	M = main
	letter = l
	kind = k
	service = kind == "service"
	var kone := kind == "kone"
	M._modern_mats()
	var wallm: Material = M.m_wall if kone else M.m_mesh
	var D = M.D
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
			M.sb(Vector3(0.07, sh, 0.07), Vector3(x, sh / 2, z), M.m_wall if kone else M.m_frame)
	M.sb(Vector3(1.7, 0.2, 2.1), Vector3(0, sh + 0.1, -0.25), M.m_floor)
	M.sb(Vector3(0.04, sh, 0.04), Vector3(-0.3, sh / 2, -0.95), M.m_grey)
	M.sb(Vector3(0.04, sh, 0.04), Vector3(0.3, sh / 2, -0.95), M.m_grey)
	for f in N:
		var y := f * H
		M.sb(Vector3(0.38, H, 0.04), Vector3(-0.6, y + H / 2, 0.78), wallm)
		M.sb(Vector3(0.38, H, 0.04), Vector3(0.6, y + H / 2, 0.78), wallm)
		M.sb(Vector3(0.82, H - 2.1, 0.04), Vector3(0, y + 2.1 + (H - 2.1) / 2, 0.78), wallm)
		if kone:
			for sx in [-1, 1]:
				M.deco(Vector3(0.012, 1.5, 1.98), Vector3(sx * 0.842, y + 0.75, -0.19), M.m_wall_low)
			D.put(D.kone_portal(true), Vector3(0, y, 0.862), 0, 60)
			var pr: Array = []
			for sx in [-1, 1]:
				var pb := StaticBody3D.new()
				pb.position = Vector3(sx * 0.205, y + 1.05, 0.82)
				add_child(pb)
				M.shape(pb, Vector3(0.41, 2.1, 0.04), Vector3.ZERO)
				var lm: MeshInstance3D = D.put(D.door_kone(sx), Vector3(0, -1.05, 0), 0, 60, pb)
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
			D.put(D.door_old(true), Vector3.ZERO, 0, 60, d)
			D.put(D.shaft_front(), Vector3(0, y, 0.78), 0, 60)
			M.part(d, Vector3(0.24, 0.045, 0.004), Vector3(0.41, 1.0, 0.026), D.c(Color(0.95, 0.95, 0.9), 0.4), false)
			d.add_child(M.lbl("VÝTAH nosnost 250 kg", Vector3(0.41, 1.0, 0.0295), 0.0006, Color.BLACK))
			d.set_meta("act", ["lift", self, "door", f])
			d.set_meta("hint", "Dveře výtahu %s" % letter)
			doors.append([pv, false])
		# přivolávač, OBSAZENO a ukazatel patra
		var zf := 0.875 if kone else 0.815
		if not kone:
			M.deco(Vector3(0.09, 0.26, 0.006), Vector3(0.62, y + 1.26, 0.803), M.m_brush)
		var cb: MeshInstance3D = M.button(self, Vector3(0.62, y + (1.16 if kone else 1.2), zf), "", ["lift", self, "call", f], 0.0, "Přivolat výtah %s" % letter, M.m_brush if kone else M.m_btn_black, 0.06)
		cb.mesh = D.round_button(0.024)
		lamps.append(M.part(self, Vector3(0.03, 0.03, 0.012), Vector3(0.62, y + 1.33, zf - 0.004), M.m_lamp_off, false)[0])
		var ind: Label3D = M.lbl("0", Vector3(0, y + (2.29 if kone else 2.3), zf + 0.006), 0.004, Color(0.55, 0.85, 1.0) if kone else Color(1, 0.4, 0.1))
		add_child(ind)
		inds.append(ind)
		var plate: Label3D = M.lbl(("KONE  " if kone else "POZOR VÝTAH  ") + letter, Vector3(-0.72 if kone else 0.0, y + (2.32 if kone else 2.13), zf + 0.008), 0.0011 if kone else 0.0016, Color(0.05, 0.2, 0.5) if kone else Color(0.95, 0.88, 0.7))
		add_child(plate)
	# kabina
	cabin = AnimatableBody3D.new()
	cabin.sync_to_physics = true
	add_child(cabin)
	M.part(cabin, Vector3(1.44, 0.1, 1.44), Vector3(0, -0.05, 0), M.mat(Color(0.25, 0.22, 0.2)), true)
	var cw: Material = M.m_steel if kone else M.m_wood
	M.part(cabin, Vector3(0.04, 2.3, 1.44), Vector3(-0.7, 1.25, 0), cw, true)
	M.part(cabin, Vector3(0.04, 2.3, 1.44), Vector3(0.7, 1.25, 0), cw, true)
	M.part(cabin, Vector3(1.44, 2.3, 0.04), Vector3(0, 1.25, -0.7), cw, true)
	M.part(cabin, Vector3(1.44, 0.05, 1.44), Vector3(0, 2.42, 0), M.m_frame, true)
	D.put(D.cab_trim(3 if kone else 0, service), Vector3.ZERO, 0, 0, cabin)
	D.put(D.cop(3 if kone else 0), Vector3.ZERO, 0, 0, cabin)
	if kone:
		for sx in [-1, 1]:
			M.part(cabin, Vector3(0.28, 2.38, 0.02), Vector3(sx * 0.56, 1.19, 0.625), M.m_brush, true)
			var cd: Array = M.part(cabin, Vector3(0.42, 2.2, 0.03), Vector3(sx * 0.21, 1.1, 0.66), M.m_brush, true)
			cd[0].mesh = D.door_kone(sx, 0.42, 2.2)
			cd[0].material_override = null
			cd[0].position.y = 0.01
			cab_doors.append(cd)
		cab_ind = M.lbl("0", Vector3(0.664, 2.02, 0.3), 0.0022, Color(0.55, 0.85, 1.0))
		cab_ind.rotation.y = -PI / 2
		cabin.add_child(cab_ind)
	else:
		M.part(cabin, Vector3(0.18, 0.03, 0.18), Vector3(0, 2.345, 0), D.c(Color(1, 0.9, 0.7), 0.4, 0.0, 0.0 if service else 1.8), false)
	cab_lamp = M.part(cabin, Vector3(0.02, 0.06, 0.06), Vector3(0.665, 1.9, 0.3), M.m_lamp_off, false)[0]
	for f in N:
		var bb: MeshInstance3D = M.button(cabin, Vector3(0.66, 0.92 + f * 0.075, 0.27), M.fl(f), ["lift", self, "go", f], -PI / 2, "Jet do patra " + M.fl(f), (M.m_brush if kone else M.m_btn_black), 0.05)
		bb.mesh = D.round_button(0.024)
		if kone:
			for lc in bb.get_parent().get_children():
				if lc is Label3D:
					lc.modulate = Color(0.92, 0.95, 1.0)
	var pl: Label3D = M.lbl(("KONE MonoSpace\n8 osob / 630 kg – vchod " if kone else "ZPCHS Pardubice\nTOV 250 – vchod ") + letter, Vector3(0.664, 0.6, 0.3) if kone else Vector3(0.669, 2.1, 0.3), 0.0008, Color(0.75, 0.85, 1.0) if kone else Color(0.5, 0.1, 0.1))
	pl.rotation.y = -PI / 2
	cabin.add_child(pl)
	var bulb := OmniLight3D.new()
	bulb.light_specular = 0.0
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
		# rozpracovaná rekonstrukce: zábrany, cedule, lešení, materiál – po zapnutí servisním klíčem se uklidí
		works = Node3D.new()
		add_child(works)
		for f in N:
			var y := f * H
			D.put(D.barrier(), Vector3(0, y, 1.45), 0.0, 60, works)
			D.put(D.oos_sign(), Vector3(0, y + 1.55, 0.856), 0, 60, works)
			works.add_child(M.lbl("MIMO PROVOZ", Vector3(0, y + 1.62, 0.871), 0.0026, Color.BLACK))
			works.add_child(M.lbl("PROBÍHÁ REKONSTRUKCE VÝTAHU\nděkujeme za pochopení · správa domu", Vector3(0, y + 1.50, 0.871), 0.0009, Color.BLACK))
		var g: float = M.GROUND * H
		D.put(D.scaffold(), Vector3(-1.75, g, 0.1), 0, 60, works)
		D.put(D.site_stuff(), Vector3(1.2, g, -0.55), 0, 60, works)
		D.put(D.open_cabinet(), Vector3(-0.95 - 2.6, g + 1.45, -1.25), 0, 60, works)
		var wl := OmniLight3D.new()
		wl.position = Vector3(2.4, g + 1.5, 0.2)
		wl.light_color = Color(1, 0.96, 0.86)
		wl.omni_range = 5
		M._fade(wl, 30)
		works.add_child(wl)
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
		pr[i].get_child(0).disabled = open
	if absf(cabin.position.y - f * M.H) < 0.05:
		create_tween().tween_method(_cab_door_pos, 0.0 if open else 1.0, 1.0 if open else 0.0, 0.8)
	M.play("door")

func _cab_door_pos(o: float) -> void:
	for i in cab_doors.size():
		var x := (-1 if i == 0 else 1) * (0.21 + o * 0.35)
		cab_doors[i][0].position.x = x
		cab_doors[i][1].position.x = x

func handle(cmd: String, f: int) -> void:
	if cmd == "key":
		service = not service
		works.visible = service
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
	if cab_ind:
		cab_ind.text = t
	for l in lamps:
		M._set_mat(l, M.m_lamp_on if moving else M.m_lamp_off)
	M._set_mat(cab_lamp, M.m_lamp_on if moving else M.m_lamp_off)
