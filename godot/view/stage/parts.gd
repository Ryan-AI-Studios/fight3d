# The parts of a blow's weight on the camera and the stage, each switched off by
# itself: off is how the game was before that part.
extends RefCounted

## The camera knock of a heavy blow; off, the old shake.
static var knock: bool = true
## The knock turns the camera; off, it moves it.
static var turning: bool = true
## The step closer on a launch, a slam and a heavy Counter Hit.
static var step: bool = true
## The Ultimate dims slowly; off, the near-black snap.
static var dim: bool = true
static var cracks: bool = true
static var dust: bool = true
static var wind: bool = true

## The player's camera shake setting, 0 to 1. It governs every shake of the view.
static var shake: float = 1.0
