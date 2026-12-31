# The strikes that start in the hips, each with what its body does:
# view/model/strike_roll.gd draws them. A number changed here changes a strike's
# key, and its planned arms are put aside until a tool remakes them.
extends RefCounted

## Only these strikes yet. Headings in degrees, left of the opponent is positive,
## wound up, at the hit and followed through: hips, then chest.
const FIRST: Dictionary = {
	"Straight Cut": [Vector3(-8.0, 8.0, 10.0), Vector3(-8.0, 5.0, 9.0)],
	"First Wind": [Vector3(-28.0, 20.0, 45.0), Vector3(-40.0, 13.0, 65.0)],
	"Lazy Swing": [Vector3(-40.0, 18.0, 42.0), Vector3(-69.0, -12.0, 49.0)],
	"Pole Drop": [Vector3(10.0, -8.0, -18.0), Vector3(4.0, -8.0, -38.0)],
	"Turning Tide": [Vector3(-28.0, 30.0, 38.0), Vector3(-40.0, 25.0, 55.0)],
	"Rising Moon": [Vector3(-20.0, 18.0, 24.0), Vector3(-24.0, 18.0, 24.0)],
	"Root Splitter": [Vector3(-10.0, 8.0, 12.0), Vector3(-10.0, 5.0, 11.0)],
	"Other Way": [Vector3(32.0, -24.0, -36.0), Vector3(54.0, -28.0, -74.0)],
	"Double Drop": [Vector3(14.0, -14.0, -18.0), Vector3(44.0, -18.0, -28.0)],
	"Grass Sweep": [Vector3(-46.0, 40.0, 52.0), Vector3(-91.0, 6.0, 72.0)],
	"Millwheel": [Vector3(-28.0, 24.0, 40.0), Vector3(-44.0, -18.0, 64.0)],
	"Stone Poke": [Vector3(-28.0, -10.0, -10.0), Vector3(-48.0, -38.0, -38.0)],
	"Skyhook": [Vector3(-24.0, 6.0, 14.0), Vector3(-38.0, -10.0, 4.0)],
	"Toe Crusher": [Vector3(-30.0, -6.0, -6.0), Vector3(-36.0, -18.0, -18.0)],
	"Tail Feint": [Vector3(-124.0, 6.0, 30.0), Vector3(-140.0, 10.0, 56.0)],
	"Air Swing": [Vector3(-28.0, 8.0, 20.0), Vector3(-52.0, 12.0, 40.0)],
	"Monkey Leap": [Vector3(-30.0, 20.0, 38.0), Vector3(-58.0, -18.0, 60.0)],
	"Tumbling Swing": [Vector3(-30.0, 20.0, 38.0), Vector3(-56.0, -18.0, 62.0)],
	"Second Wind": [Vector3(-22.0, 24.0, 40.0), Vector3(-40.0, 20.0, 62.0)],
	"Falling Leaf": [Vector3(-14.0, 12.0, 16.0), Vector3(-18.0, 12.0, 16.0)],
	"Returning Cut": [Vector3(14.0, -10.0, -14.0), Vector3(18.0, -10.0, -16.0)],
	"Crosswind": [Vector3(-28.0, 24.0, 48.0), Vector3(-40.0, 22.0, 72.0)],
	"Long Thrust": [Vector3(-28.0, 10.0, 12.0), Vector3(-58.0, 16.0, 18.0)],
	"Reed Cutter": [Vector3(-36.0, 14.0, 24.0), Vector3(-76.0, 26.0, 60.0)],
	# The close strikes: an elbow with the left arm turns right, a knee from the
	# right leg turns left.
	"Lee Side": [Vector3(10.0, -28.0, -32.0), Vector3(14.0, -38.0, -44.0)],
	"Short Answer": [Vector3(-12.0, 14.0, 16.0), Vector3(-16.0, 18.0, 22.0)],
	"Threshold": [Vector3(-8.0, 16.0, 18.0), Vector3(-6.0, 8.0, 10.0)],
	"Elbow Room": [Vector3(10.0, -28.0, -32.0), Vector3(14.0, -38.0, -44.0)],
	"Stub": [Vector3(-14.0, 14.0, 18.0), Vector3(-20.0, 20.0, 26.0)],
	"Knock Knock": [Vector3(-8.0, 16.0, 18.0), Vector3(-6.0, 8.0, 10.0)],
}
const EARLIER: Dictionary = {"Turning Tide": [-10.0, -7.0], "Long Thrust": [-5.0, -4.0],
		"Other Way": [-10.0, -7.0], "Tail Feint": [-14.0, -11.0],
		"Lee Side": [-6.0, -3.0], "Short Answer": [-6.0, -3.0], "Threshold": [-6.0, -3.0],
		"Elbow Room": [-6.0, -3.0], "Stub": [-6.0, -3.0], "Knock Knock": [-6.0, -3.0]}
