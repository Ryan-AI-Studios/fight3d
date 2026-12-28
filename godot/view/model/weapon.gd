# The finished sword: one mesh, its blade of one length, laid from the hand.
extends MeshInstance3D


## Lies from the hand toward the point, the edge toward edge, all in the space of
## this node's parent.
func lie(hand: Vector3, point: Vector3, edge: Vector3) -> void:
	var along: Vector3 = (point - hand).normalized()
	var side: Vector3 = (edge - along * edge.dot(along)).normalized()
	transform = Transform3D(Basis(side.cross(-along), side, -along), hand)
