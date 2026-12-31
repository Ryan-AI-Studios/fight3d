# The fields of combat.json and the values no fight could be played with.
extends RefCounted

const WHOLE: Array[String] = [
	"travel_plain", "travel_toward", "travel_away", "travel_down", "travel_up", "travel_run",
	"travel_air", "attack_turn_rate", "follow_window", "low_profile_from", "up_off_ground_from",
	"up_height", "freeze_light", "freeze_heavy", "heavy_damage", "freeze_block", "stagger_push",
	"block_push", "far_push", "run_past_gap", "push_ticks", "far_push_ticks", "run_past_ticks", "launch_drift_ticks", "heavy_push_ticks",
	"chase_speed", "chase_margin",
	"counter_damage_percent", "counter_bonus_ticks", "combo_hit_limit", "combo_damage_limit",
	"launch_speed", "gravity", "air_hit_speed", "air_hit_speed_step", "air_hit_gravity",
	"air_drift_speed", "launch_drift", "launch_drift_ticks", "heavy_push", "heavy_push_ticks",
	"body_low", "body_high", "body_high_launcher", "low_clear_height", "fall_ticks",
	"lie_ticks", "roll_ticks", "roll_distance", "rise_ticks", "spring_ticks", "spring_press_ticks", "air_attack_land_ticks",
	"throw_start", "throw_live", "throw_rest", "throw_reach", "throw_width", "throw_damage",
	"throw_escape_ticks", "throw_apart", "throw_recover_ticks", "throw_broke_ticks",
	"throw_safe_ticks", "deflect_first", "deflect_last", "deflect_rest", "deflect_stagger",
	"deflect_answer_ticks", "freeze_deflect", "round_open_ticks", "round_close_ticks",
	"rounds_to_win",
	"endless", "endless_refill_ticks",
	"energy_segment", "energy_segments", "energy_start", "energy_hit", "energy_hurt",
	"energy_deflect", "energy_chip_percent", "beam_lock_ticks", "combo_damage_limit_energy",
	"final_offer_ticks", "final_reach", "final_down_ticks", "final_skip_ticks",
	"close_range", "close_push",
]
## Used as a divisor or as the length of an action, so never zero.
const AT_LEAST_ONE: Array[String] = [
	"push_ticks", "far_push_ticks", "run_past_ticks", "combo_hit_limit", "gravity", "air_hit_gravity",
	"fall_ticks",
	"lie_ticks", "roll_ticks", "rise_ticks", "spring_ticks", "air_attack_land_ticks",
	"throw_start", "throw_live", "throw_recover_ticks", "throw_broke_ticks", "deflect_first",
	"deflect_stagger", "energy_segment", "energy_segments", "round_open_ticks", "round_close_ticks", "rounds_to_win",
	"final_offer_ticks",
]


static func schema() -> Dictionary:
	var result: Dictionary = {"combo_percent": TYPE_ARRAY}
	for field: String in WHOLE:
		result[field] = TYPE_INT
	return result


static func check(combat: Dictionary) -> String:
	for field: String in WHOLE:
		var least: int = 1 if AT_LEAST_ONE.has(field) else 0
		if int(combat[field]) < least:
			return "combat: %s must be at least %d" % [field, least]
	if int(combat.deflect_last) < int(combat.deflect_first):
		return "combat: deflect_last must not come before deflect_first"
	var percent: Array = combat.combo_percent
	if percent.size() != int(combat.combo_hit_limit):
		return "combat: combo_percent needs one entry per hit of a combo"
	for value: Variant in percent:
		if typeof(value) != TYPE_INT or int(value) < 0:
			return "combat: combo_percent must hold whole numbers, none negative"
	return ""
