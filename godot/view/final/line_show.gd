# What Last Line draws that is not a body: the cut, the tear and the ink on the
# picture over the fight, what he stands before, and the ink closing over the
# scene's last picture and clearing.
extends Node3D

const Scene := preload("res://view/final/final_scene.gd")
const BACKDROP := preload("res://view/final/backdrop.gdshader")

## Ticks to close the ink over the last picture, and to clear it.
const CLOSE: float = 15.0
const CLEAR: float = 24.0
const TAPE := Vector2(16.0, 9.0)

## The picture over the fight, set by final_show.gd.
var picture: ShaderMaterial
var _backdrop := MeshInstance3D.new()
## Under the torn paper the floor is bare.
var bare: bool = false
var _was_playing: bool = false
var _closing: bool = false
var _backed: bool = false


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = TAPE
	var paint := ShaderMaterial.new()
	paint.shader = BACKDROP
	paint.set_shader_parameter("size", TAPE)
	_backdrop.mesh = quad
	_backdrop.material_override = paint
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_backdrop.visible = false
	add_child(_backdrop)


## Once each drawn frame. mine says the winner is the one whose scene this is,
## since how many ticks ago it was over, or -1, and values are the picture's.
func draw(view: Node3D, state: Dictionary, blend: float, mine: bool, since: float,
		white: float, values: Dictionary) -> void:
	_backdrop.visible = false
	bare = false
	if not mine:
		clear()
		return
	(_backdrop.material_override as ShaderMaterial).set_shader_parameter("white", white)
	var playing: bool = Scene.playing(state)
	if playing:
		_scene(view, state, Scene.time(state, view.rules(), blend), values)
	elif _was_playing:
		# Over or skipped: the last picture is kept for the ink to close over.
		_closing = true
		# The next one is backed, and its cloth stilled, afresh.
		_backed = false
		_keep_picture()
	_was_playing = playing
	if _closing and since >= 0.0:
		values.frozen = 1.0 if since < CLOSE else 0.0
		values.cover = clampf(since / CLOSE, 0.0, 1.0) if since < CLOSE \
				else 1.0 - smoothstep(0.0, CLEAR, since - CLOSE)
		if since >= CLOSE + CLEAR:
			_closing = false


func _scene(view: Node3D, state: Dictionary, t: float, values: Dictionary) -> void:
	values.cut = smoothstep(float(Scene.CUT_FROM) + 6.0, float(Scene.CUT_TO), t) * 1.02
	if t < float(Scene.TURN):
		values.open = smoothstep(float(Scene.TEAR), float(Scene.INK), t)
		# Fast out of the gap and slower at the end.
		var poured: float = clampf((t - Scene.INK) / float(Scene.TURN - 5 - Scene.INK), 0.0, 1.0)
		values.spread = 1.0 - pow(1.0 - poured, 1.4)
		values.cover = smoothstep(float(Scene.TURN) - 10.0, float(Scene.TURN), t)
		return
	values.cut = 0.0
	values.cover = 1.0 - smoothstep(float(Scene.TURN), float(Scene.TURN) + 14.0, t)
	var spots: Dictionary = Scene.places(state, view.rules())
	var side: Vector3 = spots.side
	_backdrop.position = -side * Scene.BEHIND + Vector3.UP * 1.5
	# He has been moved under the ink: hair and coat must not swing from it.
	var model: Node3D = view.model(Scene.striker(state))
	if not _backed and model != null:
		_backed = true
		model.get("cloth").call("reset")
	_backdrop.basis = Basis.looking_at(-side, Vector3.UP)
	_backdrop.visible = true
	bare = true


func _keep_picture() -> void:
	if DisplayServer.get_name() != "headless":
		var image: Image = get_viewport().get_texture().get_image()
		# A minimized window has no picture to give.
		if image != null and not image.is_empty():
			picture.set_shader_parameter("still", ImageTexture.create_from_image(image))


func warm(at: Vector3) -> void:
	_backdrop.position = at
	_backdrop.visible = true


func rest() -> void:
	_backdrop.visible = false


func clear() -> void:
	bare = false
	_was_playing = false
	_closing = false
	_backed = false
	_backdrop.visible = false
