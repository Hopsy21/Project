## STARÉ MINIHRY (vyjmuto z NaV1_OriginalStory/scripts/hud.gd)
## Používají kreslicí pomůcky z hud.gd (rect, txt, rr, circle, neon, translate...).
## Data minihry jsou v minihry_data.json (dříve texts.json -> MINIS).
## Ovládání: M.keys (left/right/space), _down/_key v hud.gd volaly M.

func start_mini(n: int) -> void:
	game.audio.stop_menu_song()
	var D: Dictionary = game.T.MINIS[str(n)]
	M = {"hero": D.hero, "shake": 0.0, "blood": 0.0, "drips": [], "n": n, "def": D, "x": 120.0, "i": 0, "msg": D.intro, "msgT": 5.0, "phase": "play", "endT": 0.0, "dir": 0, "walk": 0.0, "hold": null, "keys": {}, "extras": false, "sl": null}
	game.scene_ = "mini"
	game.scene_t = 0.0
	game.audio.start_chip()

func _mini_dir() -> int:
	var d: int = M.hold.dir if M.hold else 0
	if M.keys.get("left") or M.keys.get("a"):
		d = -1
	if M.keys.get("right") or M.keys.get("d"):
		d = 1
	return d

func sl_update(dt: float) -> void:
	if M.sl == null:
		M.sl = {"ph": "walk", "t": 0.0, "dark": 0.0, "maxX": M.x, "turned": false, "gx": 0.0}
	var S: Dictionary = M.sl
	S.t += dt
	if S.ph == "walk":
		var d = _mini_dir()
		M.dir = d
		M.x = clampf(M.x + d * 240 * dt, 60, M.def.len - 200)
		if d != 0:
			M.walk += dt * 10
		S.maxX = maxf(S.maxX, M.x)
		S.dark = clampf(((S.maxX - 120) / (M.def.len - 320) - 0.2) / 0.55, 0, 1)
		if S.dark >= 1:
			S.ph = "eyes"
			S.t = 0.0
			S.gx = M.x + 90
			M.dir = 0
			game.audio.stop_chip()
			game.audio.sfx("sl_drone")
	elif S.ph == "eyes":
		if S.t > 1.4:
			S.ph = "turn"
			S.t = 0.0
			S.turned = true
	elif S.ph == "turn":
		if S.t > 0.9:
			S.ph = "glitch"
			S.t = 0.0
			game.audio.sfx("sl_glitch")
	elif S.ph == "glitch":
		if S.t > 1.1:
			S.ph = "black"
			S.t = 0.0
	elif S.ph == "black":
		if S.t > 1.2:
			M.phase = "end"
			M.endT = 10.0

func mini_update(dt: float) -> void:
	if not M:
		return
	M.msgT -= dt
	if M.phase == "play" and M.def.get("sl", false):
		sl_update(dt)
		return
	if M.phase == "play":
		var d = _mini_dir()
		M.dir = d
		M.x = clampf(M.x + d * 240 * dt, 60, M.def.len - 60)
		if d != 0:
			M.walk += dt * 10
		var g = M.def.goals[M.i] if M.i < M.def.goals.size() else null
		if g and absf(M.x - g.x) < 46:
			M.msg = g.text
			M.msgT = 4.5
			M.i += 1
			if g.has("become"):
				M.hero = g.become
				game.audio.sfx("clank")
				game.audio.sfx("clank")
			if g.has("shake"):
				M.shake = g.shake
				if M.def.bg == "backstage":
					M.blood = minf(1, M.blood + g.shake * 0.5)
				for k in 3:
					game.say_later(k * 0.22, func(): game.audio.sfx("clank", randf_range(-0.5, 0.5)))
				game.audio.sfx("mini_shake")
			else:
				game.audio.sfx("mini_goal")
		M.shake = maxf(0, M.shake - dt * 0.6)
		if not g and M.msgT < 0:
			M.phase = "end"
			M.endT = 0.0
			game.audio.stop_chip()
			game.audio.sfx("powerdown")
	else:
		M.endT += dt

