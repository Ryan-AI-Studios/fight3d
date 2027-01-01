# How each of the staff fighter's moves is drawn back and follows through. by is
# what strikes and swing how the staff gets there. wound, hit and done change the
# guard before, at and after the blow. from is where the right hand waits for
# it, over how far above the blow that hand is, apart how far up the staff the
# left one holds, aim what is added to the blow's height, sink how much lower
# the hips drop, wheel spins the staff round before him and tumble turns him
# over while the move gathers. glance turns the head
# away while a move gathers; the staff itself never misleads.
extends RefCounted

const SWEPT: Dictionary = {"swing": "round", "swung": 0.18, "from": Vector3(0.22, 0.0, 0.3),
	"apart": 0.46,
	"wound": {"hand": Vector3(-0.12, 1.12, 0.4), "dir": Vector3(-0.86, 0.12, 0.5), "grip": -0.25,
		"grip2": 0.15, "hip": 0.56, "lean": 0.12, "yaw": -0.35, "twist": -0.55, "glance": 0.9,
		"tail": Vector3(0.0, -1.0, 1.4)},
	"hit": {"yaw": -0.1, "twist": 0.0, "lean": 0.12, "tail": Vector3(-0.2, 0.3, 1.2)},
	"done": {"hand": Vector3(0.34, 0.95, 0.04), "dir": Vector3(0.1, -0.1, -0.95), "yaw": -0.1,
		"twist": 0.5, "tail": Vector3(-0.2, 0.9, 1.2)}}

# The same swing with the legs drawn up: the hands close in, the chest over them.
const LEAPT: Dictionary = {"swing": "round", "swung": 0.18, "from": Vector3(0.12, 0.0, 0.18),
	"apart": 0.38, "wound": SWEPT["wound"],
	"hit": {"yaw": 0.45, "twist": 0.0, "lean": 0.2, "tail": Vector3(-0.2, 0.3, 1.2)},
	"done": SWEPT["done"]}

# The same blow off a jump: Monkey Leap's trunk, and the hands low after it.
const AIRED: Dictionary = {"pull": [[5, 7, Vector3(-0.08, 0.06, 0.0)]], "swing": "round", "swung": 0.18, "from": LEAPT["from"],
	"apart": 0.38, "wound": SWEPT["wound"], "hit": LEAPT["hit"], "carried": true,
	"done": {"hand": Vector3(0.35, 0.5, 0.0), "dir": Vector3(0.1, -0.05, -0.995), "yaw": 0.2,
		"twist": 0.8, "lean": 0.3, "tail": Vector3(-0.2, 0.9, 1.2)}}

# The first swing at the end of a run: the hips carry the hands on after it.
const TUMBLED: Dictionary = {"swing": "round", "swung": 0.18, "from": Vector3(0.34, 0.0, 0.3),
	"apart": 0.46, "wound": SWEPT["wound"],
	"hit": {"yaw": 0.3, "twist": 0.0, "lean": 0.12, "tail": Vector3(-0.2, 0.3, 1.2)},
	"carried": true,
	"done": {"hand": Vector3(0.42, 0.6, 0.1), "dir": Vector3(0.1, -0.1, -0.95), "yaw": 0.2,
		"twist": 0.5, "tail": Vector3(-0.2, 0.9, 1.2)}}

# Back the way the first swing went, from the crossed arms it ended in.
const BACKHAND: Dictionary = {"swing": "round", "swung": 0.12, "from": Vector3(0.18, 0.0, 0.25),
	"apart": 0.45,
	"wound": {"hand": Vector3(0.14, 1.0, -0.28), "dir": Vector3(-0.86, 0.3, -0.42), "grip": -0.25,
		"grip2": 0.15, "hip": 0.5, "yaw": 0.4, "twist": 0.55, "glance": -0.8,
		"tail": Vector3(0.0, 1.0, 1.4)},
	"hit": {"yaw": 0.0, "twist": 0.05},
	"done": {"hand": Vector3(0.2, 0.85, 0.4), "dir": Vector3(-0.1, 0.0, 1.0), "yaw": -0.35,
		"twist": -0.2, "tail": Vector3(-0.2, -0.9, 1.2)}}

