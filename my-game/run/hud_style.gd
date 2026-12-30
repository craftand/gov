class_name HudStyle
extends RefCounted
## The look shared by the Wind readout, the Score panel and the floating text: a dark rounded panel and white outlined text.

const PANEL_COLOR := Color(0.07, 0.1, 0.18, 0.72)
const PANEL_RADIUS := 12
const FONT_COLOR := Color.WHITE
const OUTLINE_COLOR := Color(0.05, 0.08, 0.15)
const OUTLINE_SIZE := 6
## For text in the world, drawn at a larger size.
const WORLD_OUTLINE_SIZE := 12
## World text is sized as if seen from 1 m away; at this pixel size a 64 px font is about 55 px tall on a 1080p screen.
const WORLD_PIXEL_SIZE := 0.0012


## The rounded dark box behind a readout; `padding` is the margin around its content.
static func panel(padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(PANEL_RADIUS)
	style.set_content_margin_all(padding)
	return style


static func style_label(label: Label, font_size: int) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", FONT_COLOR)
	label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", OUTLINE_SIZE)


## Makes `label` readable from the Gull's height: a billboard of constant screen size that nothing hides.
static func style_world_label(label: Label3D, font_size: int) -> void:
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.no_depth_test = true
	label.pixel_size = WORLD_PIXEL_SIZE
	label.font_size = font_size
	label.outline_modulate = OUTLINE_COLOR
	label.outline_size = WORLD_OUTLINE_SIZE
	# Tweens move these on idle frames, so physics smoothing must not lag behind them.
	label.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
