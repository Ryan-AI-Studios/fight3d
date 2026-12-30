# Plays sounds by name from res://art/sounds: <name>_1.wav and on. The files are
# private art, so without them everything here does nothing. Which variant and
# pitch is chosen with its own numbers, never the simulation's.
extends Node

const Volume := preload("res://view/sound/volume.gd")

## Sounds at once.
const VOICES: int = 8
const PITCH: float = 0.04
## Left to right across the screen: how far a sound leans to its side.
const LEAN: float = 0.5
## A 2D voice in the middle reaches each speaker 5.6 decibels under its file, as
## measured. This gives back all but 2 of them, so that no sound alone, at the
## screen's edge where it is about 1 higher, reaches the limiter's ceiling.
const GAIN: float = 3.6
## The sound that must stand out. Rather than being louder, everything else is
## this many decibels quieter while it starts, then comes back.
const OVER_ALL: String = "deflect"
const DUCK_DB: float = 10.0
const DUCK_HOLD: float = 0.35
const DUCK_BACK: float = 0.25
## A heavy blow also has the others step back, by less: see weight.gd. Its own
## sounds stay full.
const BLOW_HOLD: float = 0.15
const BLOW_BACK: float = 0.3
const STRIKES: Array[String] = ["hit_light", "hit_heavy", "hit_kick", "claw_hit", "staff_hit_light",
		"staff_hit_heavy", "counter", "throw_land", "knockdown", "thud_heavy", "thud_launch",
		"thud_slam", "deflect", "storm_burst"]
## The sounds that last. A scene does not end them, so before it strikes they are
## turned down; its own sounds are the owner's picks and stay as they are.
const BED: Array[String] = ["energy_charge", "wind_flight"]
const HUSH_DB: float = 12.0
## Tones that would sound wrong pitched.
const FIXED: Array[String] = ["deflect", "round_opens", "round_won", "match_won"]

var folder: String = "res://art/sounds"
## Name to its variants; filled as names are first asked for.
var streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer2D] = []
var _priorities: Array[int] = []
var _started: Array[int] = []
var _names: Array[String] = []
## The fighter each voice's sound is of, or -1.
var _owners: Array[int] = []
var _ducked: float = 0.0
var _blow_db: float = 0.0
var _blow_left: float = 0.0
## Per voice: it began with the blow being ducked for, and does not step back.
var _own: Array[bool] = []
var _hushing: bool = false
var _last: Dictionary = {}
var _count: int = 0
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	Volume.bus()
	for i: int in VOICES:
		var voice := AudioStreamPlayer2D.new()
		voice.bus = Volume.BUS
		# No fading with distance: the place on screen only leans it left or right.
		voice.attenuation = 0.0
		voice.max_distance = 1000000.0
		voice.panning_strength = LEAN
		add_child(voice)
		_voices.append(voice)
		_priorities.append(0)
		_names.append("")
		_owners.append(-1)
		_started.append(0)
		_own.append(false)


## Plays one variant of name at a place on screen, never the one played last.
## When every voice is busy it takes the least important, oldest one, if that is
## no more important than this.
func play(name: String, priority: int, at: Vector2, owner_of: int = -1, own: bool = false) -> bool:
	var found: Array = variants(name)
	if found.is_empty():
		return false
	var chosen: int = -1
	for i: int in _voices.size():
		if not _voices[i].playing:
			chosen = i
			break
		if _priorities[i] <= priority and (chosen < 0 or _priorities[i] < _priorities[chosen]
				or (_priorities[i] == _priorities[chosen] and _started[i] < _started[chosen])):
			chosen = i
	if chosen < 0:
		return false
	var voice: AudioStreamPlayer2D = _voices[chosen]
	voice.stream = found[pick(name, found.size())]
	voice.pitch_scale = 1.0 if FIXED.has(name) else 1.0 + _random.randf_range(-PITCH, PITCH)
	voice.position = at
	_names[chosen] = name
	_owners[chosen] = owner_of
	_own[chosen] = own
	if name == OVER_ALL:
		_ducked = DUCK_HOLD + DUCK_BACK
	_set_levels()
	voice.play()
	_count += 1
	_started[chosen] = _count
	_priorities[chosen] = priority
	return true


## Which variant to play next: any but the one before.
func pick(name: String, count: int) -> int:
	var last: int = _last.get(name, -1)
	var next: int = 0
	if count > 1:
		next = _random.randi_range(0, count - (2 if last >= 0 else 1))
		if last >= 0 and next >= last:
			next += 1
	_last[name] = next
	return next


## What is sounding now, by priority.
func playing() -> Array[int]:
	var result: Array[int] = []
	for i: int in _voices.size():
		if _voices[i].playing:
			result.append(_priorities[i])
	result.sort()
	return result


func _process(delta: float) -> void:
	advance(delta)


## Lets the others come back after the sound over them all.
func advance(delta: float) -> void:
	if _ducked > 0.0 or _blow_left > 0.0:
		_ducked = maxf(_ducked - delta, 0.0)
		_blow_left = maxf(_blow_left - delta, 0.0)
		_set_levels()


## The others step back by this many decibels. A blow inside another's keeps the
## deeper of what is left and its own, so a flurry does not pump.
func duck(decibels: float) -> void:
	_blow_db = maxf(decibels, _blow_down())
	# What was an earlier blow's own steps back for this one.
	_own.fill(false)
	_blow_left = BLOW_HOLD + BLOW_BACK
	_set_levels()


func hush(on: bool) -> void:
	if on != _hushing:
		_hushing = on
		_set_levels()


func _blow_down() -> float:
	return _blow_db * clampf(_blow_left / BLOW_BACK, 0.0, 1.0)


func _set_levels() -> void:
	var down: float = DUCK_DB * clampf(_ducked / DUCK_BACK, 0.0, 1.0)
	for i: int in _voices.size():
		var back: float = 0.0 if _names[i] == OVER_ALL else down
		if not _own[i] and not STRIKES.has(_names[i]):
			back = maxf(back, _blow_down())
		if _hushing and BED.has(_names[i]):
			back += HUSH_DB
		_voices[i].volume_db = GAIN - back


## Cuts off a sound that has lost its reason, one fighter's alone if he is named.
func stop(name: String, owner_of: int = -1) -> void:
	for i: int in _voices.size():
		if _names[i] == name and owner_of in [-1, _owners[i]]:
			_voices[i].stop()


func stop_all() -> void:
	_ducked = 0.0
	_blow_left = 0.0
	_hushing = false
	for voice: AudioStreamPlayer2D in _voices:
		voice.stop()


# A sound still going as the game closes would be left behind.
func _exit_tree() -> void:
	stop_all()
	for voice: AudioStreamPlayer2D in _voices:
		voice.stream = null
	streams.clear()


func _there(path: String) -> bool:
	return ResourceLoader.exists(path)


func _stream_of(path: String) -> AudioStream:
	return load(path) as AudioStream


## The streams of a name, none if it has no files.
func variants(name: String) -> Array:
	if not streams.has(name):
		var found: Array = []
		var number: int = 1
		while _there("%s/%s_%d.wav" % [folder, name, number]):
			var stream: AudioStream = _stream_of("%s/%s_%d.wav" % [folder, name, number])
			number += 1
			# A file that cannot be read does not silence those after it.
			if stream != null:
				found.append(stream)
		streams[name] = found
	return streams[name]