# A whole wheel before him, then out and round.
const WHEELED: Dictionary = {"swing": "round", "swung": 0.18, "from": Vector3(0.3, 0.0, 0.14),
	"apart": 0.46, "wheel": true,
	"wound": {"hand": Vector3(0.05, 0.95, 0.42), "dir": Vector3(-0.5, 0.75, 0.43), "grip": -0.05,
		"grip2": -0.3, "hip": 0.54, "lean": 0.18, "yaw": -0.3, "twist": -0.45, "glance": 0.5,
		"tail": Vector3(0.2, -0.6, 1.8)},
	"hit": {"yaw": -0.1, "twist": 0.3, "lean": 0.3},
	"done": {"hand": Vector3(0.34, 0.95, 0.12), "dir": Vector3(0.1, -0.1, -0.95), "yaw": 0.2,
		"twist": 0.0, "tail": Vector3(-0.2, 0.9, 1.2)}}

# Turns his back, the tail waving at the opponent, and comes all the way round.
const FEINTED: Dictionary = {"swing": "round", "swung": 0.18, "from": Vector3(0.3, 0.0, 0.22),
	"apart": 0.42,
	# The staff goes up past his face, the chest a little ahead: swung round
	# level it took the front hand behind his back.
	"via": {"hand": Vector3(0.27, 0.74, 0.38), "dir": Vector3(-0.5, 0.85, 0.0), "grip": -0.27,
		"grip2": 0.13, "hip": 0.61, "lean": 0.32, "yaw": -0.27, "twist": -1.10, "look": 0.6, "glance": 0.3,
		"tail": Vector3(0.3, 0.3, 1.8)},
	"wound": {"hand": Vector3(0.1, 1.0, 0.36), "dir": Vector3(-0.96, 0.15, -0.2), "grip": -0.2,
		"grip2": 0.15, "hip": 0.62, "lean": 0.35, "yaw": -0.3, "twist": -2.2, "look": 0.25,
		"glance": 0.5, "tail": Vector3(0.9, 0.0, 1.9)},
	"hit": {"yaw": 0.25, "twist": 0.5, "lean": 0.35, "tail": Vector3(-0.2, 0.8, 0.8)},
	"carried": true,
	"done": {"hand": Vector3(0.35, 0.75, 0.22), "dir": Vector3(0.1, -0.15, -0.995), "yaw": 0.25,
		"twist": 0.2, "lean": 0.35}}

# The heaviest drops carry the staff high behind the crown, the chest
# lifted over hips gone forward, so that the face shows under the arms.
const OVERHEAD: Dictionary = {"swing": "over", "from": Vector3(0.22, 0.0, 0.16), "over": -0.24,
	"aim": -0.08, "apart": 0.46, "sink": 0.08,
	"via": {"elbow_turn": 0.6, "hand": Vector3(0.1, 1.25, -0.36), "dir": Vector3(-0.3, 0.95, 0.0)},
	"wound": {"elbow_turn": 0.35, "hand": Vector3(-0.08, 1.56, -0.19), "dir": Vector3(-0.85, 0.52, 0.0), "grip": -0.45,
		"grip2": -0.15, "hip": 0.68, "lean": -0.28, "drive": 0.08, "yaw": -0.1, "glance": -0.8,
		"tail": Vector3(-0.6, 0.0, 0.7),
		"feet": [Vector3(0.16, 0.031, -0.22), Vector3(-0.26, 0.031, 0.22)]},
	"hit": {"lean": 0.75, "yaw": -0.2, "tail": Vector3(0.6, 0.0, 1.0)},
	"done": {"dir": Vector3(0.9, -0.42, 0.0), "lean": 0.95}}

