extends RefCounted
## A skin describes materials, silhouette, hat and expression independently of a peer or body collision.

const MeshKit := preload("res://scripts/player/MoverMesh.gd")
const RUBBER := "#382d29"
const SOLE := "#292826"
const EYE_WHITE := "#fff1ce"
const DETAIL := "#e8dcb9"
const IDs: Array[StringName] = [&"baton", &"keks", &"night_shift", &"foreman", &"parade"]
const SKINS := {
	&"baton": {
		"jacket": "#208274", "stitch": "#195254", "pants": "#284951", "cap": "#d99b42",
		"skin": "#f0ac75", "shade": "#bf674f", "hair": "#59352b", "glove": "#e9ab4e",
		"width": 0.59, "skull": Vector3(0.52, 0.57, 0.46), "arm": 1.10,
		"hat": &"visor", "face": &"moustache", "name": ["Батон", "Baton"],
	},
	&"keks": {
		"jacket": "#d36c4b", "stitch": "#8f4042", "pants": "#40536b", "cap": "#7d4760",
		"skin": "#c88961", "shade": "#a75b4b", "hair": "#643d36", "glove": "#eaad54",
		"width": 0.83, "skull": Vector3(0.45, 0.45, 0.40), "arm": 1.0,
		"hat": &"beanie", "face": &"grin", "name": ["Кекс", "Keks"],
	},
	&"night_shift": {
		"jacket": "#527470", "stitch": "#364f53", "pants": "#4c5352", "cap": "#465561",
		"skin": "#d2a27e", "shade": "#a66b62", "hair": "#62524b", "glove": "#c79855",
		"width": 0.64, "skull": Vector3(0.53, 0.55, 0.44), "arm": 1.05,
		"hat": &"beanie", "face": &"tired", "name": ["Ночная смена", "Night Shift"],
	},
	&"foreman": {
		"jacket": "#425c82", "stitch": "#2d415a", "pants": "#353e57", "cap": "#373953",
		"skin": "#e5a984", "shade": "#b77464", "hair": "#463034", "glove": "#d7a142",
		"width": 0.71, "skull": Vector3(0.57, 0.52, 0.45), "arm": 1.01,
		"hat": &"visor", "face": &"severe", "name": ["Прораб", "Foreman"],
	},
	&"parade": {
		"jacket": "#e1a544", "stitch": "#ac603f", "pants": "#3e7472", "cap": "#ae5b48",
		"skin": "#c6865a", "shade": "#a95142", "hair": "#57413e", "glove": "#f0c666",
		"width": 0.70, "skull": Vector3(0.54, 0.49, 0.44), "arm": 0.99,
		"hat": &"parade", "face": &"grin", "name": ["Парадный", "Parade"],
	},
}


static func resolve(requested: StringName, slot: int) -> StringName:
	if SKINS.has(requested):
		return requested
	return &"baton" if slot == 1 else &"keks"


static func profile(id: StringName) -> Dictionary:
	return SKINS[resolve(id, 1)].duplicate(true)


static func torso(style: Dictionary) -> Array:
	var width: float = style.width
	var parts := [
		MeshKit.part(&"ball", Vector3(0, 1.071, 0.022), Vector3(width, 0.66, 0.47), style.jacket),
		MeshKit.part(&"ball", Vector3(0, 0.863, 0.012), Vector3(width * 0.82, 0.39, 0.40), style.pants),
		MeshKit.part(&"box", Vector3(0, 1.028, -0.216), Vector3(width * 0.52, 0.29, 0.034), style.pants),
		MeshKit.part(&"box", Vector3(0, 1.034, -0.239), Vector3(width * 0.34, 0.115, 0.019), style.stitch),
		MeshKit.part(&"box", Vector3(0, 1.092, -0.250), Vector3(width * 0.35, 0.016, 0.016), DETAIL),
		MeshKit.part(&"box", Vector3(0, 0.889, -0.199), Vector3(width * 0.76, 0.070, 0.044), style.stitch),
		MeshKit.part(&"band", Vector3(0, 1.397, -0.009), Vector3(0.20, 0.12, 0.19), style.shade),
		MeshKit.part(&"band", Vector3(0, 1.352, -0.009), Vector3(0.26, 0.057, 0.24), style.stitch),
	]
	for side: int in [-1, 1]:
		var shoulder := width * 0.26 * side
		parts.append(MeshKit.part(&"box", Vector3(shoulder, 1.229, -0.166), Vector3(0.059, 0.260, 0.038), style.pants, Vector3(-0.49, 0, side * 0.12)))
		parts.append(MeshKit.part(&"band", Vector3(shoulder * 1.13, 1.145, -0.219), Vector3(0.045, 0.015, 0.045), "#e8bc5c", Vector3(PI / 2.0, 0, 0)))
		parts.append(MeshKit.part(&"box", Vector3(shoulder, 1.255, 0.163), Vector3(0.054, 0.253, 0.032), style.pants, Vector3(0.49, 0, -side * 0.18)))
		parts.append(MeshKit.part(&"box", Vector3(shoulder * 1.11, 0.896, 0.195), Vector3(0.085, 0.105, 0.022), style.stitch))
	parts.append(MeshKit.part(&"box", Vector3(width * 0.31, 1.278, -0.139), Vector3(0.107, 0.057, 0.021), DETAIL, Vector3(-0.41, 0, -0.12)))
	if style.hat == &"parade":
		parts.append(MeshKit.part(&"box", Vector3(0, 1.157, -0.255), Vector3(0.19, 0.041, 0.028), "#ae5b48", Vector3(0, 0, -0.34)))
		parts.append(MeshKit.part(&"ball", Vector3(0.12, 1.219, -0.211), Vector3(0.067, 0.085, 0.037), "#f2cb75"))
	return parts


