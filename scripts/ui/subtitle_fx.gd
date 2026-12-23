class_name SubtitleFX
extends RichTextEffect
## Animated subtitles (no voices: the words carry the delivery). Each character fades and rises
## into place as the line types out.
##
##   [reveal speed=48 order=0 drift=6]text[/reveal]
##
## speed: characters per second. order 0 types left to right; order 1 surfaces the letters out of
## sequence, the way a thought half-forms (used for him). drift: how far (px) a letter rises.
## `jit` adds a faint, constant tremor (fear in Nora's voice, wrongness in his).

var bbcode := "reveal"

## Seconds since the current line began. The HUD sets it every frame; the label's own
## elapsed_time can't be used because it never resets between lines.
static var t := 0.0


func _process_custom_fx(fx: CharFXTransform) -> bool:
	var speed: float = fx.env.get("speed", 48.0)
	var order: int = int(fx.env.get("order", 0))
	var drift: float = fx.env.get("drift", 6.0)
	var jit: float = fx.env.get("jit", 0.0)
	var jolt: float = fx.env.get("jolt", 0.0)
	var i := float(fx.relative_index)
	if order == 1:
		# Out of order, but still roughly forward: each letter lands within a window around its
		# place in the line.
		var h := fmod(sin(i * 12.9898 + 4.1) * 43758.5453, 1.0)
		i = i + (absf(h) - 0.5) * 14.0
	var a := clampf((t * speed - i) / 4.0, 0.0, 1.0)
	var e := 1.0 - (1.0 - a) * (1.0 - a) # ease out
	fx.color.a *= e
	fx.offset.y += (1.0 - e) * drift
	if jolt > 0.0:
		# A shout: the line lands with a shake that settles in half a second.
		var k2 := float(fx.relative_index)
		var d := maxf(0.0, 1.0 - t * 2.2)
		fx.offset += Vector2(sin(t * 70.0 + k2 * 2.1), cos(t * 61.0 + k2 * 1.3)) * jolt * d
	if jit > 0.0:
		var k := float(fx.relative_index)
		fx.offset += Vector2(sin(fx.elapsed_time * 23.0 + k * 1.7), cos(fx.elapsed_time * 19.0 + k * 2.3)) * jit
	return true
