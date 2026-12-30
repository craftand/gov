class_name WindHud
extends CanvasLayer
## Top-right readout of the Wind: an arrow showing where it blows relative to the Gull's heading (up is a tailwind) and its speed.

## Below this speed the readout is dimmed, since the direction means little.
const CALM_SPEED := 0.5
const CALM_ALPHA := 0.35
const MARGIN := 24.0
const ARROW_CENTER := Vector2(-60.0, 60.0)
const ARROW_POINTS := [Vector2(0, -22), Vector2(14, 14), Vector2(0, 6), Vector2(-14, 14)]
const ARROW_COLOR := Color(0.9, 0.95, 1.0)
const FONT_SIZE := 20
const FONT_COLOR := Color.WHITE
const FONT_OUTLINE_SIZE := 6
const FONT_OUTLINE_COLOR := Color(0.05, 0.08, 0.15)
const PANEL_RECT := Rect2(-176.0, 0.0, 176.0, 144.0)
const PANEL_COLOR := Color(0.07, 0.1, 0.18, 0.72)
const PANEL_RADIUS := 12

var _root := Control.new()
var _arrow := Polygon2D.new()
var _label := Label.new()


## The text for a Wind of `speed` metres per second.
static func label_text(speed: float) -> String:
	return "Wind %.1f m/s" % speed


## Screen rotation (radians, clockwise) of an arrow showing `wind` for a Gull yawed by `gull_yaw`: 0 points up (tailwind), PI/2 right.
static func relative_angle(wind: Vector3, gull_yaw: float) -> float:
	var local := Basis(Vector3.UP, gull_yaw).inverse() * wind
	return atan2(local.x, -local.z)


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_root.position = Vector2(-MARGIN, MARGIN)
	add_child(_root)
	var panel := Panel.new()
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(PANEL_RADIUS)
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)
	_arrow.polygon = PackedVector2Array(ARROW_POINTS)
	_arrow.color = ARROW_COLOR
	_arrow.position = ARROW_CENTER
	_root.add_child(_arrow)
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", FONT_COLOR)
	_label.add_theme_color_override("font_outline_color", FONT_OUTLINE_COLOR)
	_label.add_theme_constant_override("outline_size", FONT_OUTLINE_SIZE)
	_label.position = Vector2(-2.0 * MARGIN - 100.0, 2.0 * MARGIN + 60.0)
	_root.add_child(_label)


## `wind` is the Wind's `current`; `gull_yaw` is the Gull's rotation.y.
func show_wind(wind: Vector3, gull_yaw: float) -> void:
	_label.text = label_text(wind.length())
	_arrow.rotation = relative_angle(wind, gull_yaw)
	_root.modulate.a = CALM_ALPHA if wind.length() < CALM_SPEED else 1.0