static func skull(style: Dictionary) -> Array:
	var shape: Vector3 = style.skull
	var width := shape.x
	var front := -shape.z * 0.49
	var overhang := -shape.z * 0.51
	var parts := [
		MeshKit.part(&"ball", Vector3(0, 0.026, 0.011), shape, style.skin),
		MeshKit.part(&"ball", Vector3(0, -0.119, -0.074), Vector3(width * 0.77, shape.y * 0.45, 0.32), style.skin),
		MeshKit.part(&"ball", Vector3(-0.013, -0.043, overhang - 0.033), Vector3(width * 0.33, 0.116, 0.185), style.shade),
		MeshKit.part(&"ball", Vector3(-0.019, -0.034, overhang - 0.066), Vector3(width * 0.27, 0.092, 0.147), style.skin),
	]
	for side: int in [-1, 1]:
		parts.append(MeshKit.part(&"ball", Vector3(side * width * 0.485, -0.012, 0.013), Vector3(0.123, 0.16, 0.12), style.skin, Vector3(0, 0, side * 0.27)))
		parts.append(MeshKit.part(&"ball", Vector3(side * width * 0.504, -0.009, -0.030), Vector3(0.065, 0.093, 0.035), style.shade))
		parts.append(MeshKit.part(&"ball", Vector3(side * width * 0.292, -0.084, front + 0.011), Vector3(width * 0.28, 0.104, 0.065), style.shade))
		if style.face == &"tired":
			parts.append(MeshKit.part(&"ball", Vector3(side * width * 0.251, 0.012, front - 0.005), Vector3(width * 0.39, 0.093, 0.032), "#936e70"))
		if style.face == &"moustache":
			parts.append(MeshKit.part(&"ball", Vector3(side * 0.082, -0.106, overhang - 0.034), Vector3(0.185, 0.074, 0.063), style.hair, Vector3(0, 0, side * 0.28)))
	var crown := shape.y * 0.45
	match style.hat:
		&"beanie":
			parts.append(MeshKit.part(&"ball", Vector3(0.018, crown + 0.032, 0.018), Vector3(width * 1.16, 0.23, shape.z * 1.10), style.cap, Vector3(0, 0, 0.14)))
			parts.append(MeshKit.part(&"band", Vector3(0, crown - 0.021, 0.012), Vector3(width * 1.17, 0.086, shape.z * 1.10), style.cap))
			parts.append(MeshKit.part(&"ball", Vector3(0.058, crown + 0.157, 0.030), Vector3(0.15, 0.135, 0.135), style.stitch))
		&"parade":
			parts.append(MeshKit.part(&"band", Vector3(0, crown + 0.015, 0), Vector3(width * 1.22, 0.089, shape.z * 1.14), style.stitch))
			parts.append(MeshKit.part(&"cone", Vector3(0.063, crown + 0.150, 0), Vector3(width * 1.05, 0.265, shape.z * 1.0), style.cap, Vector3(0, 0, -0.25)))
			parts.append(MeshKit.part(&"ball", Vector3(0.099, crown + 0.291, 0.0), Vector3(0.13, 0.14, 0.13), DETAIL))
			parts.append(MeshKit.part(&"ball", Vector3(0, crown - 0.009, overhang - 0.046), Vector3(width * 1.03, 0.049, 0.16), "#74473d"))
		_:
			parts.append(MeshKit.part(&"ball", Vector3(0, crown + 0.017, 0.027), Vector3(width * 1.21, 0.205, shape.z * 1.15), style.cap))
			parts.append(MeshKit.part(&"band", Vector3(0, crown - 0.025, 0.018), Vector3(width * 1.13, 0.063, shape.z * 1.10), style.cap))
			parts.append(MeshKit.part(&"ball", Vector3(0, crown - 0.030, overhang - 0.036), Vector3(width * 1.04, 0.065, 0.23), style.cap, Vector3(-0.16, 0, 0)))
			parts.append(MeshKit.part(&"band", Vector3(0, crown + 0.040, overhang + 0.011), Vector3(0.075, 0.019, 0.075), DETAIL, Vector3(PI / 2.0, 0, 0)))
	return parts


