class_name UIKit
## Pomocné funkce pro styl tlačítek (velké pro dotyk na telefonu)
static var font: Font = preload("res://assets/ui/InterDisplay-Bold.otf")

static func box(bg: Color, radius := 14, border := Color(0,0,0,0), bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = 24; s.content_margin_right = 24
	s.content_margin_top = 10; s.content_margin_bottom = 10
	s.shadow_color = Color(0,0,0,0.35); s.shadow_size = 6; s.shadow_offset = Vector2(0,4)
	return s

static func button(text: String, bg: Color, fg := Color("#24223a"), size := 34) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(340, 66)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, fg)
	b.add_theme_stylebox_override("normal", box(bg))
	b.add_theme_stylebox_override("hover", box(bg.lightened(0.15)))
	b.add_theme_stylebox_override("pressed", box(bg.darkened(0.2)))
	b.add_theme_stylebox_override("focus", box(bg, 14, Color.WHITE, 3))
	b.add_theme_stylebox_override("disabled", box(bg.darkened(0.45)))
	b.pivot_offset = b.custom_minimum_size / 2
	b.button_down.connect(func(): b.create_tween().tween_property(b, "scale", Vector2(0.94, 0.94), 0.06))
	b.button_up.connect(func(): b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1))
	return b

static func label(text: String, size := 28, col := Color.WHITE, outline := 8) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.08,0.07,0.1))
	l.add_theme_constant_override("outline_size", outline)
	return l
