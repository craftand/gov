class_name TestCase
extends RefCounted
## Base class for tests. Methods named test_* are run by run_tests.gd.

var tree: SceneTree
var failures: PackedStringArray = PackedStringArray()
var added: Array[Node] = []


func ok(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)


func eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		failures.append("%s: expected %s, got %s" % [label, str(expected), str(actual)])


func near(actual: Variant, expected: Variant, tolerance: float, label: String) -> void:
	var distance: float
	if actual is float or actual is int:
		distance = absf(float(actual) - float(expected))
	elif (actual is Vector2 and expected is Vector2) or (actual is Vector3 and expected is Vector3):
		distance = actual.distance_to(expected)
	else:
		failures.append("%s: near() supports numbers, Vector2 and Vector3 of matching type, got %s and %s" % [label, type_string(typeof(actual)), type_string(typeof(expected))])
		return
	if not (distance <= tolerance):
		failures.append("%s: expected %s +/- %s, got %s" % [label, str(expected), str(tolerance), str(actual)])


func add(node: Node) -> Node:
	tree.root.add_child(node)
	added.append(node)
	return node


func step(frames: int) -> void:
	for i in frames:
		await tree.physics_frame