func sprite(kind: String, x: float, y: float, c, t: float, f := 1.0) -> void:
	var P = 6.0 * f
	var R = func(a: float, b: float, w: float, h: float, col): px(x + a * P, y + b * P, w * P, h * P, col)
	var st = 1 if sin(t) > 0 else 0
	match kind:
		"voxie":
			R.call(-4, -24, 3, 3, "#5a3716"); R.call(1, -24, 3, 3, "#5a3716"); R.call(-4, -22, 8, 7, "#8a5a2b"); R.call(-3, -20, 2, 2, "#ffffff"); R.call(1, -20, 2, 2, "#ffffff"); R.call(-1, -17, 2, 1, "#2a1608"); R.call(-4, -15, 8, 8, "#8a5a2b"); R.call(-2, -14, 4, 1, "#ff2bd6"); R.call(-2, -12, 4, 4, "#d6a064")
			R.call(-3, -7, 2, 7 - st, "#8a5a2b"); R.call(1, -7, 2, 6 + st, "#8a5a2b")
		"bunny":
			R.call(-3, -30, 2, 8, "#7a4a2a"); R.call(1, -30, 2, 8, "#7a4a2a"); R.call(-4, -22, 8, 7, "#9a6238"); R.call(-3, -20, 2, 2, "#111111"); R.call(1, -20, 2, 2, "#111111"); R.call(-1, -17, 2, 1, "#5a2a1a"); R.call(-3, -15, 6, 1, "#ffffff"); R.call(-3, -14, 6, 7, "#9a6238")
			R.call(-3, -7, 2, 7 - st, "#9a6238"); R.call(1, -7, 2, 6 + st, "#9a6238")
		"guard":
			R.call(-3, -23, 6, 2, "#1a2a5a"); R.call(-3, -21, 6, 5, "#e0b090"); R.call(-2, -19, 1, 1, "#111111"); R.call(1, -19, 1, 1, "#111111"); R.call(-4, -16, 8, 9, "#2a3a7a"); R.call(-1, -15, 2, 1, "#ffe46b")
			R.call(-3, -7, 2, 7 - st, "#1a1a2a"); R.call(1, -7, 2, 6 + st, "#1a1a2a")
			draw_colored_polygon(PackedVector2Array([Vector2(x + 4 * P, y - 13 * P), Vector2(x + 60 * P, y - 30 * P), Vector2(x + 60 * P, y + 2 * P)]), C(Color(1, 0.95, 0.77, 0.18)))
		"man":
			R.call(-3, -25, 6, 2, "#3a2412"); R.call(-3, -23, 6, 6, "#e0b090"); R.call(-2, -21, 1, 1, "#111111"); R.call(1, -21, 1, 1, "#111111"); R.call(-3, -21, 6, 1, Color(0, 0, 0, 0.4)); R.call(-1, -18, 2, 1, "#a05040"); R.call(-4, -17, 8, 10, "#2a7a4a"); R.call(-1, -16, 2, 1, "#ffe46b")
			R.call(-3, -7, 2, 7 - st, "#2a2a3a"); R.call(1, -7, 2, 6 + st, "#2a2a3a")
		"suit":
			R.call(-6, -2, 12, 2, "#333333"); R.call(-1, -6, 2, 4, "#555555"); R.call(-4, -24, 3, 3, "#4a2e12"); R.call(1, -24, 3, 3, "#4a2e12"); R.call(-4, -22, 8, 7, "#6a4420"); R.call(-3, -20, 2, 2, "#111111"); R.call(1, -20, 2, 2, "#111111"); R.call(-4, -15, 8, 9, "#6a4420"); R.call(-2, -14, 4, 1, "#a01a8a")
			for i in 4:
				R.call(-3 + i * 2, -12 + (i % 2) * 3, 1, 1, "#c0c0c0")
		"leak":
			R.call(-8, -70, 16, 2, "#33333d")
			var kk = fmod(t * 2, 1.0)
			R.call(0, -68 + kk * 60, 1, 2, "#7ab8ff"); R.call(-3, -1, 6, 1, "#3a5a8a")
		"kid":
			R.call(-2, -15, 4, 2, c); R.call(-1, -17, 2, 2, "#ffe46b"); R.call(-2, -13, 4, 4, "#e8b890"); R.call(-1, -12, 1, 1, "#111111"); R.call(1, -12, 1, 1, "#111111"); R.call(-2, -9, 4, 5, c); R.call(-2, -4, 1, 4, "#333333"); R.call(1, -4, 1, 4, "#333333")
		"cake":
			R.call(-4, -8, 8, 1, "#dddddd"); R.call(-3, -12, 6, 4, "#ff8bea"); R.call(-3, -12, 6, 1, "#ffffff")
			for i in 3:
				R.call(-2 + i * 2, -14, 1, 2, "#ffffff")
				if sin(t * 3 + i) > -0.5:
					R.call(-2 + i * 2, -15, 1, 1, "#ffb000")
			R.call(-1, -8, 2, 8, "#6a4a2a")
		"cab":
			R.call(-4, -26, 8, 26, "#1d1a2a"); R.call(-3, -24, 6, 4, hsl(fmod(t * 60, 360), 0.8, 0.55)); R.call(-3, -19, 6, 1, "#ff3b3b")
		"tube":
			draw_arc(Vector2(x, y - 14 * P), 10 * P, 0, TAU, 48, C("#3bb2ff"), 3 * P)
			R.call(-1, -16, 1, 1, "#ffffff"); R.call(1, -16, 1, 1, "#ffffff")
		"shadow":
			var a0 = alpha
			alpha *= 0.85
			R.call(-5, -26, 3, 3, "#111111"); R.call(2, -26, 3, 3, "#111111"); R.call(-5, -24, 10, 24, "#0a0a0a")
			alpha = a0
		"door":
			R.call(-5, -30, 10, 30, "#3a2a1a"); R.call(-4, -34, 8, 3, "#1a6a2a"); R.call(3, -16, 1, 2, "#ffe46b")
		"paper":
			R.call(-12, -10, 24, 2, "#ffd000"); R.call(-4, -6, 8, 6, "#dddddd")
		"ticket":
			R.call(-5, -32, 10, 32, "#1a3a6a"); R.call(-6, -34, 12, 2, "#111111"); R.call(-3, -26, 6, 3, "#000000"); R.call(-2, -25, 4, 1, "#ff3b3b"); R.call(-1, -18, 2, 4, "#ffb3d0")
		"lock":
			R.call(-5, -30, 10, 30, "#2a2a2a"); R.call(-1, -16, 2, 3, "#ffe46b"); R.call(-4, -34, 8, 3, "#660000")