# Hands come down with it: after the blow he sinks on into the lean, the rear
# hand to the hip and the front one down toward the front knee, so that the
# staff stays below his face.
const DROPPED_LONG: Dictionary = {"swing": "over", "swung": 0.02, "carried": true, "from": Vector3(0.12, 0.0, 0.3),
	"was": Vector3(0.22, 0.0, 0.16),
	"over": -0.24, "aim": -0.08, "apart": 0.44, "sink": 0.08,
	"wound": {"hand": Vector3(-0.02, 1.42, 0.12), "dir": Vector3(-0.8, 0.6, 0.0), "grip": -0.45,
		"grip2": -0.15, "hip": 0.68, "lean": -0.15, "yaw": -0.1, "glance": -0.8,
		"tail": Vector3(-0.6, 0.0, 0.7),
		"feet": [Vector3(0.16, 0.031, -0.22), Vector3(-0.26, 0.031, 0.22)]},
	"hit": {"lean": 0.4, "yaw": -0.3, "tail": Vector3(0.6, 0.0, 1.0)},
	"done": {"hand": Vector3(0.4, 0.65, 0.28), "dir": Vector3(0.9, -0.42, 0.0), "lean": 0.75,
		"yaw": -0.3, "twist": -0.2}}

# Stone Rhythm, straight out of Stone Poke: the hands go up on his right, so
# that the staff passes beside the head, and the hips go forward under it.
const DRUMMED: Dictionary = {"swing": "over", "swung": 0.1, "from": Vector3(0.3, 0.0, 0.4),
	"was": Vector3(0.22, 0.0, 0.16), "over": -0.24, "aim": -0.08, "apart": 0.44, "sink": 0.08,
	"wound": {"hand": Vector3(0.0, 1.5, 0.3), "dir": Vector3(-0.7, 0.7, 0.0), "grip": -0.45,
		"grip2": -0.15, "hip": 0.68, "lean": -0.28, "drive": 0.08, "yaw": -0.1, "glance": -0.8,
		"tail": Vector3(-0.6, 0.0, 0.7),
		"feet": [Vector3(0.16, 0.031, -0.22), Vector3(-0.26, 0.031, 0.22)]},
	"hit": {"lean": 0.4, "yaw": -0.3, "tail": Vector3(0.6, 0.0, 1.0)},
	"done": DROPPED_LONG["done"]}

# OVERHEAD on the long staff's grip, up to the blow and on to the floor: each
# drop has the hands where its own reach leaves both arms room.
const FELLED_HIGH: Dictionary = {"swing": "over", "swung": 0.02, "from": Vector3(0.36, 0.0, 0.26),
	"was": OVERHEAD["from"], "over": -0.24, "aim": -0.08, "apart": 0.48, "sink": 0.08,
	"via": OVERHEAD["via"], "wound": OVERHEAD["wound"],
	"hit": {"lean": 0.4, "yaw": -0.3, "tail": Vector3(0.6, 0.0, 1.0)},
	"done": {"hand": Vector3(0.35, 0.45, 0.34), "dir": Vector3(0.92, -0.3, 0.0), "lean": 0.6,
		"yaw": -0.3, "twist": -0.2}}
# Five Finger Mountain: the hands out to his side, clear of the hips.
const PEAKED: Dictionary = {"swing": "over", "swung": 0.02, "from": Vector3(0.2, 0.0, 0.4),
	"was": OVERHEAD["from"], "over": -0.24, "aim": -0.08, "apart": 0.44, "sink": 0.08,
	"via": OVERHEAD["via"], "wound": OVERHEAD["wound"],
	"hit": {"lean": 0.4, "yaw": -0.3, "tail": Vector3(0.6, 0.0, 1.0)},
	"done": FELLED_HIGH["done"]}
