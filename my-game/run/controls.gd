class_name Controls
extends RefCounted
## The InputMap actions the game reads, registered in code so tests and the game share them.

## Action name to the physical keys that trigger it.
const KEY_ACTIONS := {
	"fly_left": [KEY_A, KEY_LEFT],
	"fly_right": [KEY_D, KEY_RIGHT],
	"fly_up": [KEY_W, KEY_UP],
	"fly_down": [KEY_S, KEY_DOWN],
	"pause": [KEY_ESCAPE],
}
## Action name to the mouse button that triggers it.
const MOUSE_ACTIONS := {
	"drop_poop": MOUSE_BUTTON_LEFT,
	"lock_on": MOUSE_BUTTON_RIGHT,
}


## Adds any missing actions; safe to call twice.
static func register() -> void:
	for action: String in KEY_ACTIONS:
		_ensure(action)
		if InputMap.action_get_events(action).is_empty():
			for keycode: Key in KEY_ACTIONS[action]:
				var event := InputEventKey.new()
				event.physical_keycode = keycode
				InputMap.action_add_event(action, event)
	for action: String in MOUSE_ACTIONS:
		_ensure(action)
		if InputMap.action_get_events(action).is_empty():
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_ACTIONS[action]
			InputMap.action_add_event(action, event)


static func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
