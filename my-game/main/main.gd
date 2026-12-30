class_name Main
extends Node
## Screen flow. For now it starts a Run on the uptown Map straight away, and owns pausing.

const MAP_PATH := "res://maps/saint_john_uptown.json"

var run: Run
## Focus was lost while the Run was still loading; pause once it starts.
var _pause_on_start := false

@onready var _loading: Label = $Loading
@onready var _loading_text: String = _loading.text
@onready var _paused_label: Label = $Paused


func _ready() -> void:
	start_run()


func _input(event: InputEvent) -> void:
	if run == null or not run.playing:
		return
	if event.is_action_pressed("pause"):
		set_paused(not get_tree().paused)
	elif event is InputEventMouseMotion and not get_tree().paused:
		run.aim.move(event.relative)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and run != null:
		if run.playing:
			set_paused(true)
		else:
			_pause_on_start = true


## Pausing freezes the Run, shows the label and frees the mouse; resuming captures it again.
func set_paused(value: bool) -> void:
	get_tree().paused = value
	_paused_label.visible = value
	_update_mouse()


## Why a Run cannot start with this Map, or "" when it can.
static func load_problem(map: MapData) -> String:
	return "Could not load the map." if map == null else ""


func start_run() -> void:
	start_with(MapData.load_file(MAP_PATH))


func start_with(map: MapData) -> void:
	if run != null:
		remove_child(run)
		run.queue_free()
		run = null
	set_paused(false)
	_pause_on_start = false
	var problem := load_problem(map)
	_loading.text = _loading_text if problem.is_empty() else problem
	_loading.show()
	if not problem.is_empty():
		return
	run = load("res://run/run.tscn").instantiate()
	add_child(run)
	run.started.connect(_on_run_started)
	run.begin(map, randi())


func _on_run_started() -> void:
	_loading.hide()
	set_paused(_pause_on_start)
	_pause_on_start = false


func _update_mouse() -> void:
	var flying := run != null and run.playing and not get_tree().paused
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if flying else Input.MOUSE_MODE_VISIBLE
