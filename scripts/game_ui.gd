class_name GameUI
extends CanvasLayer
## All menus and the in-game HUD. Built in code so the project has a single
## tiny main scene and remains easy to inspect.

signal start_requested
signal pause_requested
signal resume_requested
signal restart_requested
signal title_requested
signal audio_toggle_requested

const FONT := preload("res://assets/fonts/NotoSansSC-VF.ttf")
const TEX_BTN := preload("res://assets/art/ui/btn-normal.png")
const TEX_PANEL := preload("res://assets/art/ui/panel-normal.png")
const TEX_CLOSE := preload("res://assets/art/ui/btn-close.png")
const TEX_PLAYER := preload("res://assets/art/player/ship_0002.png")
const TEX_PROP_LIFE := preload("res://assets/art/prop/tile_0024.png")
const TEX_PROP_SHIELD := preload("res://assets/art/prop/tile_0026.png")
const TEX_PROP_BOMB := preload("res://assets/art/prop/tile_0025.png")
const TitleShowcaseScript := preload("res://scripts/title_showcase.gd")

const HUD_HEIGHT := 118.0
const MAX_LIVES := 5
const MAX_SHIELD := 3.0

const COLOR_TEXT := Color("#f4fbff")
const COLOR_MUTED := Color("#a7c3dd")
const COLOR_CYAN := Color("#7be7ff")
const COLOR_GOLD := Color("#ffd166")
const COLOR_ORANGE := Color("#ff9f43")
const COLOR_OUTLINE := Color("#07111f")
const WGHT_TAG := 0x77676874  # OpenType 'wght' axis tag

var _font_regular: FontVariation
var _font_bold: FontVariation
var _font_heavy: FontVariation

var _root: Control
var _hud: Control
var _hud_tween: Tween
var _score_number: PixelNumber
var _lives_icons: Array[TextureRect] = []
var _paused_button: Button
var _shield_bar: ProgressBar
var _shield_time_label: Label
var _shield_icon: TextureRect
var _last_lives: int = -1

var _title_screen: Control
var _title_tween: Tween
var _title_best_number: PixelNumber

var _pause_overlay: Control
var _pause_tween: Tween
var _pause_score_number: PixelNumber
var _audio_button: Button

var _game_over_overlay: Control
var _game_over_tween: Tween
var _game_over_score_number: PixelNumber
var _game_over_best_number: PixelNumber
var _record_label: Label
var _stat_time_label: Label
var _stat_kills_label: Label

var _flash_rect: ColorRect
var _flash_tween: Tween

var _banner_holder: Control
var _banner_title: Label
var _banner_subtitle: Label
var _banner_tween: Tween


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_fonts()

	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_fill(_root)

	_build_hud()
	_build_flash()
	_build_banner()
	_build_title()
	_build_pause()
	_build_game_over()

	_hide_all_screens()


func _build_fonts() -> void:
	_font_regular = _variation(500, 0.0)
	_font_bold = _variation(700, 0.0)
	_font_heavy = _variation(900, 0.0)


func _variation(weight: int, embolden: float) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = FONT
	font.variation_opentype = {WGHT_TAG: weight}
	font.variation_embolden = embolden
	return font


