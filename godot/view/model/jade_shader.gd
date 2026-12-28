# Makes a finished fighter's shader light only its painted jade, and dim that
# paint by jade_paint. The art's files are left as they are: the code is changed
# as it is loaded.
extends RefCounted

static var _made: Dictionary = {}


static func patched(source: Shader) -> Shader:
	if not _made.has(source):
		var made := Shader.new()
		made.code = code_of(source.code)
		_made[source] = made
	return _made[source]


## source's code patched, or as it is where it is not a shader with a jade mask.
static func code_of(source: String) -> String:
	var start: int = source.find("void fragment()")
	if start < 0 or not source.contains("float glow") or not source.contains("shader_type spatial;"):
		return source
	var depth: int = 0
	var end: int = -1
	for i: int in range(source.find("{", start), source.length()):
		depth += 1 if source[i] == "{" else (-1 if source[i] == "}" else 0)
		if depth == 0:
			end = i
			break
	if end < 0:
		return source
	var code: String = source.left(end) + "\tfloat dim = mix(1.0, jade_paint, glow);" \
			+ " ALBEDO *= dim; EMISSION *= dim;\n" + source.substr(end)
	# Cracks the art hides until Energy lights them would cover the whole staff.
	code = code.replace("max(glow, hid)", "glow")
	return code.replace("shader_type spatial;",
			"shader_type spatial;\nuniform float jade_paint = 1.0;")
