class_name SlantBox
extends StyleBox
## A box whose left and right edges can lean, like a racing number panel.
## lean: how many pixels each edge moves inward from bottom to top (left) or top to bottom (right).

var fill := Look.ACTION
var left := 0.0
var right := 0.0


static func make(color: Color, left_lean: float, right_lean: float) -> SlantBox:
	var b := SlantBox.new()
	b.fill = color
	b.left = left_lean
	b.right = right_lean
	return b


func _draw(item: RID, rect: Rect2) -> void:
	var a := rect.position
	var z := rect.end
	RenderingServer.canvas_item_add_polygon(item,
		PackedVector2Array([Vector2(a.x + left, a.y), Vector2(z.x, a.y), Vector2(z.x - right, z.y), Vector2(a.x, z.y)]),
		PackedColorArray([fill]))
