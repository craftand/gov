class_name Run
extends Node3D
## One Run: owns the Map, the Gull, the Wind, the aim and the scene lighting.

signal started
## Emitted when a Poop lands (`hit` is the ray result) or expires (`hit` is empty).
signal poop_landed(hit: Dictionary)
## Emitted once when the time runs out or the Gull is knocked out: `{score: int, best_combo: int, knocked_out: bool}`.
signal finished(result: Dictionary)

## Seconds between Poops while `drop_poop` is held.
const POOP_INTERVAL := 0.25

## Seconds a Run lasts.
var duration := 120.0
## Seconds left; starts at `duration`.
var time_left := duration
var playing := false
var map: MapData
var gull: Gull
var wind: Wind
var aim: Aim
var humans: HumanSpawner
var scorekeeper := Scorekeeper.new()
## Longest frame (ms) seen while the Map was being built; printed so load hitching can be judged.
var max_build_frame_ms := 0.0
var _building := false
var _poop_cooldown := 0.0
## A drop_poop press that has not produced a Poop yet, so a click shorter than a physics frame still counts.
var _drop_requested := false

@onready var _builder: MapBuilder = $MapBuilder
@onready var _wind_hud: WindHud = $WindHud
@onready var _hud: Hud = $Hud
@onready var _splats: Node3D = $Splats


func _ready() -> void:
	# The one place that registers actions: Main only reads them once it has a Run.
	Controls.register()
	gull = $Gull
	gull.set_physics_process(false)
	$Camera.target = gull
	aim = $Aim
	humans = $Humans
	aim.gull = gull
	aim.humans = humans
	humans.relocated.connect(func(human: Human) -> void: human.clear_splats())
	gull.hp_changed.connect(func(_hp: int) -> void: _hud.refresh(self))
	gull.knocked_out.connect(finish.bind(true))


## A coroutine: builds the Map, then sets `playing` and emits `started`. `run_seed` feeds the Wind and the Reticle error only.
func begin(map_data: MapData, run_seed: int, difficulty := Difficulty.normal()) -> void:
	map = map_data
	wind = Wind.new(run_seed)
	scorekeeper = Scorekeeper.new()
	_hud.refresh(self)
	aim.difficulty = difficulty
	aim.reseed(run_seed)
	gull.bounds = map_data.bounds
	playing = false
	humans.process_mode = Node.PROCESS_MODE_INHERIT
	time_left = duration
	_hud.show_time(time_left)
	gull.reset()
	_poop_cooldown = 0.0
	_drop_requested = false
	max_build_frame_ms = 0.0
	_building = true
	await _builder.build(map_data)
	_building = false
	print("Run: built %s, max frame %.1f ms, %d yields" % [map_data.name, max_build_frame_ms, _builder.yields])
	await humans.begin(map_data, run_seed, gull, HumanSpawner.DEFAULT_COUNT, difficulty.squirter_spread_deg)
	playing = true
	humans.enable_squirters()
	gull.set_physics_process(true)
	started.emit()


func _input(event: InputEvent) -> void:
	if playing and event.is_action_pressed("drop_poop"):
		_drop_requested = true


func _process(delta: float) -> void:
	if _building:
		max_build_frame_ms = maxf(max_build_frame_ms, delta * 1000.0)


func _physics_process(delta: float) -> void:
	if playing:
		time_left = maxf(time_left - delta, 0.0)
		_hud.show_time(time_left)
		if time_left <= 0.0:
			finish(false)
			return
		wind.advance(delta)
		gull.wind = wind.current
		_wind_hud.show_wind(wind.current, gull.rotation.y)
		aim.wind = wind.current
		aim.refresh(delta)
		# Floored one frame below zero so a long idle does not bank a burst, yet the leftover keeps the rate exact.
		_poop_cooldown = maxf(_poop_cooldown - delta, -delta)
		if _poop_cooldown <= 0.0 and (_drop_requested or Input.is_action_pressed("drop_poop")):
			spawn_poop(gull.global_position, aim.launch_velocity)
			_poop_cooldown += POOP_INTERVAL
			_drop_requested = false


## Ends the Run once: stops the Gull and every Human with its Squirters and Water shots, and reports the result.
## Poops still in the air land without scoring.
func finish(knocked_out: bool) -> void:
	if not playing:
		return
	playing = false
	gull.set_physics_process(false)
	humans.process_mode = Node.PROCESS_MODE_DISABLED
	finished.emit({score = scorekeeper.score, best_combo = scorekeeper.best_combo, knocked_out = knocked_out})


## Drops a Poop that keeps the Wind of this moment.
func spawn_poop(start: Vector3, velocity: Vector3) -> Poop:
	var poop := Poop.new()
	add_child(poop)
	poop.landed.connect(_on_poop_landed)
	poop.launch(start, velocity, wind.current)
	return poop


func _on_poop_landed(hit: Dictionary) -> void:
	if not playing:
		return
	var human := Human.from_hit(hit)
	if human != null:
		var zone := Human.zone_of(hit) as Human.Zone
		var earned := scorekeeper.hit(zone, human.protection)
		var surface := human.surface_of(zone, hit.position)
		Splat.place_blob(human, surface.position, surface.normal)
		human.react()
		HitPuff.burst(self, surface.position, surface.normal)
		HitRing.flash(self, human.global_position)
		SpeechBubble.say(human)
		ScorePopup.show_points(self, hit.position, earned, zone)
	else:
		scorekeeper.miss()
		if not hit.is_empty():
			Splat.place(_splats, hit.position, hit.normal)
	_hud.refresh(self)
	poop_landed.emit(hit)
