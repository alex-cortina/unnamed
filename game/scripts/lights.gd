class_name Lights
extends RefCounted
## Point lights that behave like the sketch's THREE.PointLight(color, intensity, distance, decay 2).
## Godot's omni light uses the same windowed inverse-square falloff; its energy is
## multiplied by PI internally, so the sketch's intensity maps to intensity / PI.


## Every point light made here (main.gd clears it on a scene reload).
static var all: Array[OmniLight3D] = []


static func energy(three_intensity: float) -> float:
	return three_intensity / PI


static func omni(hex: int, three_intensity: float, distance: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Mats.srgb(hex)
	l.light_energy = energy(three_intensity)
	l.omni_range = distance
	l.omni_attenuation = 2.0
	l.light_specular = 0.0
	l.shadow_enabled = false
	all.append(l)
	return l

