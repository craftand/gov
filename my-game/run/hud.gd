class_name Hud
extends CanvasLayer
## Top-left readout of the Score and the Combo, in the same dark panel and outlined text as `WindHud`.

const MARGIN := 24.0
const FONT_SIZE := 28
const FONT_COLOR := Color.WHITE
const FONT_OUTLINE_SIZE := 6
const FONT_OUTLINE_COLOR := Color(0.05, 0.08, 0.15)
const PANEL_COLOR := Color(0.07, 0.1, 0.18, 0.72)
const PANEL_RADIUS := 12
const PANEL_PADDING := 12

@onready var _panel: PanelContainer = $Panel
@onready var _score: Label = %Score
@onready var _combo: Label = %Combo


## The text for a Combo of `combo` Hits.
static func combo_text(combo: int) -> String:
	return "Combo %d  x%d" % [combo, Scoring.multiplier(combo)]


func _ready() -> void:
	_panel.position = Vector2(MARGIN, MARGIN)
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(PANEL_RADIUS)
	style.set_content_margin_all(PANEL_PADDING)
	_panel.add_theme_stylebox_override("panel", style)
	for label in [_score, _combo]:
		label.add_theme_font_size_override("font_size", FONT_SIZE)
		label.add_theme_color_override("font_color", FONT_COLOR)
		label.add_theme_color_override("font_outline_color", FONT_OUTLINE_COLOR)
		label.add_theme_constant_override("outline_size", FONT_OUTLINE_SIZE)


## Shows the Score and Combo of `run.scorekeeper`; the Combo is hidden at 0.
func refresh(run: Run) -> void:
	_score.text = str(run.scorekeeper.score)
	_combo.text = combo_text(run.scorekeeper.combo)
	_combo.visible = run.scorekeeper.combo > 0
