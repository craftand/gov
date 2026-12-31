class_name Menu
extends Control
## The first screen: the title, one button per Difficulty, the controls and the map credit.

## The player chose a Difficulty.
signal start(difficulty: Difficulty)
signal quit_requested

## Shown exactly: the ODbL asks for this credit.
const CREDIT := "Map data © OpenStreetMap contributors, available under the ODbL — openstreetmap.org/copyright"
const HINT := "WASD fly · mouse aim · left-click poop · hold right-click lock on · Esc pause"
const TITLE_FONT_SIZE := 72
const BUTTON_FONT_SIZE := 40
const SMALL_FONT_SIZE := 24
const PANEL_PADDING := 40
const ROW_GAP := 16
## The credit wraps at this width so the panel stays narrower than the screen.
const TEXT_WIDTH := 900.0

@onready var _normal: Button = %Normal


func _ready() -> void:
	$Center/Panel.add_theme_stylebox_override("panel", HudStyle.panel(PANEL_PADDING))
	$Center/Panel/Rows.add_theme_constant_override("separation", ROW_GAP)
	var title: Label = %Title
	HudStyle.style_label(title, TITLE_FONT_SIZE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for label: Label in [%Hint, %Credit]:
		HudStyle.style_label(label, SMALL_FONT_SIZE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = TEXT_WIDTH
	(%Hint as Label).text = HINT
	(%Credit as Label).text = CREDIT
	for button: Button in [%Easy, _normal, %Hard, %Quit]:
		HudStyle.style_button(button, BUTTON_FONT_SIZE)
	(%Easy as Button).pressed.connect(func() -> void: start.emit(Difficulty.easy()))
	_normal.pressed.connect(func() -> void: start.emit(Difficulty.normal()))
	(%Hard as Button).pressed.connect(func() -> void: start.emit(Difficulty.hard()))
	(%Quit as Button).pressed.connect(quit_requested.emit)
	_normal.grab_focus()


## Shows the Menu with the focus on Normal, so Enter starts a Run.
func open() -> void:
	show()
	_normal.grab_focus()
