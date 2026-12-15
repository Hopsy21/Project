class_name VUI
## Styl obrazovek nastavení / kapitol: tmavé pozadí, světle modrý nadpis, tenké bílé rámečky, písmo VHS
const ACCENT := Color("#5fdcef")   # světle modrá (z loga)
const PURPLE := Color("#d94fb0")   # fialovo-růžová (z loga)
const YELLOW := Color("#ffe14a")   # žlutá (z loga)
const TXT := Color("#e8e8ec")
const DIM := Color("#8a8a94")
static var mono: Font = preload("res://assets/ui/VHSMono.ttf")
static var bold: Font = preload("res://assets/ui/InterDisplay-Bold.otf")

static func lab(text: String, size: int, col := TXT, font: Font = null) -> Label:
	var l := Label.new(); l.text = text
	l.add_theme_font_override("font", font if font else mono)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

static func title(text: String, size := 72) -> Label:
	var l := lab(text, size, ACCENT, bold)
	l.add_theme_color_override("font_shadow_color", PURPLE)      # posunutý stín jako na logu
	l.add_theme_constant_override("shadow_offset_x", 4); l.add_theme_constant_override("shadow_offset_y", 3)
	return l

static func frame(bg := Color(0.05, 0.05, 0.07, 0.55), border := Color(0.9, 0.9, 0.92, 0.9), bw := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border; s.set_border_width_all(bw)
	s.content_margin_left = 22; s.content_margin_right = 22; s.content_margin_top = 8; s.content_margin_bottom = 8
	return s

static func button(text: String, w := 380, h := 72, size := 30) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(w, h)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", mono); b.add_theme_font_size_override("font_size", size)
	for c in ["font_color", "font_focus_color"]: b.add_theme_color_override(c, TXT)
	b.add_theme_color_override("font_hover_color", YELLOW)
	b.add_theme_color_override("font_pressed_color", ACCENT)
	b.add_theme_color_override("font_disabled_color", DIM)
	b.add_theme_stylebox_override("normal", frame())
	b.add_theme_stylebox_override("hover", frame(Color(1.0, 0.88, 0.29, 0.14), YELLOW))
	b.add_theme_stylebox_override("pressed", frame(Color(0.85, 0.31, 0.69, 0.35), PURPLE))
	b.add_theme_stylebox_override("focus", frame(Color(0, 0, 0, 0), YELLOW))
	b.add_theme_stylebox_override("disabled", frame(Color(0.05, 0.05, 0.07, 0.35), Color(0.5, 0.5, 0.55, 0.6)))
	return b

static func line(w: float) -> ColorRect:
	# dvojitá linka: světle modrá + fialová (jako posun barev na logu)
	var c := Control.new(); c.custom_minimum_size = Vector2(w, 7)
	var a := ColorRect.new(); a.color = PURPLE; a.size = Vector2(w, 3); a.position = Vector2(4, 4); c.add_child(a)
	var b := ColorRect.new(); b.color = ACCENT; b.size = Vector2(w, 3); c.add_child(b)
	return c
