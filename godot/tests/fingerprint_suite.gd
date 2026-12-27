# Mixes a few thousand fx results into one number that every system must match.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const Check := preload("res://tests/check.gd")

const EXPECTED: int = 127401681
const ROUNDS: int = 4000

var _seed: int = 20261227
var _hash: int = 2166136261


func run(t: Check) -> void:
	for i: int in ROUNDS:
		var x: int = _next(2000001) - 1000000
		var z: int = _next(2000001) - 1000000
		var angle: int = _next(100000) - 50000
		var divisor: int = _next(2001) - 1000
		_mix(Fx.div_round(x, divisor))
		_mix(Fx.isqrt(x * x + z * z))
		_mix(Fx.sine(angle))
		_mix(Fx.cosine(angle))
		_mix(Fx.angle_of(x, z))
		_mix(Fx.angle_diff(angle, divisor))
		_mix(Fx.approach(x, z, absi(divisor)))
		var turned: Array[int] = Fx.rotate(x, z, angle)
		_mix(turned[0])
		_mix(turned[1])
	print("Fx fingerprint: %d" % _hash)
	t.equal(_hash, EXPECTED, "fx fingerprint")


# A private generator, so the inputs never depend on engine randomness.
func _next(below: int) -> int:
	_seed = (_seed * 1103515245 + 12345) & 0x7FFFFFFF
	return (_seed >> 8) % below


# FNV-1a over both 32-bit halves; every product stays well inside 64 bits.
func _mix(value: int) -> void:
	for half: int in [value & 0xFFFFFFFF, (value >> 32) & 0xFFFFFFFF]:
		_hash = ((_hash ^ half) * 16777619) & 0xFFFFFFFF
