class_name GameFonts
extends RefCounted
## 免费中文字体：思源黑体做正文，得意黑做标题。

const UI_PATH := "res://fonts/SourceHanSansSC-Medium.otf"
const DISPLAY_PATH := "res://fonts/SmileySans-Oblique.ttf"

static var ui_font: Font
static var display_font: Font


static func install() -> void:
	if ResourceLoader.exists(UI_PATH):
		ui_font = load(UI_PATH)
	if ResourceLoader.exists(DISPLAY_PATH):
		display_font = load(DISPLAY_PATH)
	if display_font is FontFile and ui_font:
		(display_font as FontFile).fallbacks = [ui_font]
	if ui_font:
		ThemeDB.fallback_font = ui_font
		ThemeDB.fallback_font_size = 16


static func apply_ui(control: Control) -> void:
	if control and ui_font:
		control.add_theme_font_override("font", ui_font)


static func apply_display(control: Control) -> void:
	if control == null:
		return
	if display_font:
		control.add_theme_font_override("font", display_font)
	elif ui_font:
		control.add_theme_font_override("font", ui_font)
