class_name OrbitalTheme
extends RefCounted

## Aerospace telemetry design system for Odisea Orbital.
## Provides shared color tokens, font builders, differentiated StyleBox states,
## and produces assets/ui/OrbitalTheme.tres as the global project theme.

const THEME_PATH := "res://assets/ui/OrbitalTheme.tres"

const PALETTE: Dictionary = {
	"bg_void": Color("#070B12"),
	"bg_panel": Color("#0F1726"),
	"bg_elevated": Color("#162135"),
	"bg_interactive": Color("#1C2A42"),
	"bg_hover": Color("#253756"),
	"bg_pressed": Color("#0C1422"),
	"bg_disabled": Color("#111622"),
	"border_subtle": Color("#283955"),
	"border_bright": Color("#47648E"),
	"accent": Color("#38BDF8"),
	"accent_soft": Color("#0EA5E9"),
	"emerald": Color("#10B981"),
	"amber": Color("#F59E0B"),
	"danger": Color("#EF4444"),
	"text_primary": Color("#F1F5F9"),
	"text_secondary": Color("#94A3B8"),
	"text_muted": Color("#64748B")
}


static func get_sans_font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["DejaVu Sans", "Liberation Sans", "Noto Sans", "FreeSans", "Sans-Serif"])
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_NORMAL
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return f


static func get_mono_font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Liberation Mono", "DejaVu Sans Mono", "Noto Sans Mono", "DejaVu Sans", "Monospace"])
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return f


static func make_box(bg: Color, border: Color, border_w: int = 1, radius: int = 6, pad_x: int = 10, pad_y: int = 6, shadow_alpha: float = 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	if shadow_alpha > 0.0:
		sb.shadow_color = Color(0.0, 0.0, 0.0, shadow_alpha)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_card_style(accent_border: Color = PALETTE["border_subtle"], bg_col: Color = PALETTE["bg_panel"], radius: int = 8) -> StyleBoxFlat:
	return make_box(bg_col, accent_border, 1, radius, 12, 10, 0.35)


static func make_pill_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	return make_box(bg_col, border_col, 1, 14, 10, 4, 0.0)


static func apply_button_variant(btn: Button, variant: String = "default") -> void:
	if btn == null:
		return
	var accent: Color = PALETTE["accent"]
	var bg_norm: Color = PALETTE["bg_interactive"]
	var bg_hov: Color = PALETTE["bg_hover"]
	var bg_prs: Color = PALETTE["bg_pressed"]
	var border_norm: Color = PALETTE["border_subtle"]
	match variant:
		"primary":
			bg_norm = Color("#0C4A6E")
			bg_hov = Color("#0369A1")
			bg_prs = Color("#082F49")
			border_norm = PALETTE["accent"]
		"success":
			bg_norm = Color("#064E3B")
			bg_hov = Color("#047857")
			bg_prs = Color("#022C22")
			border_norm = PALETTE["emerald"]
			accent = PALETTE["emerald"]
		"warning":
			bg_norm = Color("#78350F")
			bg_hov = Color("#92400E")
			bg_prs = Color("#451A03")
			border_norm = PALETTE["amber"]
			accent = PALETTE["amber"]
		"danger":
			bg_norm = Color("#7F1D1D")
			bg_hov = Color("#991B1B")
			bg_prs = Color("#450A0A")
			border_norm = PALETTE["danger"]
			accent = PALETTE["danger"]
		"ghost":
			bg_norm = Color(0.09, 0.14, 0.22, 0.72)
			bg_hov = PALETTE["bg_hover"]
			bg_prs = PALETTE["bg_pressed"]
			border_norm = PALETTE["border_subtle"]

	btn.add_theme_stylebox_override("normal", make_box(bg_norm, border_norm, 1, 6, 12, 7))
	btn.add_theme_stylebox_override("hover", make_box(bg_hov, accent, 1, 6, 12, 7))
	btn.add_theme_stylebox_override("pressed", make_box(bg_prs, accent, 2, 6, 12, 7))
	btn.add_theme_stylebox_override("focus", make_box(bg_hov, accent, 2, 6, 12, 7))
	btn.add_theme_stylebox_override("disabled", make_box(PALETTE["bg_disabled"], Color("#1E293B"), 1, 6, 12, 7))
	btn.add_theme_color_override("font_color", PALETTE["text_primary"])
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", accent.lightened(0.25))
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", PALETTE["text_muted"])
	if btn.focus_mode == Control.FOCUS_NONE:
		btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func apply_mono(lbl: Control, size_px: int = 13) -> void:
	if lbl == null:
		return
	lbl.add_theme_font_override("font", get_mono_font())
	lbl.add_theme_font_size_override("font_size", size_px)


static func apply_progress_color(bar: ProgressBar, fill_col: Color) -> void:
	if bar == null:
		return
	var bg := make_box(Color("#090F1A"), PALETTE["border_subtle"], 1, 4, 0, 0)
	var fg := make_box(fill_col, fill_col.lightened(0.25), 0, 4, 0, 0)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)


