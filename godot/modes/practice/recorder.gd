# Up to ten seconds of the dummy's input words, kept as seen from the dummy's
# side, so that they still work after the fighters change sides.
extends RefCounted

enum {IDLE, RECORDING, PLAYING}

const LIMIT: int = 600

var state: int = IDLE
var frames: Array[int] = []
var looping: bool = true
## The frame that plays next.
var at: int = 0


func record() -> void:
	state = RECORDING
	frames.clear()


## Takes one tick's relative word. The recording ends itself when it is full.
func add(word: int) -> void:
	if state != RECORDING:
		return
	frames.append(word)
	if frames.size() >= LIMIT:
		stop()


func play(on_a_loop: bool) -> bool:
	stop()
	if frames.is_empty():
		return false
	looping = on_a_loop
	state = PLAYING
	return true


func stop() -> void:
	state = IDLE
	at = 0


## The word for this tick of the playback.
func next() -> int:
	if state != PLAYING:
		return 0
	var word: int = frames[at]
	at += 1
	if at >= frames.size():
		at = 0
		if not looping:
			state = IDLE
	return word
