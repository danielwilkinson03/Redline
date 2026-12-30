extends ColorRect
## Placeholder opening screen until the main menu replaces it.


func _on_smoothness_test_pressed() -> void:
	get_tree().change_scene_to_file("res://perf/smoothness_test.tscn")
