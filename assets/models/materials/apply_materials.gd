@tool
extends EditorScenePostImport
## Runs when a model in assets/models is imported. Swaps the placeholder
## materials written by tools/blender for the game's own, and sets the distance
## at which each version of the car is shown.

const CarDetail := preload("res://assets/models/materials/car_detail.gd")


func _post_import(scene: Node) -> Object:
	_fix(scene)
	return scene


func _fix(node: Node) -> void:
	var item := node as MeshInstance3D
	if item and item.mesh:
		for i in item.mesh.get_surface_count():
			var placeholder := item.mesh.surface_get_material(i)
			var label := placeholder.resource_name if placeholder else ""
			if label.begins_with("rl_"):
				var path := "res://assets/models/materials/%s.tres" % label.trim_prefix("rl_")
				item.mesh.surface_set_material(i, load(path))
			else:
				push_error("%s has an unknown material '%s'" % [item.name, label])
		if item.name.begins_with("car_lod"):
			var lod := int(str(item.name).trim_prefix("car_lod"))
			item.visibility_range_begin = CarDetail.STARTS[lod]
			if lod + 1 < CarDetail.STARTS.size():
				item.visibility_range_end = CarDetail.STARTS[lod + 1]
	for child in node.get_children():
		_fix(child)
