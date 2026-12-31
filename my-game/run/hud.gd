class_name Hud
extends CanvasLayer
## Top-left readout of the Score and the Combo, in the same dark panel and outlined text as `WindHud`.

const MARGIN := 24.0
const FONT_SIZE := 36
## A label grows to this scale and settles back when its value grows.
const PULSE_SCALE := 1.35
const PULSE_IN := 0.08
const PULSE_OUT := 0.25
const PANEL_PADDING := 12
const HEART := "♥"
const EMPTY_HEART := "♡"
## The panel flashes this colour when HP drops, then fades back to white.
const FLASH_COLOR := Color(1.0, 0.35, 0.35)
const FLASH_TIME := 0.5

@onready var _panel: PanelContainer = $Panel
@onready var _score: Label = %Score
@onready var _combo: Label = %Combo
@onready var _hp: Label = %Hp
var _last_hp := -1
var _flash: Tween
var _last_score := 0
var _last_combo := 0
var _pulses := {}


## `hp` full hearts and the rest empty, `max_hp` in all, such as `♥♥♥♡♡`.
static func hearts_text(hp: int, max_hp: int) -> String:
	return HEART.repeat(clampi(hp, 0, max_hp)) + EMPTY_HEART.repeat(max_hp - clampi(hp, 0, max_hp))


## The text for a Combo of `combo` Hits.
static func combo_text(combo: int) -> String:
	return "Combo %d  x%d" % [combo, Scoring.multiplier(combo)]


func _ready() -> void:
	_panel.position = Vector2(MARGIN, MARGIN)
	_panel.add_theme_stylebox_override("panel", HudStyle.panel(PANEL_PADDING))
	for label in [_score, _combo, _hp]:
		HudStyle.style_label(label, FONT_SIZE)


## Shows the Score and Combo of `run.scorekeeper`; the Combo is hidden at 0. A value that grew pulses.
func refresh(run: Run) -> void:
	var keeper := run.scorekeeper
	_score.text = str(keeper.score)
	_combo.text = combo_text(keeper.combo)
	_combo.visible = keeper.combo > 0
	if keeper.score > _last_score:
		_pulse(_score)
	if keeper.combo > _last_combo:
		_pulse(_combo)
	var gull := run.gull
	if gull != null:
		_hp.text = hearts_text(gull.hp, gull.max_hp)
		if _last_hp >= 0 and gull.hp < _last_hp:
			_flash_panel()
		_last_hp = gull.hp
	_last_score = keeper.score
	_last_combo = keeper.combo


func _pulse(label: Label) -> void:
	if _pulses.has(label):
		_pulses[label].kill()
	label.pivot_offset = Vector2(0.0, label.size.y / 2.0)
	var tween := create_tween()
	tween.tween_property(label, "scale", Vector2.ONE * PULSE_SCALE, PULSE_IN)
	tween.tween_property(label, "scale", Vector2.ONE, PULSE_OUT)
	_pulses[label] = tween


func _flash_panel() -> void:
	if _flash != null:
		_flash.kill()
	_panel.modulate = FLASH_COLOR
	_flash = create_tween()
	_flash.tween_property(_panel, "modulate", Color.WHITE, FLASH_TIME)
