class_name Look
## One set of colours, fonts and drawing helpers for every screen.

const INK := Color(0.045, 0.055, 0.065)
const PANEL := Color(0.055, 0.07, 0.08, 0.86)
const IVORY := Color(0.96, 0.92, 0.83)
const DIM := Color(0.96, 0.92, 0.83, 0.62)
const GOLD := Color(0.80, 0.63, 0.37)
const OATH := Color(0.30, 0.82, 0.80)
const RUIN := Color(1.0, 0.46, 0.26)
const WILD := Color(0.74, 0.60, 1.0)
const PRICE := Color(1.0, 0.66, 0.42)

static var title: Font = preload("res://assets/fonts/forum.woff2")
static var body: Font = preload("res://assets/fonts/atkinson.woff2")
static var bold: Font = preload("res://assets/fonts/atkinson-bold.woff2")


static func side(team: int) -> Color:
	return [OATH, RUIN, WILD][team]


## Kept here: a texture nobody holds is gone before the frame that drew it.
static var _icons := {}


static func icon(id: String) -> Texture2D:
	if Kits.VOWS.has(id):
		id = Kits.VOWS[id].get("icon", id)  # great vows borrow a sign
	if not _icons.has(id):
		_icons[id] = load("res://assets/ui/icons/%s.svg" % id)
	return _icons[id]


## A champion's face, in the colours of their side.
static func portrait(key: String, team: int) -> Texture2D:
	var id := "%s_%d" % [key, team]
	if not _icons.has(id):
		_icons[id] = load("res://assets/ui/portraits/%s.png" % id)
	return _icons[id]


## The face cut to a shape: a plate with cut corners, or a disc when `cut` is below zero.
static func face(ci: CanvasItem, r: Rect2, key: String, team: int, line := GOLD, shade := Color.WHITE, cut := 7.0, thick := 2.0) -> void:
	var p := cut_box(r, cut) if cut >= 0.0 else PackedVector2Array()
	if cut < 0.0:
		for i in 28:
			p.append(r.get_center() + Vector2.from_angle(i * TAU / 28.0) * r.size.x * 0.5)
	var uv := PackedVector2Array()
	for q in p:
		uv.append((q - r.position) / r.size)
	ci.draw_polygon(p, PackedColorArray([shade]), uv, portrait(key, team))
	p.append(p[0])
	ci.draw_polyline(p, line, thick, true)


## Text with a soft dark edge, so it reads over any scene. align: 0 left, 1 centre, 2 right.
static func text(ci: CanvasItem, font: Font, at: Vector2, s: String, size: int, c := IVORY, align := 0, edge := true) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := at - Vector2(w * 0.5 * align, 0)
	if edge:
		ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(4, size / 5), Color(0, 0, 0, 0.55 * c.a))
	ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


static func width(font: Font, s: String, size: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Dark plate with cut corners and a thin gold line.
static func plate(ci: CanvasItem, r: Rect2, fill := PANEL, line := Color(GOLD, 0.55), cut := 10.0, thick := 1.5) -> void:
	var p := cut_box(r, cut)
	ci.draw_colored_polygon(p, fill)
	p.append(p[0])
	if line.a > 0.0:
		ci.draw_polyline(p, line, thick, true)


static func cut_box(r: Rect2, cut: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([Vector2(a.x + cut, a.y), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut), Vector2(b.x, b.y - cut),
		Vector2(b.x - cut, b.y), Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut), Vector2(a.x, a.y + cut)])


## A pie slice that covers what is left of a cooldown, clipped to a square.
static func sweep(ci: CanvasItem, r: Rect2, part: float, c: Color) -> void:
	if part < 0.015:
		return
	var mid := r.get_center()
	var h := r.size.x * 0.5
	var pts := PackedVector2Array([mid])
	var from := -PI / 2 + TAU * (1.0 - part)
	var n := maxi(2, int(part * 40))
	for i in n + 1:
		var a := lerpf(from, PI * 1.5, float(i) / n)
		var d := Vector2(cos(a), sin(a))
		pts.append(mid + d * h / maxf(absf(d.x), absf(d.y)))
	if part > 0.999:
		ci.draw_rect(r, c)
	elif pts.size() > 3:
		ci.draw_colored_polygon(pts, c)


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = 26
	var normal := _flat(Color(0.07, 0.09, 0.10, 0.88), Color(GOLD, 0.45))
	var over := _flat(Color(0.13, 0.17, 0.18, 0.95), GOLD)
	var down := _flat(Color(0.24, 0.20, 0.13, 0.98), GOLD)
	for kind: String in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, normal)
		t.set_stylebox("hover", kind, over)
		t.set_stylebox("pressed", kind, down)
		t.set_stylebox("hover_pressed", kind, down)
		t.set_stylebox("disabled", kind, normal)
		t.set_stylebox("focus", kind, _flat(Color.TRANSPARENT, IVORY, 2))
		t.set_color("font_color", kind, IVORY)
		t.set_color("font_hover_color", kind, Color.WHITE)
		t.set_color("font_pressed_color", kind, Color(1.0, 0.9, 0.7))
		t.set_font("font", kind, bold)
		t.set_font_size("font_size", kind, 28)
	t.set_color("font_color", "Label", IVORY)
	var groove := _flat(Color(0, 0, 0, 0.6), Color(GOLD, 0.4))
	groove.content_margin_top = 5
	groove.content_margin_bottom = 5
	var fill := _flat(GOLD, Color.TRANSPARENT, 0)
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	return t


static func _flat(bg: Color, line: Color, w := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = line
	s.set_border_width_all(w)
	s.set_corner_radius_all(8)
	s.corner_detail = 1
	s.content_margin_left = 26
	s.content_margin_right = 26
	s.content_margin_top = 13
	s.content_margin_bottom = 13
	return s