static func build_theme() -> Theme:
	var t := Theme.new()
	var sans := get_sans_font()
	var mono := get_mono_font()
	t.default_font = sans
	t.default_font_size = 14

	# Labels
	t.set_color("font_color", "Label", PALETTE["text_primary"])
	t.set_color("font_color", "RichTextLabel", PALETTE["text_primary"])
	t.set_font("mono_font", "RichTextLabel", mono)

	# Panel & PanelContainer
	var panel_sb := make_box(Color(0.06, 0.09, 0.15, 0.92), PALETTE["border_subtle"], 1, 8, 12, 10, 0.4)
	t.set_stylebox("panel", "PanelContainer", panel_sb)
	t.set_stylebox("panel", "Panel", panel_sb)

	# Button states
	t.set_stylebox("normal", "Button", make_box(PALETTE["bg_interactive"], PALETTE["border_subtle"], 1, 6, 12, 7))
	t.set_stylebox("hover", "Button", make_box(PALETTE["bg_hover"], PALETTE["accent"], 1, 6, 12, 7))
	t.set_stylebox("pressed", "Button", make_box(PALETTE["bg_pressed"], PALETTE["accent"], 2, 6, 12, 7))
	t.set_stylebox("focus", "Button", make_box(PALETTE["bg_hover"], PALETTE["accent"], 2, 6, 12, 7))
	t.set_stylebox("disabled", "Button", make_box(PALETTE["bg_disabled"], Color("#1E293B"), 1, 6, 12, 7))
	t.set_color("font_color", "Button", PALETTE["text_primary"])
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", PALETTE["accent"])
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", PALETTE["text_muted"])

	# OptionButton & CheckButton
	t.set_stylebox("normal", "CheckButton", make_box(PALETTE["bg_interactive"], PALETTE["border_subtle"], 1, 6, 10, 6))
	t.set_stylebox("hover", "CheckButton", make_box(PALETTE["bg_hover"], PALETTE["accent"], 1, 6, 10, 6))
	t.set_stylebox("pressed", "CheckButton", make_box(PALETTE["bg_pressed"], PALETTE["accent"], 1, 6, 10, 6))
	t.set_stylebox("focus", "CheckButton", make_box(PALETTE["bg_hover"], PALETTE["accent"], 2, 6, 10, 6))

	# ProgressBar
	t.set_stylebox("background", "ProgressBar", make_box(Color("#090F1A"), PALETTE["border_subtle"], 1, 4, 0, 0))
	t.set_stylebox("fill", "ProgressBar", make_box(PALETTE["accent"], PALETTE["accent"].lightened(0.25), 0, 4, 0, 0))
	t.set_color("font_color", "ProgressBar", Color.WHITE)

	# ItemList
	t.set_stylebox("panel", "ItemList", make_box(PALETTE["bg_elevated"], PALETTE["border_subtle"], 1, 6, 6, 6))
	t.set_stylebox("selected", "ItemList", make_box(Color("#0E3A5C"), PALETTE["accent"], 1, 5, 8, 5))
	t.set_stylebox("selected_focus", "ItemList", make_box(Color("#0E4770"), PALETTE["accent"], 2, 5, 8, 5))
	t.set_stylebox("hovered", "ItemList", make_box(PALETTE["bg_hover"], PALETTE["border_bright"], 1, 5, 8, 5))
	t.set_stylebox("focus", "ItemList", make_box(Color.TRANSPARENT, PALETTE["accent"], 1, 6, 0, 0))
	t.set_color("font_color", "ItemList", PALETTE["text_primary"])
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_color("font_hovered_color", "ItemList", Color.WHITE)

	# TabBar
	t.set_stylebox("tab_unselected", "TabBar", make_box(PALETTE["bg_panel"], PALETTE["border_subtle"], 1, 5, 10, 6))
	t.set_stylebox("tab_hovered", "TabBar", make_box(PALETTE["bg_hover"], PALETTE["border_bright"], 1, 5, 10, 6))
	t.set_stylebox("tab_selected", "TabBar", make_box(Color("#0C3A5B"), PALETTE["accent"], 1, 5, 10, 6))
	t.set_stylebox("tab_focus", "TabBar", make_box(Color("#0C3A5B"), PALETTE["accent"], 2, 5, 10, 6))
	t.set_color("font_selected_color", "TabBar", Color.WHITE)
	t.set_color("font_unselected_color", "TabBar", PALETTE["text_secondary"])

	# ScrollBars
	t.set_stylebox("scroll", "VScrollBar", make_box(Color("#090F1A"), Color("#1E293B"), 0, 4, 2, 2))
	t.set_stylebox("grabber", "VScrollBar", make_box(Color("#334155"), Color("#475569"), 0, 4, 0, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", make_box(PALETTE["accent_soft"], PALETTE["accent"], 0, 4, 0, 0))
	t.set_stylebox("scroll", "HScrollBar", make_box(Color("#090F1A"), Color("#1E293B"), 0, 4, 2, 2))
	t.set_stylebox("grabber", "HScrollBar", make_box(Color("#334155"), Color("#475569"), 0, 4, 0, 0))
	t.set_stylebox("grabber_highlight", "HScrollBar", make_box(PALETTE["accent_soft"], PALETTE["accent"], 0, 4, 0, 0))

	# Sliders
	t.set_stylebox("slider", "HSlider", make_box(Color("#0B1322"), PALETTE["border_subtle"], 1, 4, 4, 4))
	t.set_stylebox("grabber_area", "HSlider", make_box(PALETTE["accent_soft"], PALETTE["accent"], 0, 4, 0, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", make_box(PALETTE["accent"], Color.WHITE, 0, 4, 0, 0))

	# Dialogs & Tooltips
	var dlg_sb := make_box(PALETTE["bg_panel"], PALETTE["accent_soft"], 1, 10, 16, 14, 0.55)
	t.set_stylebox("panel", "AcceptDialog", dlg_sb)
	t.set_stylebox("panel", "ConfirmationDialog", dlg_sb)
	t.set_stylebox("panel", "PopupPanel", dlg_sb)
	t.set_stylebox("panel", "TooltipPanel", make_box(Color(0.04, 0.07, 0.13, 0.96), PALETTE["accent_soft"], 1, 6, 10, 7, 0.45))
	t.set_color("font_color", "TooltipLabel", PALETTE["text_primary"])
	t.set_font_size("font_size", "TooltipLabel", 12)

	return t


static func save_theme_resource() -> int:
	var theme := build_theme()
	return ResourceSaver.save(theme, THEME_PATH)
