extends RefCounted

const L := preload("res://scripts/i18n.gd")
const BG := Color("#0b1420")
const PANEL := Color("#142330")
const LINE := Color("#314652")
const TEXT := Color("#edf3f4")
const MUTED := Color("#a6b8c4")
const CYAN := Color("#7ce2ec")
const AMBER := Color("#f3c280")
const CORAL := Color("#ee946a")
const RED := Color("#ff9393")
const HEADING := preload("res://assets/fonts/BarlowSemiCondensed-SemiBold.ttf")
const MONO := preload("res://assets/fonts/IBM-Plex-Mono.ttf")

static func label(value: String, font_size: int = 18, color: Color = TEXT) -> Label:
	var node := Label.new()
	node.text = value
	node.language = L.locale()
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node

static func wrap(value: String, font_size: int = 18, color: Color = TEXT) -> Label:
	var node := label(value, font_size, color)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return node

static func heading(value: String, font_size: int = 32, color: Color = TEXT) -> Label:
	var node := label(value, font_size, color)
	node.add_theme_font_override("font", L.font(true) if L.is_ar() else HEADING)
	return node

static func mono(value: String, font_size: int = 14, color: Color = CYAN) -> Label:
	var node := label(value, font_size, color)
	node.add_theme_font_override("font", L.font() if L.is_ar() else MONO)
	return node

static func vbox(gap: int = 12) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	return node

static func hbox(gap: int = 12) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	return node

static func fill(node: Control) -> Control:
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return node

static func panel(child: Control = null) -> PanelContainer:
	var node := PanelContainer.new()
	if child != null:
		node.add_child(child)
	return node

static func button(value: String, action: Callable = Callable(), kind: String = "normal") -> Button:
	var node := Button.new()
	node.text = value
	node.language = L.locale()
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if action.is_valid():
		node.pressed.connect(action)
	if kind in ["primary", "accent"]:
		node.theme_type_variation = &"PrimaryButton"
	elif kind in ["quiet", "ghost", "secondary"]:
		node.theme_type_variation = &"QuietButton"
	return node

static func box(background: Color, border: Color = LINE, margin: int = 12, radius: int = 6) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style

static func make_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 16
	if L.is_ar():
		result.default_font = L.font()
	result.set_color("font_color", "Label", TEXT)
	result.set_color("default_color", "RichTextLabel", TEXT)
	result.set_stylebox("panel", "PanelContainer", box(PANEL, LINE, 12))
	result.set_stylebox("panel", "TooltipPanel", box(Color("#183040"), LINE, 8, 4))
	for variation in [&"PrimaryButton", &"QuietButton"]:
		result.set_type_variation(variation, &"Button")
	_set_button(result, &"Button", Color("#21313e"), Color("#294252"), Color("#315567"), TEXT, LINE)
	_set_button(result, &"QuietButton", Color("#152029"), Color("#203340"), Color("#294857"), TEXT, LINE)
	_set_button(result, &"PrimaryButton", CYAN, Color("#b4f5f7"), Color("#65bfca"), BG, CYAN)
	result.set_color("font_color", "CheckButton", TEXT)
	result.set_color("font_hover_color", "CheckButton", CYAN)
	result.set_color("font_pressed_color", "CheckButton", TEXT)
	result.set_stylebox("slider", "HSlider", box(Color("#283c49"), LINE, 3, 4))
	result.set_stylebox("grabber_area", "HSlider", box(Color("#416f7d"), Color("#416f7d"), 3, 4))
	result.set_stylebox("grabber_area_highlight", "HSlider", box(Color("#53a0ad"), CYAN, 3, 4))
	var focus := box(Color.TRANSPARENT, AMBER, 0, 5)
	focus.set_border_width_all(2)
	result.set_stylebox("focus", "CheckButton", focus)
	result.set_stylebox("focus", "HSlider", focus)
	return result

static func _set_button(result: Theme, type: StringName, normal: Color, hover: Color, press: Color, ink: Color, border: Color) -> void:
	for key in ["normal", "hover", "pressed", "disabled", "focus"]:
		var background: Color = {"normal": normal, "hover": hover, "pressed": press, "disabled": Color("#1b2730"), "focus": Color.TRANSPARENT}[key]
		var line := AMBER if key == "focus" else border
		var style := box(background, line, 7, 5)
		style.content_margin_left = 12
		style.content_margin_right = 12
		if key == "focus":
			style.set_border_width_all(2)
		result.set_stylebox(key, type, style)
	for key in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		result.set_color(key, type, ink)
	result.set_color("font_disabled_color", type, Color("#8195a3"))