# Root and Branch: to the shin, the hands drawn in and the chest well over. Coming
# down they pass out in front of him, or the front one goes behind his back.
const ROOTED: Dictionary = {"pull": [[-5, -3, Vector3(0.30, 0.00, -0.10)]], "swing": "over", "swung": 0.02, "from": Vector3(0.12, 0.0, 0.26),
	"was": OVERHEAD["from"], "over": -0.24, "aim": -0.08, "apart": 0.36, "sink": 0.08,
	"via": OVERHEAD["via"], "wound": OVERHEAD["wound"],
	"hit": {"lean": 0.6, "yaw": -0.3, "tail": Vector3(0.6, 0.0, 1.0)},
	"done": OVERHEAD["done"]}

const DROPPED_AGAIN: Dictionary = {"swing": "over", "swung": 0.02, "from": Vector3(0.36, 0.0, 0.4),
	"was": Vector3(0.22, 0.0, 0.16), "over": -0.22, "aim": -0.05, "apart": 0.52, "sink": 0.1,
	"wound": {"hand": Vector3(-0.06, 1.38, 0.38), "dir": Vector3(-0.35, 0.91, 0.2), "grip": -0.3,
		"grip2": 0.0, "hip": 0.66, "lean": -0.1, "yaw": 0.2, "glance": 0.6,
		"tail": Vector3(-0.5, 0.5, 0.7)},
	"hit": {"lean": 0.5, "yaw": -0.3, "tail": Vector3(0.6, -0.4, 1.0)},
	"done": FELLED_HIGH["done"]}
# Felled Tree comes off the staff's top, Air Smash off a jump.
const DROPPED_PERCHED: Dictionary = {"swing": "over", "swung": 0.02, "from": Vector3(0.2, 0.0, 0.4),
	"was": OVERHEAD["from"], "over": -0.24, "aim": -0.08, "apart": 0.44, "sink": 0.08,
	"via": OVERHEAD["via"], "wound": OVERHEAD["wound"],
	"hit": {"lean": 0.4, "yaw": -0.3, "tail": Vector3(0.6, 0.0, 1.0)},
	"done": FELLED_HIGH["done"]}
# The first pull keeps the front hand before him as the staff comes down.
const SMASHED: Dictionary = {"pull": [[-5, -4, Vector3(0.30, 0.10, -0.10)],
		[6, 7, Vector3(-0.05, 0.08, 0.0)]], "swing": "over", "swung": 0.02, "from": Vector3(0.05, 0.0, 0.3),
	"was": OVERHEAD["from"], "over": -0.24, "aim": -0.08, "apart": 0.36, "sink": 0.08,
	"via": OVERHEAD["via"], "wound": OVERHEAD["wound"],
	"hit": {"lean": 0.8, "yaw": -0.3, "tail": Vector3(0.6, 0.0, 1.0)},
	"done": FELLED_HIGH["done"]}

const POKED: Dictionary = {"swing": "straight", "swung": 0.18, "from": Vector3(0.24, 0.0, 0.23),
	"was": Vector3(0.24, 0.0, 0.14), "apart": 0.5,
	"wound": {"hand": Vector3(-0.3, 0.72, 0.27), "dir": Vector3(0.96, 0.12, -0.24), "grip": -0.66,
		"grip2": -0.12, "hip": 0.52, "drive": -0.14, "lean": 0.05, "yaw": -0.8, "glance": 0.85,
		"tail": Vector3(0.3, 0.5, 1.0),
		"feet": [Vector3(0.24, 0.031, -0.2), Vector3(-0.42, 0.031, 0.24)]},
	"hit": {"lean": 0.55, "yaw": -0.85, "tail": Vector3(0.45, 0.0, 0.5)}}

