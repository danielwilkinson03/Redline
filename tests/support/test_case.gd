class_name TestCase
extends RefCounted
## Base for every test file. Each function named test_* is one test and runs on a fresh
## instance. A test fails if any check fails or any script error happens while it runs.

## The running tree, for tests that need to add nodes. Rules tests never need it.
var tree: SceneTree

var _failures: Array[String] = []
var _checks := 0


## Override to prepare each test.
func before_each() -> void:
	pass


## Override to clean up after each test.
func after_each() -> void:
	pass


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func check_equal(actual: Variant, expected: Variant, message := "") -> void:
	var same := typeof(actual) == typeof(expected) or (_is_number(actual) and _is_number(expected))
	check(same and actual == expected, "%sexpected %s, got %s" % [_prefix(message), _show(expected), _show(actual)])


func check_near(actual: float, expected: float, tolerance: float, message := "") -> void:
	check(absf(actual - expected) <= tolerance,
			"%sexpected %s within %s, got %s" % [_prefix(message), expected, tolerance, actual])


func check_between(actual: float, low: float, high: float, message := "") -> void:
	check(actual >= low and actual <= high, "%sexpected %s to %s, got %s" % [_prefix(message), low, high, actual])


## Checks a value against a shared shape, such as "race_setup".
func check_shape(shape: String, value: Variant) -> void:
	var problems := Shapes.check(shape, value)
	check(problems.is_empty(), "%s: %s" % [shape, "; ".join(problems)])


func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


func _prefix(message: String) -> String:
	return message + ": " if message else ""


func _show(value: Variant) -> String:
	var text := var_to_str(value)
	return text if text.length() <= 300 else text.left(300) + "..."