func _label(text: String, font: Font, size: int, color: Color, outline_size: int = 0, outline_color: Color = COLOR_OUTLINE, shadow: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if outline_size > 0:
		label.add_theme_color_override("font_outline_color", outline_color)
		label.add_theme_constant_override("outline_size", outline_size)
	if shadow:
		label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
		label.add_theme_constant_override("shadow_offset_x", 4)
		label.add_theme_constant_override("shadow_offset_y", 5)
	return label


func _button_style(tint: Color) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = TEX_BTN
	style.texture_margin_left = 4.0
	style.texture_margin_top = 4.0
	style.texture_margin_right = 4.0
	style.texture_margin_bottom = 4.0
	style.modulate_color = tint
	style.content_margin_left = 22.0
	style.content_margin_right = 22.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 11.0
	return style


func _make_button(text: String, min_size: Vector2, font_size: int, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _font_bold)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color("#fff8e9"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color("#ffe6bd"))
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_outline_color", Color("#3b1a16"))
	button.add_theme_constant_override("outline_size", 3)
	button.add_theme_color_override("font_shadow_color", Color(0.15, 0.06, 0.03, 0.5))
	button.add_theme_constant_override("shadow_offset_x", 2)
	button.add_theme_constant_override("shadow_offset_y", 2)
	var base_tint := Color(1.0, 0.9, 0.7) if primary else Color(0.93, 0.9, 0.86)
	button.add_theme_stylebox_override("normal", _button_style(base_tint))
	button.add_theme_stylebox_override("hover", _button_style(base_tint.lightened(0.12)))
	button.add_theme_stylebox_override("pressed", _button_style(base_tint.darkened(0.16)))
	button.add_theme_stylebox_override("disabled", _button_style(base_tint.darkened(0.3)))
	button.add_theme_stylebox_override("focus", _button_style(Color(0, 0, 0, 0)))
	return button


func _panel_style(margin: float = 26.0, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = TEX_PANEL
	style.texture_margin_left = 5.0
	style.texture_margin_top = 5.0
	style.texture_margin_right = 5.0
	style.texture_margin_bottom = 5.0
	style.modulate_color = tint
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style


func _make_flat_panel(bg: Color, border: Color, radius: int = 8, margin: float = 10.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style


func _make_close_button(size: float = 42.0) -> TextureButton:
	var button := TextureButton.new()
	button.texture_normal = TEX_CLOSE
	button.texture_hover = TEX_CLOSE
	button.texture_pressed = TEX_CLOSE
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = Vector2(size, size)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.modulate = Color(1.0, 0.96, 0.9, 0.98)
	return button


func _fill(control: Control) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 1.0
	control.anchor_bottom = 1.0
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0


func _ignore_mouse_recursive(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse_recursive(child)


# ---------------------------------------------------------------------------
# HUD
# ---------------------------------------------------------------------------

func _build_hud() -> void:
	_hud = Control.new()
	_hud.name = "HUD"
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)
	_fill(_hud)
	_hud.visible = false

	var top_bar := ColorRect.new()
	top_bar.color = Color(0.02, 0.055, 0.115, 0.94)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(top_bar)
	top_bar.anchor_left = 0.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_left = 0.0
	top_bar.offset_right = 0.0
	top_bar.offset_top = 0.0
	top_bar.offset_bottom = HUD_HEIGHT

	var accent := ColorRect.new()
	accent.color = Color(0.32, 0.84, 1.0, 0.72)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(accent)
	accent.anchor_left = 0.0
	accent.anchor_top = 0.0
	accent.anchor_right = 1.0
	accent.anchor_bottom = 0.0
	accent.offset_left = 0.0
	accent.offset_right = 0.0
	accent.offset_top = HUD_HEIGHT - 2.0
	accent.offset_bottom = HUD_HEIGHT

	var accent_left := ColorRect.new()
	accent_left.color = Color(1.0, 0.72, 0.32, 0.9)
	accent_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(accent_left)
	accent_left.anchor_left = 0.0
	accent_left.anchor_top = 0.0
	accent_left.anchor_right = 0.0
	accent_left.anchor_bottom = 0.0
	accent_left.offset_left = 0.0
	accent_left.offset_right = 132.0
	accent_left.offset_top = HUD_HEIGHT - 2.0
	accent_left.offset_bottom = HUD_HEIGHT

	var score_caption := _label("得分", _font_bold, 15, Color("#8bd7fa"), 3)
	score_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hud.add_child(score_caption)
	score_caption.position = Vector2(20.0, 5.0)
	score_caption.size = Vector2(100.0, 22.0)

	_score_number = PixelNumber.new()
	_score_number.configure(3, 0, Color("#fff7e4"), 0)
	_hud.add_child(_score_number)
	_score_number.position = Vector2(20.0, 26.0)

	var lives_box := HBoxContainer.new()
	lives_box.name = "Lives"
	lives_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	lives_box.add_theme_constant_override("separation", 4)
	lives_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(lives_box)
	lives_box.position = Vector2(20.0, 76.0)
	lives_box.size = Vector2(248.0, 34.0)

	var lives_caption := _label("生命", _font_regular, 16, Color("#c7e1f4"), 3)
	lives_caption.custom_minimum_size = Vector2(38.0, 0.0)
	lives_caption.size_flags_vertical = Control.SIZE_FILL
	lives_box.add_child(lives_caption)

	for i in MAX_LIVES:
		var icon := TextureRect.new()
		icon.texture = TEX_PLAYER
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(32.0, 32.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lives_box.add_child(icon)
		_lives_icons.append(icon)

	_paused_button = _make_button("暂停", Vector2(64.0, 50.0), 18, false)
	_hud.add_child(_paused_button)
	_paused_button.anchor_left = 1.0
	_paused_button.anchor_right = 1.0
	_paused_button.anchor_top = 0.0
	_paused_button.anchor_bottom = 0.0
	_paused_button.offset_left = -84.0
	_paused_button.offset_right = -18.0
	_paused_button.offset_top = 12.0
	_paused_button.offset_bottom = 62.0
	_paused_button.pressed.connect(func() -> void: pause_requested.emit())

	var shield_box := HBoxContainer.new()
	shield_box.name = "Shield"
	shield_box.alignment = BoxContainer.ALIGNMENT_END
	shield_box.add_theme_constant_override("separation", 5)
	shield_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(shield_box)
	shield_box.anchor_left = 1.0
	shield_box.anchor_right = 1.0
	shield_box.anchor_top = 0.0
	shield_box.anchor_bottom = 0.0
	shield_box.offset_left = -266.0
	shield_box.offset_right = -18.0
	shield_box.offset_top = 72.0
	shield_box.offset_bottom = 102.0

	_shield_icon = TextureRect.new()
	_shield_icon.texture = TEX_PROP_SHIELD
	_shield_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shield_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shield_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_shield_icon.custom_minimum_size = Vector2(24.0, 24.0)
	_shield_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_shield_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield_box.add_child(_shield_icon)

	var shield_caption := _label("护盾", _font_regular, 15, Color("#c7e1f4"), 3)
	shield_caption.custom_minimum_size = Vector2(34.0, 0.0)
	shield_box.add_child(shield_caption)

	_shield_bar = ProgressBar.new()
	_shield_bar.max_value = MAX_SHIELD
	_shield_bar.value = 0.0
	_shield_bar.show_percentage = false
	_shield_bar.custom_minimum_size = Vector2(92.0, 12.0)
	_shield_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_shield_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#081a2b")
	bar_bg.border_color = Color(0.55, 0.86, 1.0, 0.35)
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(2)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color("#4fdcff")
	bar_fill.set_corner_radius_all(2)
	_shield_bar.add_theme_stylebox_override("background", bar_bg)
	_shield_bar.add_theme_stylebox_override("fill", bar_fill)
	shield_box.add_child(_shield_bar)

	_shield_time_label = _label("待命", _font_bold, 15, COLOR_MUTED, 3)
	_shield_time_label.custom_minimum_size = Vector2(52.0, 0.0)
	_shield_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	shield_box.add_child(_shield_time_label)


func _build_flash() -> void:
	_flash_rect = ColorRect.new()
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.visible = false
	_root.add_child(_flash_rect)
	_fill(_flash_rect)


func _build_banner() -> void:
	_banner_holder = Control.new()
	_banner_holder.name = "Banner"
	_banner_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_holder.visible = false
	_root.add_child(_banner_holder)
	_banner_holder.anchor_left = 0.0
	_banner_holder.anchor_right = 1.0
	_banner_holder.anchor_top = 0.0
	_banner_holder.anchor_bottom = 0.0
	_banner_holder.offset_left = 0.0
	_banner_holder.offset_right = 0.0
	_banner_holder.offset_top = 148.0
	_banner_holder.offset_bottom = 238.0

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_holder.add_child(center)
	_fill(center)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _make_flat_panel(Color(0.015, 0.04, 0.09, 0.78), Color(1.0, 0.78, 0.36, 0.55), 4, 10.0))
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)

	_banner_title = _label("", _font_heavy, 32, Color("#ffe27a"), 7, Color("#1a1328"), true)
	box.add_child(_banner_title)
	_banner_subtitle = _label("", _font_regular, 15, Color("#d7edff"), 4)
	box.add_child(_banner_subtitle)


# ---------------------------------------------------------------------------
# Title screen
# ---------------------------------------------------------------------------

func _build_title() -> void:
	_title_screen = Control.new()
	_title_screen.name = "TitleScreen"
	_title_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	_title_screen.visible = false
	_root.add_child(_title_screen)
	_fill(_title_screen)

	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.03, 0.075, 0.34)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_screen.add_child(dim)
	_fill(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_screen.add_child(center)
	_fill(center)

	var column := VBoxContainer.new()
	column.name = "TitleColumn"
	column.custom_minimum_size = Vector2(552.0, 0.0)
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(column)

	var code_label := _label("P I X E L   A I R   S T R I K E", _font_bold, 17, COLOR_CYAN, 5, Color("#0b1c33"))
	column.add_child(code_label)

	var title_label := _label("像素飞机大战", _font_heavy, 66, Color("#ffe27a"), 14, Color("#0a1630"), true)
	title_label.custom_minimum_size = Vector2(0.0, 92.0)
	column.add_child(title_label)

	var subtitle := _label("竖版像素空战 · 极限生存挑战", _font_bold, 18, Color("#dff3ff"), 5, Color("#0b1c33"))
	column.add_child(subtitle)

	var showcase := TitleShowcaseScript.new()
	showcase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(showcase)

	var start_button := _make_button("开始战斗", Vector2(320.0, 78.0), 32, true)
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_button.pressed.connect(func() -> void: start_requested.emit())
	column.add_child(start_button)

	var best_row := HBoxContainer.new()
	best_row.alignment = BoxContainer.ALIGNMENT_CENTER
	best_row.add_theme_constant_override("separation", 10)
	best_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(best_row)

	var best_caption := _label("最高分", _font_regular, 16, Color("#cfe6f9"), 3)
	best_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	best_row.add_child(best_caption)

	_title_best_number = PixelNumber.new()
	_title_best_number.configure(2, 0, COLOR_GOLD, 0, 6)
	_title_best_number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	best_row.add_child(_title_best_number)

	var legend := PanelContainer.new()
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_theme_stylebox_override("panel", _make_flat_panel(Color(0.02, 0.055, 0.12, 0.72), Color(0.4, 0.82, 1.0, 0.28), 6, 9.0))
	column.add_child(legend)

	var legend_row := HBoxContainer.new()
	legend_row.alignment = BoxContainer.ALIGNMENT_CENTER
	legend_row.add_theme_constant_override("separation", 16)
	legend_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_child(legend_row)
	legend_row.add_child(_make_legend_chip(TEX_PROP_LIFE, "生命 +1", Color("#ff9fb0")))
	legend_row.add_child(_make_legend_chip(TEX_PROP_SHIELD, "护盾 3 秒无敌", Color("#8eeeff")))
	legend_row.add_child(_make_legend_chip(TEX_PROP_BOMB, "炸弹 全屏清屏", Color("#ffc46b")))

	var footer := _label("拖动屏幕或方向键移动 · 自动开火", _font_regular, 15, Color("#b9d4ea"), 3)
	column.add_child(footer)


func _make_legend_chip(texture: Texture2D, text: String, color: Color) -> HBoxContainer:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override("separation", 5)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = texture
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(25.0, 25.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(icon)
	var label := _label(text, _font_regular, 15, color, 3)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_child(label)
	return chip


# ---------------------------------------------------------------------------
# Pause overlay
# ---------------------------------------------------------------------------

func _build_pause() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.visible = false
	_root.add_child(_pause_overlay)
	_fill(_pause_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.022, 0.055, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(dim)
	_fill(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(center)
	_fill(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(442.0, 0.0)
	panel.add_theme_stylebox_override("panel", _panel_style(28.0, Color(0.96, 0.93, 0.9)))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 6)
	column.add_child(header)
	var header_spacer := Control.new()
	header_spacer.custom_minimum_size = Vector2(42.0, 42.0)
	header_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(header_spacer)
	var title := _label("游戏暂停", _font_heavy, 38, Color("#fff5df"), 7, Color("#2a1514"), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := _make_close_button(42.0)
	close_button.tooltip_text = "继续游戏"
	close_button.pressed.connect(func() -> void: resume_requested.emit())
	header.add_child(close_button)

	column.add_child(_label("P A U S E D", _font_bold, 14, Color("#83e6ff"), 4, Color("#122236")))

	var divider := ColorRect.new()
	divider.color = Color(1.0, 0.92, 0.8, 0.24)
	divider.custom_minimum_size = Vector2(0.0, 2.0)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(divider)

	var score_row := HBoxContainer.new()
	score_row.alignment = BoxContainer.ALIGNMENT_CENTER
	score_row.add_theme_constant_override("separation", 12)
	score_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(score_row)
	var score_caption := _label("当前得分", _font_regular, 17, Color("#ffe6d4"), 3, Color("#2a1514"))
	score_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score_row.add_child(score_caption)
	_pause_score_number = PixelNumber.new()
	_pause_score_number.configure(3, 0, Color("#fff2c4"), 0)
	_pause_score_number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score_row.add_child(_pause_score_number)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 2.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)

	var resume_button := _make_button("继续游戏", Vector2(310.0, 64.0), 27, true)
	resume_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	column.add_child(resume_button)

	var restart_button := _make_button("重新开始", Vector2(280.0, 54.0), 22, false)
	restart_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	column.add_child(restart_button)

	var title_button := _make_button("返回标题", Vector2(280.0, 54.0), 22, false)
	title_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_button.pressed.connect(func() -> void: title_requested.emit())
	column.add_child(title_button)

	_audio_button = _make_button("音效：开", Vector2(210.0, 40.0), 16, false)
	_audio_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_audio_button.pressed.connect(func() -> void: audio_toggle_requested.emit())
	column.add_child(_audio_button)

	column.add_child(_label("按 Esc 或 P 也可以继续", _font_regular, 13, Color("#ecd8c8"), 3, Color("#2a1514")))


# ---------------------------------------------------------------------------
# Game over overlay
# ---------------------------------------------------------------------------

func _build_game_over() -> void:
	_game_over_overlay = Control.new()
	_game_over_overlay.name = "GameOverOverlay"
	_game_over_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_game_over_overlay.visible = false
	_root.add_child(_game_over_overlay)
	_fill(_game_over_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.006, 0.016, 0.045, 0.76)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_over_overlay.add_child(dim)
	_fill(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_over_overlay.add_child(center)
	_fill(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(470.0, 0.0)
	panel.add_theme_stylebox_override("panel", _panel_style(28.0, Color(0.94, 0.93, 0.95)))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)

	column.add_child(_label("G A M E   O V E R", _font_bold, 15, Color("#ffbf74"), 4, Color("#27151a")))
	column.add_child(_label("战机坠毁", _font_heavy, 44, Color("#ffe3d2"), 8, Color("#451318"), true))
	column.add_child(_label("本次空战结束，向更高的纪录发起冲击！", _font_regular, 15, Color("#f5dfce"), 3, Color("#2a1514")))

	var divider := ColorRect.new()
	divider.color = Color(1.0, 0.92, 0.8, 0.24)
	divider.custom_minimum_size = Vector2(0.0, 2.0)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(divider)

	column.add_child(_label("最终得分", _font_bold, 16, Color("#ffe7c9"), 3, Color("#2a1514")))

	var score_row := HBoxContainer.new()
	score_row.alignment = BoxContainer.ALIGNMENT_CENTER
	score_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(score_row)
	_game_over_score_number = PixelNumber.new()
	_game_over_score_number.configure(4, 0, Color("#fff1b8"), 0)
	_game_over_score_number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score_row.add_child(_game_over_score_number)

	var best_row := HBoxContainer.new()
	best_row.alignment = BoxContainer.ALIGNMENT_CENTER
	best_row.add_theme_constant_override("separation", 10)
	best_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(best_row)
	var best_caption := _label("最高分", _font_regular, 16, Color("#ffe4c5"), 3, Color("#2a1514"))
	best_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	best_row.add_child(best_caption)
	_game_over_best_number = PixelNumber.new()
	_game_over_best_number.configure(2, 0, COLOR_GOLD, 0)
	_game_over_best_number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	best_row.add_child(_game_over_best_number)

	_record_label = _label("★ 新纪录 ★", _font_bold, 18, Color("#ffe27a"), 4, Color("#2a1514"))
	_record_label.visible = false
	column.add_child(_record_label)

	var stats_row := HBoxContainer.new()
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 24)
	stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(stats_row)
	_stat_time_label = _label("存活 00:00", _font_regular, 15, Color("#f5dfce"), 3, Color("#2a1514"))
	stats_row.add_child(_stat_time_label)
	_stat_kills_label = _label("击坠 0", _font_regular, 15, Color("#f5dfce"), 3, Color("#2a1514"))
	stats_row.add_child(_stat_kills_label)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 2.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)

	var restart_button := _make_button("再来一局", Vector2(310.0, 66.0), 28, true)
	restart_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	column.add_child(restart_button)

	var title_button := _make_button("返回标题", Vector2(280.0, 54.0), 22, false)
	title_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_button.pressed.connect(func() -> void: title_requested.emit())
	column.add_child(title_button)


# ---------------------------------------------------------------------------
# Public API used by the game controller
# ---------------------------------------------------------------------------

func _hide_all_screens() -> void:
	_hud.visible = false
	_title_screen.visible = false
	_pause_overlay.visible = false
	_game_over_overlay.visible = false
	_banner_holder.visible = false
	_flash_rect.visible = false


func show_title(best_score: int) -> void:
	_title_best_number.set_value(best_score)
	_hide_all_screens()
	_title_screen.visible = true
	_title_screen.modulate.a = 0.0
	if _title_tween and _title_tween.is_valid():
		_title_tween.kill()
	_title_tween = create_tween()
	_title_tween.tween_property(_title_screen, "modulate:a", 1.0, 0.35)


func hide_title() -> void:
	if _title_tween and _title_tween.is_valid():
		_title_tween.kill()
	_title_screen.visible = false


func show_hud() -> void:
	_hud.visible = true
	if _hud_tween and _hud_tween.is_valid():
		_hud_tween.kill()
	_hud.modulate.a = 0.0
	_hud_tween = create_tween()
	_hud_tween.tween_property(_hud, "modulate:a", 1.0, 0.25)


func show_pause(score: int) -> void:
	_pause_score_number.set_value(score)
	_banner_holder.visible = false
	_pause_overlay.visible = true
	_pause_overlay.modulate.a = 0.0
	if _pause_tween and _pause_tween.is_valid():
		_pause_tween.kill()
	_pause_tween = create_tween()
	_pause_tween.tween_property(_pause_overlay, "modulate:a", 1.0, 0.16)


func hide_pause() -> void:
	if _pause_tween and _pause_tween.is_valid():
		_pause_tween.kill()
	_pause_overlay.visible = false


func show_game_over(score: int, best: int, new_record: bool, elapsed: float, kills: int) -> void:
	_game_over_score_number.set_value(score)
	_game_over_best_number.set_value(best)
	_record_label.visible = new_record
	_stat_time_label.text = "存活 %s" % _format_time(elapsed)
	_stat_kills_label.text = "击坠 %d" % kills
	_banner_holder.visible = false
	_pause_overlay.visible = false
	_game_over_overlay.visible = true
	_game_over_overlay.modulate.a = 0.0
	if _game_over_tween and _game_over_tween.is_valid():
		_game_over_tween.kill()
	_game_over_tween = create_tween()
	_game_over_tween.tween_property(_game_over_overlay, "modulate:a", 1.0, 0.3)


func hide_game_over() -> void:
	if _game_over_tween and _game_over_tween.is_valid():
		_game_over_tween.kill()
	_game_over_overlay.visible = false


func update_hud(score: int, lives_value: int, shield_time: float) -> void:
	_score_number.set_value(score)
	if lives_value != _last_lives:
		_last_lives = lives_value
		for i in _lives_icons.size():
			_lives_icons[i].modulate = Color(1.0, 1.0, 1.0, 1.0) if i < lives_value else Color(0.35, 0.44, 0.56, 0.4)
	var active := shield_time > 0.0
	_shield_bar.value = shield_time if active else 0.0
	if active:
		_shield_bar.modulate.a = 1.0
		_shield_icon.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_shield_time_label.text = "%.1fs" % shield_time
		_shield_time_label.add_theme_color_override("font_color", Color("#91f3ff"))
	else:
		_shield_bar.modulate.a = 0.4
		_shield_icon.modulate = Color(0.55, 0.66, 0.78, 0.5)
		_shield_time_label.text = "待命"
		_shield_time_label.add_theme_color_override("font_color", COLOR_MUTED)


func reset_hud_lives_cache() -> void:
	_last_lives = -1


func flash_screen(color: Color, duration: float) -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_rect.color = color
	_flash_rect.visible = true
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_rect, "color", Color(color.r, color.g, color.b, 0.0), maxf(duration, 0.05))
	_flash_tween.tween_callback(func() -> void: _flash_rect.visible = false)


func show_banner(title: String, subtitle: String = "", hold_time: float = 1.1) -> void:
	_banner_title.text = title
	_banner_subtitle.text = subtitle
	_banner_subtitle.visible = subtitle != ""
	_banner_holder.visible = true
	_banner_holder.modulate.a = 0.0
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_holder, "modulate:a", 1.0, 0.16)
	_banner_tween.tween_interval(hold_time)
	_banner_tween.tween_property(_banner_holder, "modulate:a", 0.0, 0.32)
	_banner_tween.tween_callback(func() -> void: _banner_holder.visible = false)


func hide_banner() -> void:
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_holder.visible = false


func set_audio_enabled(enabled: bool) -> void:
	if _audio_button:
		_audio_button.text = "音效：开" if enabled else "音效：关"


func _format_time(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d" % [total / 60, total % 60]
