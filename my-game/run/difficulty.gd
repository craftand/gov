class_name Difficulty
extends RefCounted
## How forgiving a Run is.

var label := ""
## Longest distance in metres the shown Reticle may be from the true landing point.
var reticle_error := 0.0


static func easy() -> Difficulty:
	return _make("Easy", 0.0)


static func normal() -> Difficulty:
	return _make("Normal", 0.6)


static func hard() -> Difficulty:
	return _make("Hard", 1.5)


static func _make(label_text: String, error: float) -> Difficulty:
	var difficulty := Difficulty.new()
	difficulty.label = label_text
	difficulty.reticle_error = error
	return difficulty