func sl_draw(cx: float, ground: float, t: float) -> void:
	var S = M.sl
	if S == null:
		return
	var P = 6.0
	var gx: float = (M.x + 90 if S.ph == "walk" else S.gx) - cx
	save_()
	if not S.turned:
		translate(gx, 0)
		scale_(0.62, 1)
		translate(-gx, 0)
	tint_k = S.dark
	sprite("guard", gx, ground, null, M.walk if S.ph == "walk" else 0.0, 1)
	tint_k = 0.0
	if S.dark >= 1:
		for o in [-2, 1]:
			for i in 3:
				rect(gx + o * P - i * 2, ground - 19 * P - i * 2, P + i * 4, P + i * 4, Color(1, 0, 0, 0.2))
			px(gx + o * P, ground - 19 * P, P, P, "#ff0000")
	restore_()
	if S.ph == "glitch":
		for i in 7:
			rect(0, randf() * HH, HW, 4 + randf() * 30, Color(1, 0, 0, 0.4) if randf() < 0.5 else Color(0, 0, 0, 0.7))
		noise(0.4)

func draw_mini(t: float) -> void:
	var D: Dictionary = M.def
	var ground = 560.0
	var cx = clampf(M.x - HW / 2, 0, D.len - HW)
	rect(0, 0, HW, HH, "#07040c")
	save_()
	if M.shake > 0:
		translate(randf_range(-12, 12) * M.shake, randf_range(-8, 8) * M.shake)
	var x = -fmod(cx * 0.5, 160.0)
	while x < HW:
		if D.bg == "party":
			px(x + 40, 140, 70, 90, "#2a1640")
			px(x + 50, 150, 50, 60, ["#ff2bd6", "#7ff4ff", "#ffe46b"][posmod(int(floor((x + cx * 0.5) / 160)), 3)])
		if D.bg == "arcade":
			px(x + 30, 260, 60, 180, "#120f20")
			px(x + 38, 275, 44, 30, hsl(fmod(x + t * 40, 360), 0.7, 0.45 if sin(t * 2 + x) > 0 else 0.25))
		if D.bg == "backstage":
			px(x + 10, 90, 150, 10, "#2a2a33"); px(x + 70, 100, 10, 140, "#22222a"); px(x + 30, 400, 60, 60, "#3a2a1a"); px(x + 36, 406, 48, 4, "#5a4a2a")
		if D.bg == "hall":
			px(x + 60, 120, 20, 8, "#333333" if sin(t * 9 + x) > 0.7 else "#fff3c4")
			px(x + 20, 230, 50, 70, "#3b1d6e")
		x += 160
	px(0, ground, HW, HH - ground, "#3a1a2a" if D.bg == "party" else "#151020")
	x = -fmod(cx, 48.0)
	while x < HW:
		px(x, ground, 24, 8, "#2a2040")
		x += 48
	for i in D.goals.size():
		var g: Dictionary = D.goals[i]
		var sx: float = g.x - cx
		if sx > -100 and sx < HW + 100:
			sprite(g.kind, sx, ground, g.get("c", "#ffffff"), t, 1)
			if i == M.i:
				txt("▼", sx, ground - (200 if g.kind == "bunny" else 230), 22, "#ffe46b", "center")
	sprite(M.hero, M.x - cx, ground, null, M.walk, 1)
	if D.get("sl", false):
		sl_draw(cx, ground, t)
	if M.blood > 0 and M.hero == "voxie":
		var hx: float = M.x - cx
		var P = 6.0
		var seams = [[-4, -15], [3, -15], [-4, -9], [3, -9], [-1, -16], [0, -22]]
		for i in mini(seams.size(), ceili(M.blood * seams.size())):
			var ln = 1 + int(floor(fmod(t * 3 + i * 0.7, 1.0) * 4 * M.blood))
			px(hx + seams[i][0] * P, ground + seams[i][1] * P, P, P * ln, "#9a0010")
			px(hx + seams[i][0] * P, ground + seams[i][1] * P, P, P, "#d01020")
		if randf() < M.blood * 0.25:
			M.drips.append({"x": M.x + randf_range(-20, 20), "y": ground - 60, "v": 0.0})
	for d in M.drips:
		d.v += 0.4
		d.y = minf(ground, d.y + d.v)
		px(d.x - cx, d.y, 6, 6, "#a00012")
	if M.drips.size() > 140:
		M.drips = M.drips.slice(20)
	restore_()
	if M.shake > 0.8 and randf() < 0.3:
		rect(0, 0, HW, HH, Color(0.47, 0, 0, 0.25))
	scanlines()
	noise(0.05)
	vignette(0.8)
	txt(D.title, HW / 2, 50, 26, "#7ff4ff", "center")
	if D.get("sl", false) and M.sl and M.sl.ph == "black":
		rect(0, 0, HW, HH, "#000000")
	elif M.phase == "play":
		if M.msgT > 0:
			var ls = wrapt(M.msg, 760, 21)
			rr(HW / 2 - 400, 80, 800, ls.size() * 28 + 22, 10, Color(0, 0, 0, 0.75))
			for i in ls.size():
				txt(ls[i], HW / 2, 108 + i * 28, 21, "#ffffff", "center")
		txt("◀ drž vlevo · drž vpravo ▶", HW / 2, 690, 16, "#888888", "center")
		big_btn(HW - 210, 20, 190, 40, "PŘESKOČIT ▶▶", "skip", func():
			M.phase = "end"
			M.endT = 10.0
			game.audio.stop_chip(), true, 16)
	else:
		rect(0, 0, HW, HH, Color(0, 0, 0, minf(0.85, M.endT * 0.5)))
		if D.bg == "backstage":
			var xx = 0
			while xx < HW:
				var h = maxf(0, (M.endT * 60 - (xx * 37 % 90)) * (0.4 + (xx * 13 % 7) / 7.0))
				px(xx, 0, 12, minf(HH * 0.55, h), "#6a000c")
				px(xx, minf(HH * 0.55, h), 12, 6, "#a00012")
				xx += 12
		if randf() < 0.1:
			noise(0.3)
		for i in D.end.size():
			if M.endT > 1 + i * 2.6:
				var ws = wrapt(D.end[i], 900, 24)
				for k in ws.size():
					txt(ws[k], HW / 2, 250 + i * 90 + k * 30, 24, "#ff8bea" if i == D.end.size() - 1 else "#ffffff", "center")
		if M.endT > 1 + D.end.size() * 2.6:
			big_btn(HW / 2 - 200, 560, 400, 56, "ZPĚT DO EXTRAS" if M.extras else "ZAČÍT NOC " + str(M.n), "go", func():
				var n: int = M.n
				var ex: bool = M.extras
				M = null
				game.audio.stop_chip()
				if ex:
					game.scene_ = "extras"
					game.scene_t = 0.0
					game.audio.start_menu_song()
				else:
					game.new_game(n))

# ====================================================================
#  VSTUP
# ====================================================================
