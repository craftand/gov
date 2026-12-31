class_name Results
extends Control
## The screen after a Run: how it ended, the Score and the best Combo, with restart and back to the Menu.

signal restart
signal menu

const TITLE_FONT_SIZE := 64
const BODY_FONT_SIZE := 40
const BUTTON_FONT_SIZE := 36
const PANEL_PADDING := 32
const ROW_GAP := 16
const TIMES_UP := "Time's up!"
const KNOCKED_OUT := "Too soggy to fly!"
## Seconds after `show_result` in which the buttons ignore presses, so a click meant for the Gull cannot skip the Score.
const INPUT_GUARD := 0.5

@onready var _title: Label = %Title
@onready var _score: Label = %Score
@onready var _best_combo: Label = %BestCombo
@onready var _restart: Button = %Restart
@onready var _menu: Button = %Menu
var _guarded := false


func _ready() -> void:
	$Center/Panel.add_theme_stylebox_override("panel", HudStyle.panel(PANEL_PADDING))
	$Center/Panel/Rows.add_theme_constant_override("separation", ROW_GAP)
	HudStyle.style_label(_title, TITLE_FONT_SIZE)
	for label in [_score, _best_combo]:
		HudStyle.style_label(label, BODY_FONT_SIZE)
	for label in [_title, _score, _best_combo]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for button in [_restart, _menu]:
		HudStyle.style_button(button, BUTTON_FONT_SIZE)
	_restart.pressed.connect(func() -> void: _press(restart))
	_menu.pressed.connect(func() -> void: _press(menu))


## Shows `result` (as in `Run.finished`) and focuses Restart.
func show_result(result: Dictionary) -> void:
	_title.text = KNOCKED_OUT if result.knocked_out else TIMES_UP
	_score.text = str(result.score)
	_best_combo.text = str(result.best_combo)
	show()
	_restart.grab_focus()
	_guarded = true
	# Ignores a paused tree, and `Results` itself never pauses.
	await get_tree().create_timer(INPUT_GUARD, true).timeout
	_guarded = false


func _press(choice: Signal) -> void:
	if not _guarded:
		choice.emit()
