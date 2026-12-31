class_name Main
extends Node
## Screen flow: the Menu starts a Run, the Run ends in the Results, which restart it or go back to the Menu. Owns pausing and the mouse.

const MAP_PATH := "res://maps/saint_john_uptown.json"

var run: Run
var menu: Menu
var results: Results
## Loaded on first use and kept, so a restart does not read the file again.
var _map: MapData
var _difficulty := Difficulty.normal()
## Focus was lost while the Run was still loading; pause once it starts.
var _pause_on_start := false

@onready var _loading: Label = $Loading
@onready var _loading_text: String = _loading.text
@onready var _paused_label: Label = $Paused


func _ready() -> void:
	menu = $Menu
	results = $Results
	menu.start.connect(start_run)
	menu.quit_requested.connect(get_tree().quit)
	results.restart.connect(func() -> void: start_run(_difficulty))
	results.menu.connect(show_menu)
	show_menu()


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
			# Also true on Results or while loading; harmless, since `start_with` clears it.
			_pause_on_start = true


## Pausing freezes the Run, shows the label and frees the mouse; resuming captures it again.
func set_paused(value: bool) -> void:
	get_tree().paused = value
	_paused_label.visible = value
	_update_mouse()


## Why a Run cannot start with this Map, or "" when it can.
static func load_problem(map: MapData) -> String:
	return "Could not load the map." if map == null else ""


## Starts a Run on the uptown Map.
func start_run(difficulty: Difficulty) -> void:
	if _map == null:
		_map = MapData.load_file(MAP_PATH)
	start_with(_map, difficulty)


## Back to the Menu; any Run is freed.
func show_menu() -> void:
	_free_run()
	_loading.hide()
	results.hide()
	menu.open()
	set_paused(false)


func start_with(map: MapData, difficulty := Difficulty.normal()) -> void:
	_free_run()
	_difficulty = difficulty
	menu.hide()
	results.hide()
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
	run.finished.connect(_on_run_finished)
	run.begin(map, randi(), difficulty)


func _on_run_finished(result: Dictionary) -> void:
	results.show_result(result)
	_update_mouse()


func _free_run() -> void:
	if run != null:
		remove_child(run)
		run.queue_free()
		run = null


func _on_run_started() -> void:
	_loading.hide()
	set_paused(_pause_on_start)
	_pause_on_start = false


## Whether a Run is being flown right now, which is when the mouse is captured.
func is_flying() -> bool:
	return run != null and run.playing and not get_tree().paused


func _update_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if is_flying() else Input.MOUSE_MODE_VISIBLE
