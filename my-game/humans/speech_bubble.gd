class_name SpeechBubble
extends Label3D
## A short complaint above a Human that was hit; fades and frees itself after `LIFETIME` seconds.

const LIFETIME := 1.0
const HEIGHT := 3.0
const FONT_SIZE := 48
const LINES: Array[String] = ["Ugh!", "Seriously?!", "My hat!", "Gull!!"]


## Makes `human` say one of the `LINES`, replacing what it was saying.
static func say(human: Human) -> SpeechBubble:
	for child in human.get_children():
		if child is SpeechBubble:
			human.remove_child(child)
			child.queue_free()
	var bubble := SpeechBubble.new()
	bubble.text = LINES.pick_random()
	HudStyle.style_world_label(bubble, FONT_SIZE)
	bubble.position.y = HEIGHT
	human.add_child(bubble)
	var tween := bubble.create_tween()
	tween.tween_property(bubble, "modulate:a", 0.0, LIFETIME)
	tween.tween_callback(bubble.queue_free)
	return bubble
