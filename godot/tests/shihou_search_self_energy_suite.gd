# Shihou's combo search against himself, with Energy. See shihou_search.gd.
extends "res://tests/shihou_search.gd"


func run(t: Check) -> void:
	search(t, "shihou", true)
