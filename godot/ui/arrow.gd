# A solid arrow with a dark edge, large enough to read from across a room; a
# font's own arrows are thin and small.
extends Control

const SIZE: float = 62.0
# Pointing right in a square from -0.5 to 0.5.
const SHAPE: PackedVector2Array = [Vector2(-0.48, -0.17), Vector2(0.02, -0.17), Vector2(0.02, -0.44),
	Vector2(0.48, 0.0), Vector2(0.02, 0.44), Vector2(0.02, 0.17), Vector2(-0.48, 0.17)]

var way := Vector2.DOWN
var color := Color(0.93, 0.94, 0.96)


func _init() -> void:
	custom_minimum_size = Vector2.ONE * SIZE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func point(to: Vector2) -> void:
	if way != to:
		way = to
		queue_redraw()


func paint(to: Color) -> void:
	if color != to:
		color = to
		queue_redraw()


func _draw() -> void:
	var placed := PackedVector2Array()
	for corner: Vector2 in SHAPE:
		placed.append(corner.rotated(way.angle()) * SIZE + Vector2.ONE * SIZE * 0.5)
	var edge: PackedVector2Array = placed.duplicate()
	edge.append(placed[0])
	draw_polyline(edge, Color.BLACK, 9.0, true)
	draw_colored_polygon(placed, color)
