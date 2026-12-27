# The plain first arena: a round floor with a low solid rim, sky and light.
extends Node3D

const Shapes := preload("res://view/shapes.gd")

const RIM_POSTS: int = 72


func build(radius: float) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.07, 0.08, 0.11)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.6, 0.65, 0.75)
	environment.ambient_light_energy = 0.5
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	Shapes.cylinder(self, radius, 0.1, Shapes.material(Color(0.32, 0.34, 0.38)),
			Vector3(0.0, -0.05, 0.0))
	# Rings and posts give the eye something to judge movement and turning by.
	for ring: float in [0.33, 0.66]:
		var torus := TorusMesh.new()
		torus.inner_radius = radius * ring - 0.02
		torus.outer_radius = radius * ring + 0.02
		Shapes.add(self, torus, Shapes.material(Color(0.42, 0.45, 0.5)), Vector3(0.0, -0.005, 0.0))
	for i: int in RIM_POSTS:
		var angle: float = TAU * float(i) / float(RIM_POSTS)
		var tall: float = 0.7 if i % 9 == 0 else 0.3
		var post: MeshInstance3D = Shapes.box(self, Vector3(0.15, tall, radius * TAU / RIM_POSTS * 0.8),
				Shapes.material(Color(0.55, 0.45, 0.32) if i % 9 == 0 else Color(0.4, 0.4, 0.45)),
				Vector3(cos(angle) * (radius + 0.08), tall * 0.5, sin(angle) * (radius + 0.08)))
		post.rotation.y = -angle
