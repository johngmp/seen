class_name LightGate
extends Node
## A light turned down to nothing (lightning between flashes, a lamp that's off, a blackout) still
## renders its shadow map whenever anything moves in its reach. Once a shadowed light has been dark
## for half a second its shadow is switched off; it comes back the moment the light does. (Not at
## once: a flickering lamp would re-render its shadow on every flicker.)

const HOLD := 0.5

var _lights: Array[Light3D] = []
var _dark := {}   # light -> seconds dark


func collect(root: Node) -> int:
	for l in root.find_children("*", "Light3D", true, false):
		var L := l as Light3D
		if L.shadow_enabled and not (L is DirectionalLight3D):
			_lights.append(L)
	return _lights.size()


func _process(delta: float) -> void:
	for L in _lights:
		if not is_instance_valid(L):
			continue
		var off := L.light_energy < 0.003 or not L.is_visible_in_tree()
		if off:
			var t: float = _dark.get(L, 0.0) + delta
			_dark[L] = t
			if t >= HOLD and L.shadow_enabled:
				L.shadow_enabled = false
				L.set_meta("gated", true)
		else:
			_dark.erase(L)
			if not L.shadow_enabled and L.has_meta("gated"):
				L.shadow_enabled = true
				L.remove_meta("gated")