# From low behind, round the side and up.
const HOOKED: Dictionary = {"swing": "round", "swung": 0.15, "from": Vector3(0.18, 0.0, 0.26),
	"was": Vector3(0.3, 0.0, 0.18),
	"over": -0.42, "aim": -0.06, "apart": 0.46,
	"wound": {"hand": Vector3(0.24, 0.6, 0.3), "dir": Vector3(-0.82, -0.48, 0.3), "grip": -0.35,
		"grip2": -0.17, "hip": 0.36, "lean": 0.65, "yaw": -0.5, "twist": -0.3, "glance": -0.8,
		"tail": Vector3(0.6, -0.5, 0.9)},
	"hit": {"hip": 0.55, "lean": 0.15, "yaw": 0.0},
	"done": {"hand": Vector3(0.42, 0.92, 0.26), "dir": Vector3(0.2, 0.98, 0.0), "hip": 0.7,
		"lean": -0.15, "yaw": -0.25, "tail": Vector3(-0.6, 0.0, 0.8)}}

const SWEPT_LOW: Dictionary = {"pull": [[-2, -2, Vector3(0.0, 0.062, 0.0)]], "swing": "round", "swung": 0.18, "from": Vector3(0.3, 0.0, 0.24),
	"apart": 0.4, "over": 0.14,
	"wound": {"hand": Vector3(-0.15, 0.52, 0.4), "dir": Vector3(-0.8, -0.02, 0.6), "grip": -0.35,
		"grip2": 0.0, "hip": 0.36, "lean": 0.6, "yaw": -0.3, "twist": -0.8, "glance": -0.7,
		"tail": Vector3(0.7, -0.8, 0.9),
		"feet": [Vector3(0.42, 0.031, -0.2), Vector3(-0.36, 0.031, 0.34)]},
	"hit": {"lean": 0.65, "yaw": 0.3, "twist": 0.8, "tail": Vector3(0.7, 0.6, 0.8)},
	"carried": true,
	"done": {"hand": Vector3(0.35, 0.3, -0.05), "dir": Vector3(0.1, -0.02, -0.995), "yaw": 0.2,
		"twist": 0.8, "lean": 0.4, "tail": Vector3(0.5, 1.0, 0.8)}}

# The end of the staff brought straight down on the foot.
const STABBED_LOW: Dictionary = {"swing": "over", "swung": 0.18, "from": Vector3(0.26, 0.0, 0.4),
	"was": Vector3(0.28, 0.0, 0.14), "over": 0.6, "apart": 0.42,
	"wound": {"hand": Vector3(0.0, 1.22, 0.3), "dir": Vector3(-0.15, 0.99, 0.0), "grip": -0.4,
		"grip2": -0.05, "hip": 0.6, "lean": 0.0, "yaw": -0.3, "glance": 0.7,
		"tail": Vector3(-0.6, 0.4, 0.8)},
	"hit": {"lean": 0.85, "yaw": -0.35, "tail": Vector3(0.7, 0.0, 0.8)}}

const CLAWED: Dictionary = {"by": "claw", "swing": "straight",
	"wound": {"hand": Vector3(-0.24, 0.74, 0.36), "dir": Vector3(-0.2, 0.95, 0.25), "grip": -0.15,
		"free": 1.0, "claw": Vector3(-0.46, 1.3, -0.5), "hip": 0.64, "lean": 0.0, "yaw": 0.5,
		"glance": 0.8, "tail": Vector3(-0.1, 0.9, 1.6)},
	"hit": {"hand": Vector3(-0.22, 0.72, 0.36), "dir": Vector3(-0.3, 0.9, 0.3), "grip": -0.15,
		"lean": 0.45, "yaw": -0.7, "tail": Vector3(0.3, -0.5, 1.2)},
	"done": {"claw": Vector3(0.45, 0.6, 0.15), "yaw": -0.9, "lean": 0.55}}

# The same hand back again, from across the body.
const RAKED: Dictionary = {"by": "claw", "swing": "straight",
	"wound": {"hand": Vector3(-0.24, 0.74, 0.36), "dir": Vector3(-0.2, 0.95, 0.25), "grip": -0.15,
		"free": 1.0, "claw": Vector3(0.2, 1.0, 0.3), "hip": 0.56, "lean": 0.4, "yaw": -1.0,
		"glance": -0.7, "tail": Vector3(-0.1, -0.9, 1.6)},
	"hit": {"hand": Vector3(-0.22, 0.72, 0.36), "dir": Vector3(-0.3, 0.9, 0.3), "grip": -0.15,
		"lean": 0.5, "yaw": -0.4},
	"done": {"claw": Vector3(0.1, 0.9, -0.65), "yaw": 0.2}}