static func leg(style: Dictionary, side: int) -> Array:
	var width: float = 0.239 if style.width > 0.77 else 0.208
	return [
		MeshKit.part(&"ball", Vector3(side * 0.013, -0.204, -0.001), Vector3(width, 0.52, 0.257), style.pants),
		MeshKit.part(&"box", Vector3(side * 0.013, -0.273, -0.106), Vector3(width * 0.81, 0.128, 0.045), style.stitch),
		MeshKit.part(&"band", Vector3(side * 0.012, -0.304, -0.007), Vector3(width * 0.86, 0.039, 0.23), style.pants),
	]


static func boot(style: Dictionary) -> Array:
	return [
		MeshKit.part(&"ball", Vector3(0, -0.168, 0), Vector3(0.189, 0.364, 0.218), style.pants),
		MeshKit.part(&"band", Vector3(0, -0.272, 0.007), Vector3(0.213, 0.104, 0.235), RUBBER),
		MeshKit.part(&"ball", Vector3(0, -0.337, -0.069), Vector3(0.256, 0.164, 0.362), RUBBER),
		MeshKit.part(&"ball", Vector3(0, -0.380, -0.081), Vector3(0.273, 0.087, 0.389), SOLE),
		MeshKit.part(&"box", Vector3(0, -0.285, -0.113), Vector3(0.118, 0.018, 0.027), "#b09371", Vector3(-0.29, 0, -0.15)),
		MeshKit.part(&"box", Vector3(0, -0.301, -0.160), Vector3(0.123, 0.017, 0.022), "#b09371", Vector3(-0.29, 0, 0.16)),
	]


static func eye(style: Dictionary, side: int) -> Array:
	var width: float = style.skull.x
	var scale_y := 0.079 if style.face == &"tired" else 0.117 + 0.015 * side
	return [
		MeshKit.part(&"ball", Vector3.ZERO, Vector3(width * 0.346, scale_y, 0.073), EYE_WHITE),
		MeshKit.part(&"ball", Vector3(0.012 * side, 0.002, -0.031), Vector3(0.056, 0.067, 0.026), "#382e32"),
		MeshKit.part(&"ball", Vector3(0.013 * side - 0.008, 0.018, -0.044), Vector3(0.016, 0.020, 0.010), "#fff6dc"),
	]


static func eyebrow(style: Dictionary) -> Array:
	var oversized: bool = style.face == &"severe"
	return [
		MeshKit.part(&"ball", Vector3.ZERO, Vector3(0.219 if oversized else 0.143,
			0.071 if oversized else 0.033, 0.055), style.hair),
	]


static func mouth(style: Dictionary, surprise: bool) -> Array:
	if surprise:
		return [
			MeshKit.part(&"ball", Vector3.ZERO, Vector3(0.133, 0.157, 0.041), "#633b39"),
			MeshKit.part(&"ball", Vector3(0.017, -0.027, -0.022), Vector3(0.064, 0.045, 0.018), "#d18579"),
		]
	var flattened: bool = style.face == &"tired" or style.face == &"severe"
	var grin := [
		MeshKit.part(&"ball", Vector3.ZERO, Vector3(0.171, 0.038 if flattened else 0.090, 0.040), "#633b39", Vector3(0, 0, -0.10)),
	]
	if style.face == &"grin":
		grin.append(MeshKit.part(&"box", Vector3(0.021, 0.017, -0.021), Vector3(0.059, 0.038, 0.018), EYE_WHITE))
	return grin


static func sleeve(style: Dictionary, upper: bool) -> Array:
	var radius := 0.195 if upper else 0.156
	return [
		MeshKit.part(&"ball", Vector3.ZERO, Vector3(radius, 1.12, radius), style.jacket),
		MeshKit.part(&"band", Vector3(0, 0.316, 0), Vector3(radius * 0.85, 0.147, radius * 0.88), style.stitch),
		MeshKit.part(&"band", Vector3(0, 0.350, 0), Vector3(radius * 0.81, 0.027, radius * 0.85), DETAIL),
	]


static func glove(style: Dictionary, side: int) -> Array:
	return [
		MeshKit.part(&"ball", Vector3(0, 0, -0.023), Vector3(0.155, 0.144, 0.196), style.glove),
		MeshKit.part(&"ball", Vector3(side * -0.063, 0.015, -0.047), Vector3(0.079, 0.075, 0.110), style.glove, Vector3(0, -side * 0.48, 0)),
		MeshKit.part(&"ball", Vector3(0.003, -0.038, -0.059), Vector3(0.104, 0.073, 0.115), style.stitch),
		MeshKit.part(&"box", Vector3(0, 0.063, -0.032), Vector3(0.090, 0.016, 0.047), DETAIL),
	]
