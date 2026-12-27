class_name FMUITheme
extends RefCounted

const INK := Color("#f3f5f8")
const MUTED := Color("#94a1b8")
const DIM := Color("#68758c")
const PANEL := Color("#11192a")
const PANEL_2 := Color("#151f33")
const BORDER := Color("#28344b")
const MINT := Color("#68e0c2")
const GOLD := Color("#f3b65b")
const RED := Color("#ff7d82")


static func build() -> Theme:
	var value := Theme.new()
	value.set_color("font_color", "Label", INK)
	value.set_color("font_color", "Button", INK)
	value.set_color("font_hover_color", "Button", Color.WHITE)
	value.set_color("font_pressed_color", "Button", INK)
	value.set_color("font_color", "LineEdit", INK)
	value.set_color("font_placeholder_color", "LineEdit", DIM)
	value.set_color("font_color", "TextEdit", INK)
	value.set_color("font_color", "OptionButton", INK)
	value.set_color("font_color", "CheckButton", INK)
	value.set_color("font_color", "SpinBox", INK)
	value.set_color("font_color", "Tree", INK)
	value.set_color("font_selected_color", "Tree", INK)
	value.set_color("guide_color", "Tree", BORDER)
	value.set_constant("separation", "VBoxContainer", 12)
	value.set_constant("separation", "HBoxContainer", 12)
	value.set_constant("outline_size", "Label", 0)
	value.set_font_size("font_size", "Label", 15)
	value.set_font_size("font_size", "Button", 14)
	value.set_font_size("font_size", "LineEdit", 14)
	value.set_font_size("font_size", "OptionButton", 14)

	value.set_stylebox("normal", "Button", box(PANEL_2, 9, BORDER, 1, 12, 8))
	value.set_stylebox("hover", "Button", box(Color("#1d2a41"), 9, Color("#3a4965"), 1, 12, 8))
	value.set_stylebox("pressed", "Button", box(Color("#223149"), 9, MINT, 1, 12, 8))
	value.set_stylebox("disabled", "Button", box(Color("#101725"), 9, Color("#202b3e"), 1, 12, 8))
	value.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	value.set_stylebox("normal", "LineEdit", box(Color("#0d1524"), 8, BORDER, 1, 12, 9))
	value.set_stylebox("focus", "LineEdit", box(Color("#0d1524"), 8, MINT, 1, 12, 9))
	value.set_stylebox("read_only", "LineEdit", box(Color("#101827"), 8, BORDER, 1, 12, 9))
	value.set_stylebox("normal", "TextEdit", box(Color("#0b1220"), 8, BORDER, 1, 12, 10))
	value.set_stylebox("focus", "TextEdit", box(Color("#0b1220"), 8, Color("#3b4c67"), 1, 12, 10))
	value.set_stylebox("normal", "OptionButton", box(Color("#0d1524"), 8, BORDER, 1, 12, 9))
	value.set_stylebox("hover", "OptionButton", box(Color("#172137"), 8, Color("#3a4965"), 1, 12, 9))
	value.set_stylebox("pressed", "OptionButton", box(Color("#172137"), 8, MINT, 1, 12, 9))
	value.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	value.set_stylebox("panel", "PanelContainer", box(PANEL, 14, BORDER, 1, 0, 0))
	value.set_stylebox("panel", "PopupPanel", box(PANEL, 12, BORDER, 1, 8, 8))
	value.set_stylebox("panel", "Tree", box(Color("#0b1220"), 8, BORDER, 1, 8, 8))
	value.set_stylebox("selected", "Tree", box(Color("#203347"), 5, Color.TRANSPARENT, 0, 6, 4))
	return value


static func box(
		color: Color,
		radius: int = 10,
		border_color: Color = Color.TRANSPARENT,
		border_width: int = 0,
		padding_x: int = 12,
		padding_y: int = 10
) -> StyleBoxFlat:
	var value := StyleBoxFlat.new()
	value.bg_color = color
	value.corner_radius_top_left = radius
	value.corner_radius_top_right = radius
	value.corner_radius_bottom_left = radius
	value.corner_radius_bottom_right = radius
	value.border_color = border_color
	value.border_width_left = border_width
	value.border_width_top = border_width
	value.border_width_right = border_width
	value.border_width_bottom = border_width
	value.content_margin_left = padding_x
	value.content_margin_right = padding_x
	value.content_margin_top = padding_y
	value.content_margin_bottom = padding_y
	return value

