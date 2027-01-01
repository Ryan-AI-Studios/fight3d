# The places staff_elbow_step_suite finds an elbow jumping while its hand hardly
# moves, as they are today. They are not accepted. Per "Strike|how|arm": each
# tick and how many centimeters farther than its hand the elbow goes there.
extends RefCounted

const JOLTS: Dictionary = {
		"Lazy Swing|lands|Right": {3: 15.5, 6: 9.5, 16: 11.8, 22: 10.1},
		"Lazy Swing|misses|Right": {3: 15.5, 6: 9.5, 22: 14.8},
		"Other Way|lands|Left": {10: 13.6},
		"Other Way|misses|Right": {30: 13.8},
		"Double Drop|lands|Right": {4: 10.3, 5: 9.5},
		"Double Drop|misses|Right": {4: 10.3, 5: 9.5},
		"Millwheel|lands|Right": {28: 10.2},
		"Millwheel|misses|Right": {26: 10.7},
		"Stone Poke|lands|Right": {6: 11.0, 13: 19.7},
		"Stone Poke|misses|Right": {6: 11.0},
		"Tail Feint|lands|Left": {3: 13.3, 4: 10.7, 5: 9.0, 6: 19.1},
		"Tail Feint|misses|Left": {3: 13.3, 4: 10.7, 5: 9.0, 6: 19.1},
		"Grass Sweep|lands|Right": {15: 10.0, 22: 14.2},
		"Grass Sweep|misses|Right": {15: 10.0, 22: 14.8},
		"Toe Crusher|lands|Right": {4: 19.2, 5: 11.3, 8: 11.1, 14: 9.3},
		"Toe Crusher|misses|Right": {4: 19.2, 5: 11.3, 8: 11.1},
		"Monkey Leap|lands|Left": {2: 9.5, 3: 11.7},
		"Monkey Leap|lands|Right": {4: 10.2, 5: 9.8, 7: 9.7, 30: 19.4},
		"Monkey Leap|misses|Left": {2: 9.2, 3: 11.7, 31: 10.1},
		"Monkey Leap|misses|Right": {4: 10.2, 5: 9.8, 7: 9.7, 36: 12.2, 38: 11.4, 39: 13.4},
		# Air Swing: real in a match. A path was drawn, looked at on 1 January 2027 and
		# left: it was not plainly better.
		"Air Swing|lands|Right": {2: 22.9},
		"Air Swing|misses|Right": {2: 23.4},
		"Mountain Fall|lands|Left": {4: 9.6},
		"Mountain Fall|lands|Right": {33: 10.4},
		"Mountain Fall|misses|Left": {4: 9.6},
		"Tumbling Swing|lands|Right": {16: 12.7},
		"Air Smash|lands|Right": {18: 9.5},
		"Stone Rhythm|lands|Right": {27: 9.3},
		"Root and Branch|lands|Left": {8: 17.5},
		"Root and Branch|misses|Left": {8: 17.5},
		"Felled Tree|lands|Right": {39: 14.4, 40: 10.4},
		"Felled Tree|misses|Left": {42: 9.5},
		"Stub|lands|Right": {15: 13.1, 25: 11.4},
		"Stub|misses|Right": {15: 13.1, 25: 11.4}}
