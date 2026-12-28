# Noise made in code, once. r: soft cloud, g: brush streaks, b: cells.
extends RefCounted

const SIZE: int = 256

static var _noise: ImageTexture


static func noise() -> ImageTexture:
	if _noise == null:
		_noise = _make()
	return _noise


static func _layer(type: FastNoiseLite.NoiseType, frequency: float, width: int, height: int,
		seed_value: int) -> Image:
	var source := FastNoiseLite.new()
	source.noise_type = type
	source.frequency = frequency
	source.seed = seed_value
	source.fractal_octaves = 4
	if type == FastNoiseLite.TYPE_CELLULAR:
		source.fractal_type = FastNoiseLite.FRACTAL_NONE
		source.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	var image: Image = source.get_seamless_image(width, height)
	image.convert(Image.FORMAT_L8)
	return image


## Widens a picture that repeats to SIZE columns, so that it still repeats.
## Resizing alone would stop at the edges and leave a seam there.
static func _stretched(narrow: Image) -> Image:
	var width: int = narrow.get_width()
	var tiled: Image = Image.create(width * 3, SIZE, false, narrow.get_format())
	for i: int in 3:
		tiled.blit_rect(narrow, Rect2i(0, 0, width, SIZE), Vector2i(width * i, 0))
	tiled.resize(SIZE * 3, SIZE, Image.INTERPOLATE_CUBIC)
	return tiled.get_region(Rect2i(SIZE, 0, SIZE, SIZE))


static func _make() -> ImageTexture:
	var cloud: Image = _layer(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.02, SIZE, SIZE, 11)
	# Stretching a narrow picture sideways turns blotches into long streaks.
	var streak: Image = _layer(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.07, SIZE / 8, SIZE, 23)
	streak = _stretched(streak)
	var cells: Image = _layer(FastNoiseLite.TYPE_CELLULAR, 0.06, SIZE, SIZE, 37)
	var a: PackedByteArray = cloud.get_data()
	var b: PackedByteArray = streak.get_data()
	var c: PackedByteArray = cells.get_data()
	var bytes := PackedByteArray()
	bytes.resize(SIZE * SIZE * 3)
	for i: int in SIZE * SIZE:
		bytes[i * 3] = a[i]
		bytes[i * 3 + 1] = b[i]
		bytes[i * 3 + 2] = c[i]
	var image: Image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, bytes)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
