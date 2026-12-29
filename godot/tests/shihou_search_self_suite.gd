# Shihou's combo search against himself, without Energy. See shihou_search.gd.
extends "res://tests/shihou_search.gd"


func run(t: Check) -> void:
	_other = "shihou"
	_energy = false
	super(t)
