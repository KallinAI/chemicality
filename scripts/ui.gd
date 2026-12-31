extends RefCounted
## Shared look-and-feel: palette, theme, and small builders for code-built UI.
## Everything is laid out in the 640x360 base resolution.

const BG := Color("#0b141c")
const PANEL := Color("#17232e")
const PANEL_DARK := Color("#0a131b")
const BORDER := Color("#405363")
const TEXT := Color("#e5e9db")
const DIM := Color("#91aaa9")
const FAINT := Color("#627e85")
const ACCENT := Color("#e2bf82")
const GOOD := Color("#7bd88f")
const BAD := Color("#ff6b6b")
const WARN := Color("#ffd166")
const CHARGE := Color("#5ec8ff")


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 9
	t.set_stylebox("normal", "Button", sb(Color("#233440"), Color("#4b6472")))
	t.set_stylebox("hover", "Button", sb(Color("#354956"), ACCENT))
	t.set_stylebox("pressed", "Button", sb(Color("#3d4b50"), ACCENT))
	t.set_stylebox("hover_pressed", "Button", sb(Color("#306268"), Color("#c0ffdf")))
	t.set_stylebox("disabled", "Button", sb(Color("#122029"), Color("#263c45")))
	var focus := sb(Color(0, 0, 0, 0), ACCENT)
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", FAINT)
	t.set_stylebox("panel", "Panel", sb(PANEL, BORDER))
	t.set_stylebox("normal", "LineEdit", sb(Color("#0b0e12"), Color("#3a4456")))
	t.set_stylebox("focus", "LineEdit", sb(Color("#0b0e12"), Color("#8da0c4")))
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "TooltipPanel", sb(Color("#0b0e12"), Color("#5a6880"), 4))
	t.set_font_size("font_size", "TooltipLabel", 8)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return t


static func sb(bg: Color, border: Color, margin := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	s.border_width_bottom = 2
	s.border_width_top = 1
	s.shadow_color = Color(0.01, 0.03, 0.05, 0.35)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 2)
	s.content_margin_left = margin + 1
	s.content_margin_right = margin + 1
	s.content_margin_top = maxi(margin - 2, 1)
	s.content_margin_bottom = maxi(margin - 2, 1)
	return s


## Position and size a control. The size is applied again once the control is in the tree:
## before that it measures with the default 16px font and gets clamped too large.
static func place(c: Control, x: float, y: float, w: float, h: float) -> Control:
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)
	if not c.is_inside_tree():
		c.set_deferred("size", Vector2(w, h))
	return c
