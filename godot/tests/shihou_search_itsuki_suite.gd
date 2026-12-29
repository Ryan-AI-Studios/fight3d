# Shihou's combo search against Itsuki, without Energy. See shihou_search.gd.
extends "res://tests/shihou_search.gd"


func run(t: Check) -> void:
	_other = "itsuki"
	_energy = false
	super(t)
