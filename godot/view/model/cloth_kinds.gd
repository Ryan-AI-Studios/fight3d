# What of a model swings, and what it stays out of: the tables of cloth.gd.
extends RefCounted

## Kind, bones, stiffness, radius, length past the last bone, what it stays out of,
## and the share of the fighter's travel it is carried along with. Trousers cover
## legs that have no model of their own, so they hardly trail.
const KINDS: Array = [
	["HakamaFront", 3, 0.2, 0.056, 0.2, "leg", 0.97], ["HakamaBack", 3, 0.16, 0.04, 0.2, "leg", 0.93],
	["HakamaSide", 3, 0.16, 0.04, 0.2, "leg", 0.93], ["HakamaInner", 3, 0.2, 0.018, 0.2, "leg", 0.97],
	["CoatBack", 4, 0.045, 0.035, 0.14, "coat", 0.75], ["CoatOuter", 4, 0.045, 0.035, 0.18, "coat", 0.75],
	["CoatSide", 3, 0.045, 0.035, 0.28, "coat", 0.75], ["CoatDrape", 3, 0.045, 0.035, 0.09, "body", 0.75],
	["Ponytail", 5, 0.02, 0.012, 0.13, "head", 0.7], ["FrontLock", 3, 0.12, 0.0, 0.04, "", 0.9],
	["Cord", 2, 0.02, 0.012, 0.09, "hips", 0.8],
	["SashFront", 3, 0.05, 0.01, 0.1, "skirt", 0.8], ["SashSide", 3, 0.05, 0.01, 0.1, "skirt", 0.8],
	["SashBack", 3, 0.05, 0.01, 0.1, "skirt", 0.8], ["SashEnd", 4, 0.05, 0.02, 0.13, "skirt", 0.8],
]
## Name, the bones it runs between (or a bone and a way from it), how thick.
const LIMBS: Dictionary = {
	"thighL": ["LeftUpperLeg", "LeftLowerLeg", 0.07], "thighR": ["RightUpperLeg", "RightLowerLeg", 0.07],
	"shinL": ["LeftLowerLeg", "LeftFoot", 0.05], "shinR": ["RightLowerLeg", "RightFoot", 0.05],
	"footL": ["LeftFoot", "LeftToes", 0.05], "footR": ["RightFoot", "RightToes", 0.05],
	"belly": ["Hips", "Chest", 0.11], "chest": ["Chest", "Neck", 0.12], "head": ["Neck", "Head", 0.1],
	"tail": ["Tail1", "Tail4", 0.045],
}
