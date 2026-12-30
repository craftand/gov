class_name ScorePopup
extends Label3D
## Points floating up from a Hit: faces the camera, rises `RISE` metres, fades over `LIFETIME` seconds and frees itself.

const GROUP := "popups"
const RISE := 2.0
const LIFETIME := 1.0
const HEAD_COLOR := Color(1.0, 0.82, 0.2)
const BODY_COLOR := Color.WHITE
const OUTLINE_COLOR := Color(0.05, 0.08, 0.15)
const OUTLINE_SIZE := 12
const FONT_SIZE := 64
const PIXEL_SIZE := 0.01


## Shows `+points` at `point` (world space) as a child of `parent`, which must be in the tree.
## Gold when `head`, white otherwise.
static func show_points(parent: Node3D, point: Vector3, points: int, head := false) -> ScorePopup:
	var popup := ScorePopup.new()
	popup.text = "+%d" % points
	popup.modulate = HEAD_COLOR if head else BODY_COLOR
	popup.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	popup.no_depth_test = true
	popup.pixel_size = PIXEL_SIZE
	popup.font_size = FONT_SIZE
	popup.outline_modulate = OUTLINE_COLOR
	popup.outline_size = OUTLINE_SIZE
	popup.add_to_group(GROUP)
	# The tween moves it on idle frames, so the physics smoothing must not lag behind it.
	popup.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(popup)
	popup.global_position = point
	var tween := popup.create_tween().set_parallel()
	tween.tween_property(popup, "position:y", popup.position.y + RISE, LIFETIME)
	tween.tween_property(popup, "modulate:a", 0.0, LIFETIME)
	tween.chain().tween_callback(popup.queue_free)
	return popup