const SWIPED_LOW: Dictionary = {"by": "claw", "swing": "straight",
	"wound": {"hand": Vector3(-0.2, 0.55, 0.4), "dir": Vector3(-0.3, 0.9, 0.3), "grip": -0.15,
		"free": 1.0, "claw": Vector3(-0.4, 0.8, -0.55), "hip": 0.36, "lean": 0.7, "yaw": 0.4,
		"glance": 0.8, "tail": Vector3(0.6, 0.8, 1.2)},
	"hit": {"hand": Vector3(-0.2, 0.55, 0.4), "dir": Vector3(-0.3, 0.9, 0.3), "grip": -0.15,
		"lean": 1.15, "yaw": -0.5, "tail": Vector3(0.9, -0.4, 0.8)},
	"done": {"claw": Vector3(0.4, 0.2, 0.3), "yaw": -0.9}}

const KICKED: Dictionary = {"by": "foot"}
const ROLLED: Dictionary = {"by": "body", "stunt": "roll"}
const STAMPED: Dictionary = {"by": "feet", "stunt": "stamp"}
const VAULTED: Dictionary = {"by": "feet", "stunt": "vault"}
const SLID: Dictionary = {"by": "foot", "stunt": "slide"}

## Legs drawn up under him in the air.
const TUCK: Array = [Vector3(0.18, 0.34, -0.2), Vector3(-0.2, 0.26, 0.22)]

const NAMED: Dictionary = {
	"Lazy Swing": SWEPT, "Monkey Leap": LEAPT, "Air Swing": AIRED, "Tumbling Swing": TUMBLED,
	"Other Way": BACKHAND, "Pole Drop": DROPPED_LONG, "Stone Rhythm": DRUMMED,
	"Double Drop": DROPPED_AGAIN, "Scratch": CLAWED, "Scratch Scratch": RAKED,
	"Mountain Fall": FELLED_HIGH, "Five Finger Mountain": PEAKED,
	"Root and Branch": ROOTED, "Felled Tree": DROPPED_PERCHED,
	"Air Smash": SMASHED,
	"Millwheel": WHEELED, "Stone Poke": POKED, "Shoulder Roll": ROLLED, "Tail Feint": FEINTED,
	"Skyhook": HOOKED, "Grass Sweep": SWEPT_LOW, "Toe Crusher": STABBED_LOW,
	"Low Swipe": SWIPED_LOW, "Two-Foot Stamp": STAMPED, "Vaulting Kick": VAULTED,
	"Baseball Slide": SLID, "Air Kick": KICKED,
}


static func of(move: Dictionary) -> Dictionary:
	var row: Dictionary = NAMED.get(move.name, {})
	if row.is_empty():
		row = SWEPT if move.kind == "horizontal" \
				else (KICKED if move.kind == "kick" else OVERHEAD)
	if move.name == "Tumbling Swing":
		var tumbled: Dictionary = row.duplicate()
		tumbled.tumble = true
		return tumbled
	if move.name == "Felled Tree":
		# It reaches further than a step from the floor covers.
		var felled: Dictionary = row.duplicate()
		felled.lunge = 0.45
		return felled
	if move.direction not in ["up", "air"] or row.has("by"):
		return row
	# In the air the legs are drawn up, and the whole staff swings over them.
	var aloft: Dictionary = row.duplicate(true)
	for part: String in ["wound", "hit"]:
		var pose: Dictionary = aloft.get(part, {})
		pose.feet = TUCK
		aloft[part] = pose
	aloft.sink = 0.0
	aloft.aloft = true
	return aloft
