extends RefCounted
class_name UIStyles

static func label(lbl: Control, font_size: int, font: Font) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", Color(0.91, 0.91, 0.91))
	if font:
		lbl.add_theme_font_override("font", font)

static func menu_button(btn: Button, font_size: int, font: Font) -> void:
	label(btn, font_size, font)
	btn.flat = true
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.focus_mode = Control.FOCUS_NONE
