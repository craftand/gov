class_name SpeechBubble
extends Label3D
## A short complaint above a Human that was hit; rises a little, fades and frees itself after `LIFETIME` seconds.

const LIFETIME := 1.6
const HEIGHT := 3.0
const RISE := 0.6
const FONT_SIZE := 80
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
	var tween := bubble.create_tween().set_parallel()
	tween.tween_property(bubble, "position:y", HEIGHT + RISE, LIFETIME)
	tween.tween_property(bubble, "modulate:a", 0.0, LIFETIME).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(bubble.queue_free)
	return bubble
