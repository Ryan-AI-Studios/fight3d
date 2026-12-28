# The actions a player can bind, and how held actions become an input word.
extends RefCounted

const Bits := preload("res://input/bits.gd")

# "toward" has no bit: it turns into LEFT or RIGHT from the side the fighter is on.
const ALL: PackedStringArray = ["up", "down", "left", "right", "horizontal", "vertical",
	"kick", "energy", "guard", "throw", "ultimate", "jump", "toward"]
const REQUIRED: PackedStringArray = ["up", "down", "left", "right", "horizontal", "vertical",
	"kick", "energy", "guard", "throw", "ultimate", "jump"]
const BIT: Dictionary = {"up": Bits.UP, "down": Bits.DOWN, "left": Bits.LEFT, "right": Bits.RIGHT,
	"horizontal": Bits.HORIZONTAL, "vertical": Bits.VERTICAL, "kick": Bits.KICK,
	"energy": Bits.ENERGY, "guard": Bits.GUARD, "throw": Bits.THROW, "ultimate": Bits.ULTIMATE, "jump": Bits.JUMP}


static func title(action: String) -> String:
	return action.capitalize()


# held: a Dictionary whose keys are the actions held this tick.
static func word(held: Dictionary, toward_right: bool) -> int:
	var result: int = 0
	for action: String in held:
		result |= int(BIT.get(action, 0))
	# Opposite directions held together cancel out.
	for pair: int in [Bits.UP | Bits.DOWN, Bits.LEFT | Bits.RIGHT]:
		if result & pair == pair:
			result &= ~pair
	if held.has("toward"):
		result &= ~(Bits.LEFT | Bits.RIGHT)
		result |= Bits.RIGHT if toward_right else Bits.LEFT
	return result