## What the body does besides turning, as [tick from the hit, value] in order:
## the hips' height and way forward in meters, and how far the trunk arches back
## in radians, folding forward below zero. Legs stay planted, so a lower hip is
## bent knees. "on_ball" keeps the back toes down under the raised heel, at this
## ankle height, and lets the leg reach for it. "staff" moves the staff's line, in
## meters forward, up and to his right, where it would pass into his neck or head.
## "arm_waits" keeps the hand back until the blade's own way there.
## "kneels" keeps a low knee on the floor and lets the foot give. "two_hands" keeps
## the chest from turning after a far sword, which leaves the hilt behind the second
## hand.
const BODY: Dictionary = {
	# Weight goes on to the front foot.
	"Turning Tide": {"rise": [[-8.0, 0.0], [-2.0, -0.07], [0.0, -0.11], [3.0, -0.09]], "drive": [[-7.0, 0.0], [0.0, 0.11]],
			"arch": [[-6.0, 0.0], [0.0, -0.14]]},
	# Down, then up out of the legs with the blade.
	"Rising Moon": {"rise": [[-19.0, 0.0], [-9.0, -0.15], [-4.0, -0.15], [0.0, -0.075], [4.0, -0.03]],
			"drive": [[-5.0, 0.0], [0.0, 0.14], [4.0, 0.01]],
			"arch": [[-19.0, 0.0], [-9.0, -0.12], [-4.0, -0.12], [0.0, 0.05], [4.0, 0.08]],
			"head": [[-6.0, 0.0], [0.0, 0.2], [8.0, 0.1], [14.0, 0.0]]},
	# The spine as a bow, then folded from the hips with the knees giving.
	"Root Splitter": {"rise": [[-3.0, 0.0], [1.0, -0.035]], "drive": [[-6.0, 0.0], [0.0, 0.06]],
			"arch": [[-20.0, 0.0], [-9.0, 0.2], [-6.0, 0.2], [-4.0, 0.28], [-3.0, 0.24], [0.0, -0.55], [3.0, -0.68], [10.0, -0.72]],
			"bow": [[-3.0, 0.0], [0.0, 0.4]]},
	# The weight crosses to the front foot with the swing.
	"Other Way": {"staff": [[-9.0, Vector3.ZERO], [-5.0, Vector3(0.08, -0.12, -0.08)],
				[-3.0, Vector3(0.08, -0.12, -0.08)], [0.0, Vector3(0.0, -0.06, 0.02)],
				[2.0, Vector3(0.0, -0.06, 0.02)], [4.0, Vector3(0.3, -0.14, 0.18)],
				[5.0, Vector3(0.4, -0.06, 0.3)], [7.0, Vector3(0.1, 0.0, 0.0)],
				[10.0, Vector3(0.05, -0.05, 0.05)], [11.0, Vector3.ZERO],
				[14.0, Vector3(0.28, -0.12, 0.0)], [16.0, Vector3(0.28, -0.12, 0.0)],
				[20.0, Vector3.ZERO]],
			"rise": [[-4.0, 0.0], [0.0, -0.05], [5.0, -0.03]], "drive": [[-6.0, 0.0], [0.0, 0.07]],
			"arch": [[-6.0, 0.0], [-2.0, 0.13], [0.0, 0.15]], "head": [[-5.0, 0.0], [0.0, 0.28], [8.0, 0.15], [14.0, 0.0]]},
	# Tall with the staff up, then everything behind it down on to the front knee.
	# He is bent far already, so he folds at the hips and his head stays up.
	"Double Drop": {"rise": [[-4.0, 0.0], [0.0, -0.06], [4.0, -0.06]], "drive": [[-6.0, 0.0], [0.0, 0.05]],
			"arch": [[-14.0, 0.0], [-8.0, 0.22], [-4.0, 0.22], [0.0, 0.27], [5.0, 0.1]],
			"tip": [[-4.0, 0.0], [0.0, -0.22], [5.0, -0.25]],
			"head": [[-7.0, 0.0], [-2.0, 0.45], [8.0, 0.3], [14.0, 0.0]]},
	# Low already: the hips go on through it.
	"Grass Sweep": {"rise": [[-4.0, 0.0], [0.0, -0.03]], "drive": [[-6.0, 0.0], [0.0, 0.07]],
			"arch": [[-5.0, 0.0], [0.0, -0.06]], "head": [[-5.0, 0.0], [0.0, 0.15], [10.0, 0.0]]},
	# The wheel done, the step goes out with the swing.
	"Millwheel": {"staff": [[-5.0, Vector3.ZERO], [-2.0, Vector3(0.0, -0.1, 0.12)],
				[-1.0, Vector3(-0.1, -0.15, -0.18)], [0.0, Vector3.ZERO], [3.0, Vector3(0.0, 0.0, 0.04)],
				[6.0, Vector3(0.1, 0.0, 0.0)], [9.0, Vector3.ZERO]],
			"on_ball": 0.031, "rise": [[-4.0, 0.0], [0.0, -0.02]], "drive": [[-6.0, 0.0], [0.0, 0.025], [7.0, -0.01]],
			"arch": [[-7.0, 0.0], [-2.0, 0.25], [0.0, 0.26]], "head": [[-5.0, 0.0], [0.0, 0.2], [10.0, 0.0]]},
	# Coiled back, then the whole body behind the end of the staff.
	"Stone Poke": {"staff": [[-5.0, Vector3.ZERO], [-2.0, Vector3(0.0, -0.03, 0.03)], [15.0, Vector3(0.0, -0.03, 0.03)], [19.0, Vector3.ZERO]],
			"rise": [[-4.0, 0.0], [0.0, -0.01]], "drive": [[-6.0, -0.0], [0.0, 0.1]],
			"arch": [[-6.0, 0.0], [0.0, 0.2]], "head": [[-5.0, 0.0], [0.0, 0.2], [10.0, 0.0]]},
	# Down with the hook drawn back, then up out of the legs: tall on the ball of
	# the back foot.
	"Skyhook": {"staff": [[-20.0, Vector3.ZERO], [-16.0, Vector3(0.2, -0.1, 0.1)],
				[-15.0, Vector3(0.2, -0.1, 0.1)], [-11.0, Vector3(0.0, -0.12, 0.05)],
				[-7.0, Vector3(0.0, -0.12, 0.05)], [-4.0, Vector3(0.16, -0.08, 0.0)],
				[-2.0, Vector3(0.26, -0.18, -0.05)], [0.0, Vector3.ZERO], [18.0, Vector3.ZERO],
				[20.0, Vector3(0.08, -0.08, 0.2)], [22.0, Vector3(0.14, 0.0, 0.0)],
				[26.0, Vector3(0.24, -0.1, 0.2)], [29.0, Vector3(0.24, -0.1, 0.2)],
				[34.0, Vector3.ZERO]],
			"on_ball": 0.031,
			"rise": [[-14.0, 0.0], [-7.0, -0.05], [0.0, -0.035], [4.0, 0.1]],
			"drive": [[-5.0, 0.0], [0.0, 0.07], [4.0, 0.02]],
			"arch": [[-14.0, 0.0], [-7.0, -0.1], [0.0, 0.08], [6.0, 0.12]],
			"head": [[-6.0, 0.0], [0.0, 0.15], [10.0, 0.0]]},
	# Kneeling behind the point: the weight goes down the staff, the eyes stay up.
	"Toe Crusher": {"rise": [[-1.0, 0.0], [0.0, 0.0]], "drive": [[-6.0, 0.0], [0.0, 0.04]],
			"arch": [[-6.0, 0.0], [0.0, 0.12]], "head": [[-5.0, 0.0], [0.0, 0.25], [12.0, 0.0]]},
	# The long way round, the hips unwinding it.
	"Tail Feint": {"staff": [[-19.0, Vector3.ZERO], [-16.0, Vector3(0.0, -0.095, 0.025)], [-13.0, Vector3.ZERO],
				[-7.0, Vector3.ZERO], [-4.0, Vector3(0.2, 0.1, 0.0)], [-3.0, Vector3(0.2, 0.1, 0.0)],
				[-1.0, Vector3(0.0, -0.05, 0.0)], [2.0, Vector3(0.0, -0.05, 0.0)],
				[4.0, Vector3(0.1, 0.0, 0.0)], [5.0, Vector3(0.1, 0.0, 0.0)], [8.0, Vector3.ZERO]],
			"on_ball": 0.031, "rise": [[-4.0, 0.0], [0.0, -0.03]], "drive": [[-6.0, 0.0], [0.0, 0.025], [7.0, -0.01]],
			"arch": [[-10.0, 0.0], [-4.0, 0.1], [0.0, 0.05]], "head": [[-5.0, 0.0], [0.0, 0.15], [10.0, 0.0]]},
	# No ground to push on: the back opens, then shuts on the swing.
	"Air Swing": {"rise": [[-1.0, 0.0], [0.0, 0.0]], "drive": [[-1.0, 0.0], [0.0, 0.0]],
			"arch": [[-9.0, 0.0], [-4.0, 0.15], [0.0, -0.05], [4.0, -0.08], [8.0, 0.0]],
			"head": [[-4.0, 0.0], [0.0, 0.1], [8.0, 0.0]]},
	# In the air from here until it has landed: the back opens at the top of the
	# leap and shuts on the swing.
	"Monkey Leap": {"staff": [[-8.0, Vector3.ZERO], [-5.0, Vector3(0.2, 0.0, 0.0)],
			[-3.0, Vector3(0.3, 0.0, -0.15)], [-1.0, Vector3(0.3, 0.0, -0.15)], [0.0, Vector3.ZERO],
			[3.0, Vector3.ZERO], [6.0, Vector3(0.12, -0.1, 0.0)], [9.0, Vector3(0.12, -0.05, 0.0)],
			[12.0, Vector3(0.15, -0.1, 0.0)], [16.0, Vector3(0.3, -0.1, 0.0)], [19.0, Vector3(0.15, 0.0, 0.0)], [23.0, Vector3.ZERO]],
			"aloft": true, "after": [-18.0, -13.0], "rise": [[-1.0, 0.0], [0.0, 0.0]], "drive": [[-1.0, 0.0], [0.0, 0.0]],
			"arch": [[-10.0, 0.0], [-5.0, 0.15], [0.0, -0.05], [4.0, -0.08], [8.0, 0.0]],
			"head": [[-4.0, 0.0], [0.0, 0.1], [8.0, 0.0]]},
	# Out of the somersault: down on to the legs and the hips go on into it.
	"Tumbling Swing": {"staff": [[-7.0, Vector3.ZERO], [-5.0, Vector3(0.2, 0.0, 0.1)], [-3.0, Vector3(0.0, 0.0, 0.03)],
				[-1.0, Vector3(0.0, 0.05, 0.03)], [1.0, Vector3(0.0, 0.0, 0.03)],
				[6.0, Vector3(0.0, -0.06, 0.0)], [16.0, Vector3(0.0, -0.06, 0.0)], [22.0, Vector3.ZERO]],
			"after": [-6.0, -2.0], "on_ball": 0.031, "rise": [[-5.0, 0.0], [0.0, -0.05], [5.0, -0.03]],
			"drive": [[-6.0, 0.0], [0.0, 0.06]], "arch": [[-6.0, 0.0], [-2.0, 0.12], [0.0, 0.15]],
			"head": [[-4.0, 0.0], [0.0, 0.2], [10.0, 0.0]]},
	# The second of the pair: the weight comes on to the front foot with it.
	"Second Wind": {"two_hands": true, "rise": [[-5.0, 0.0], [0.0, -0.05], [5.0, -0.03]], "drive": [[-6.0, 0.0], [0.0, 0.07]],
			"arch": [[-6.0, 0.0], [0.0, -0.08]], "head": [[-5.0, 0.0], [0.0, 0.08], [10.0, 0.0]]},
	# The end of the three: the spine opens under the raised blade, then all of
	# him comes down with it.
	"Falling Leaf": {"rise": [[-4.0, 0.0], [0.0, -0.08], [6.0, -0.07]], "drive": [[-6.0, 0.0], [0.0, 0.09]],
			"arch": [[-14.0, 0.0], [-7.0, 0.2], [-4.0, 0.2], [0.0, -0.22], [4.0, -0.3]],
			"head": [[-5.0, 0.0], [0.0, 0.2], [12.0, 0.0]]},
	# Back the other way from the first cut: the other hip leads.
	"Returning Cut": {"rise": [[-4.0, 0.0], [0.0, -0.05], [5.0, -0.04]], "drive": [[-6.0, 0.0], [0.0, 0.06]],
			"arch": [[-13.0, 0.0], [-6.0, 0.15], [-3.0, 0.15], [0.0, -0.14], [4.0, -0.2]],
			"head": [[-5.0, 0.0], [0.0, 0.14], [12.0, 0.0]]},
	# Wide and level: the weight goes across on to the front foot.
	"Crosswind": {"rise": [[-6.0, 0.0], [0.0, -0.06], [6.0, -0.04]], "drive": [[-6.0, 0.0], [0.0, 0.08]],
			"arch": [[-6.0, 0.0], [0.0, -0.09]], "head": [[-5.0, 0.0], [0.0, 0.09], [10.0, 0.0]]},
	# Coiled, then the whole of him behind the point.
	"Long Thrust": {"two_hands": true, "arm_waits": true, "rise": [[-4.0, 0.0], [0.0, -0.05]], "drive": [[-6.0, 0.0], [0.0, 0.11]],
			"arch": [[-10.0, 0.0], [-5.0, 0.08], [-3.0, 0.08], [0.0, -0.12]],
			"head": [[-5.0, 0.0], [0.0, 0.12], [12.0, 0.0]]},
	# Low already: up a little while wound, then down through the cut.
	"Reed Cutter": {"kneels": true, "rise": [[-17.0, 0.0], [-12.0, 0.15], [-3.0, 0.15], [0.0, -0.07], [3.0, -0.08],
			[8.0, -0.1], [15.0, -0.08], [20.0, 0.0]], "drive": [[-6.0, 0.0], [0.0, 0.0]],
			"arch": [[-6.0, 0.0], [0.0, -0.07]], "head": [[-5.0, 0.0], [0.0, 0.07], [10.0, 0.0]]},
}
## "staff" for a strike with nothing else in BODY, keyed the same way.
const STAFF: Dictionary = {
	"Air Swing": [[-8.0, Vector3.ZERO], [-5.0, Vector3(0.2, 0.0, 0.0)],
		[-3.0, Vector3(0.3, 0.0, -0.15)], [-1.0, Vector3(0.3, 0.0, -0.15)], [0.0, Vector3.ZERO],
		[3.0, Vector3(0.0, -0.03, 0.0)], [9.0, Vector3(0.2, 0.0, 0.0)],
		[13.0, Vector3.ZERO]],
	"Grass Sweep": [[-10.0, Vector3.ZERO], [-6.0, Vector3(0.25, -0.05, 0.1)],
		[-4.0, Vector3(0.42, -0.05, 0.14)], [-3.0, Vector3(0.42, -0.02, 0.28)],
		[-2.0, Vector3(0.22, 0.0, 0.18)], [-1.0, Vector3(0.2, -0.14, 0.1)], [0.0, Vector3.ZERO],
		[2.0, Vector3.ZERO], [5.0, Vector3(0.1, 0.0, 0.0)], [9.0, Vector3.ZERO]],
	"Lazy Swing": [[-8.0, Vector3.ZERO], [-5.0, Vector3(0.2, 0.0, -0.12)],
		[-2.0, Vector3(0.3, 0.0, -0.2)], [-1.0, Vector3(0.25, 0.0, -0.18)], [0.0, Vector3.ZERO],
		[2.0, Vector3.ZERO], [4.0, Vector3(0.2, 0.0, -0.12)], [6.0, Vector3(0.2, 0.0, -0.12)],
		[9.0, Vector3.ZERO]]}
## A staff strike's elbows, left then right, ride one arc each from the wind-up
## to the hit: the way from the shoulder to the elbow at the wind-up, half way
## and at the hit, forward, up and to his right. Left to the arms' own rules they
## cross over in one tick.
const ELBOWS: Dictionary = {
	"Pole Drop": [[Vector3(-24, 12, 9), Vector3(-6, -22, 16), Vector3(16, -23, 2)],
			[Vector3(-9, 8, 25), Vector3(-16, 0, 23), Vector3(-22, -6, 16)]],
}
## The tick after the hit at which an elbow goes back to the arms' own rules. The
## drop's hands stand still through the blow's hold, so its elbow waits longer.
const ELBOWS_LEAVE: Dictionary = {"Pole Drop": 7.0}
