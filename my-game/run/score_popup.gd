class_name ScorePopup
extends Label3D
## Points floating up from a Hit, like `HEAD +100`: readable from the Gull's height, rises `RISE` metres,
## fades over `LIFETIME` seconds and frees itself.

const GROUP := "popups"
const RISE := 2.0
const LIFETIME := 1.0
const HEAD_COLOR := Color(1.0, 0.82, 0.2)
const BODY_COLOR := Color.WHITE
const FONT_SIZE := 64
const ZONE_NAMES := {Human.Zone.HEAD: "HEAD", Human.Zone.TORSO: "TORSO", Human.Zone.LEGS: "LEGS"}


## Shows the points for a Hit on `zone` at `point` (world space) as a child of `parent`, which must be in the tree.
## Gold for the head, white otherwise.
static func show_points(parent: Node3D, point: Vector3, points: int, zone: Human.Zone) -> ScorePopup:
	var popup := ScorePopup.new()
	popup.text = "%s +%d" % [ZONE_NAMES[zone], points]
	popup.modulate = HEAD_COLOR if zone == Human.Zone.HEAD else BODY_COLOR
	HudStyle.style_world_label(popup, FONT_SIZE)
	popup.add_to_group(GROUP)
	parent.add_child(popup)
	popup.global_position = point
	var tween := popup.create_tween().set_parallel()
	tween.tween_property(popup, "position:y", popup.position.y + RISE, LIFETIME)
	tween.tween_property(popup, "modulate:a", 0.0, LIFETIME)
	tween.chain().tween_callback(popup.queue_free)
	return popup
