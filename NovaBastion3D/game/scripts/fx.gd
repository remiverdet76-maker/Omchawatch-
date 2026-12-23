extends Node2D
## Effets visuels (lasers, projectiles, explosions, particules, textes flottants).
## Deux calques : additif (lumières) et normal (fumée, textes).

var add_layer: Node2D
var items := []        # effets lumineux (dessinés en mode additif)
var parts := []        # particules lumineuses
var smoke := []        # fumée (normal)
var texts := []
var shake_amt := 0.0
var font: Font
var battle = null
var glow_tex: Texture2D

class AddLayer extends Node2D:
	var host
	func _draw() -> void:
		host._draw_add(self)

func _ready() -> void:
	font = ThemeDB.fallback_font
	add_layer = AddLayer.new()
	add_layer.host = self
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_layer.material = m
	add_layer.z_index = 1
	add_child(add_layer)

# ------------------------------------------------------------------ API
func beam(a: Vector2, b: Vector2, col: Color, w: float, life: float) -> void:
	items.append({"k": "beam", "a": a, "b": b, "col": col, "w": w, "t": 0.0, "life": life})

func orb(a: Vector2, b: Vector2, arc: float, col: Color, life: float) -> void:
	items.append({"k": "orb", "a": a, "b": b, "arc": arc, "col": col, "t": 0.0, "life": life})

func ring(p: Vector2, r0: float, r1: float, col: Color, life: float) -> void:
	items.append({"k": "ring", "p": p, "r0": r0, "r1": r1, "col": col, "t": 0.0, "life": life})

func bolt(pts: PackedVector2Array, col: Color, life: float) -> void:
	items.append({"k": "bolt", "pts": pts, "col": col, "t": 0.0, "life": life, "seed": randi()})

func strike_mark(p: Vector2, r: float, delay: float) -> void:
	items.append({"k": "strike", "p": p, "r": r, "t": 0.0, "del": delay, "life": delay + .6})

## Zone de sort persistante (rayon en cases).
func zone(p: Vector2, r: float, col: Color, life: float) -> void:
	items.append({"k": "zone", "p": p, "r": r * D.HW * 1.42, "col": col, "t": 0.0, "life": life})

## Éclairage dynamique (halo additif qui illumine les alentours).
func light(p: Vector2, r: float, col: Color, life: float) -> void:
	items.append({"k": "light", "p": p, "r": r, "col": col, "t": 0.0, "life": life})

func flash(p: Vector2, r: float, col: Color, life := .25) -> void:
	items.append({"k": "flash", "p": p, "r": r, "col": col, "t": 0.0, "life": life})

func burst(p: Vector2, col: Color, n := 16, sp := 180.0) -> void:
	for i in n:
		var a := randf() * TAU
		var v := sp * (.3 + randf())
		parts.append({"p": p, "v": Vector2(cos(a) * v, sin(a) * v * .6 - 80), "g": 240.0, "t": 0.0,
			"life": .5 + randf() * .5, "s": 3.0 + randf() * 5.0, "col": col})

func puff(p: Vector2, n := 6, s := 20.0) -> void:
	for i in n:
		smoke.append({"p": p + Vector2(randf_range(-20, 20), randf_range(-10, 10)), "v": Vector2(randf_range(-15, 15), -30 - randf() * 40),
			"t": 0.0, "life": 1.0 + randf() * 1.2, "s": s * (.6 + randf() * .8)})

func trail(p: Vector2) -> void:
	if randf() < .7:
		smoke.append({"p": p, "v": Vector2(0, -12), "t": 0.0, "life": .5, "s": 6.0, "light": true})

func boom(p: Vector2, s := 1.0) -> void:
	flash(p, 70 * s, Color("#ffd28a"), .3)
	ring(p, 10, 110 * s, Color("#ffb04a"), .35)
	burst(p, Color("#ffb04a"), int(18 * s) + 6, 240 * s)
	burst(p, Color("#ff5a2a"), int(10 * s) + 4, 160 * s)
	puff(p, int(5 * s) + 3, 26 * s)
	if s >= 1:
		shake(6 * s)

func shake(a: float) -> void:
	shake_amt = maxf(shake_amt, a)

func text(p: Vector2, s: String, col: Color) -> void:
	texts.append({"p": p, "s": s, "col": col, "t": 0.0, "life": 1.4})

func clear() -> void:
	items.clear()
	parts.clear()
	smoke.clear()
	texts.clear()

# ------------------------------------------------------------------ boucle
func _process(dt: float) -> void:
	for e in items:
		e.t += dt
	items = items.filter(func(e): return e.t < e.life)
	for q in parts:
		q.t += dt
		q.v.y += q.g * dt
		q.p += q.v * dt
	parts = parts.filter(func(q): return q.t < q.life)
	for q in smoke:
		q.t += dt
		q.p += q.v * dt
	smoke = smoke.filter(func(q): return q.t < q.life)
	for q in texts:
		q.t += dt
	texts = texts.filter(func(q): return q.t < q.life)
	shake_amt = maxf(0, shake_amt - dt * 40)
	queue_redraw()
	add_layer.queue_redraw()

func _draw() -> void:
	for q in smoke:
		var k: float = q.t / q.life
		var c := Color(0.85, 0.85, 0.9, .5 * (1 - k)) if q.get("light") else Color(0.16, 0.14, 0.18, .55 * (1 - k))
		draw_circle(q.p, q.s * (1 + k * 1.5), c)
	for q in texts:
		var k: float = q.t / q.life
		var p: Vector2 = q.p - Vector2(0, 60 * k)
		var a := 1.0 - maxf(0, k - .6) / .4
		var w := font.get_string_size(q.s, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_string_outline(font, p - Vector2(w / 2, 0), q.s, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 8, Color(0, 0, 0, a * .8))
		draw_string(font, p - Vector2(w / 2, 0), q.s, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(q.col, a))

func _ellipse(c: CanvasItem, p: Vector2, r: float, col: Color, w: float) -> void:
	c.draw_set_transform(p, 0, Vector2(1, .5))
	c.draw_arc(Vector2.ZERO, r, 0, TAU, 48, col, w / .75)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_add(c: CanvasItem) -> void:
	for e in items:
		var k: float = e.t / e.life
		match e.k:
			"light":
				if glow_tex:
					var a := (1.0 - k) * (1.0 - k) * .7
					var r: float = e.r
					c.draw_set_transform(e.p, 0, Vector2(1, .55))
					c.draw_texture_rect(glow_tex, Rect2(-r, -r, r * 2, r * 2), false, Color(e.col, a))
					c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
					c.draw_texture_rect(glow_tex, Rect2(e.p - Vector2(r, r) * .5, Vector2(r, r)), false, Color(e.col, a * .8))
			"zone":
				var fade := minf(1.0, (e.life - e.t) * 2.0) * minf(1.0, e.t * 4.0)
				var pulse := .5 + .5 * sin(e.t * 6.0)
				c.draw_set_transform(e.p, 0, Vector2(1, .5))
				c.draw_circle(Vector2.ZERO, e.r, Color(e.col, (.10 + .06 * pulse) * fade))
				c.draw_arc(Vector2.ZERO, e.r, 0, TAU, 64, Color(e.col, .8 * fade), 6)
				c.draw_arc(Vector2.ZERO, e.r * (.3 + .7 * fmod(e.t * .8, 1.0)), 0, TAU, 48, Color(e.col, .5 * fade), 4)
				c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			"beam":
				var a := 1.0 - k
				c.draw_line(e.a, e.b, Color(e.col, .35 * a), e.w * 3.2)
				c.draw_line(e.a, e.b, Color(e.col, .9 * a), e.w)
				c.draw_line(e.a, e.b, Color(1, 1, 1, .8 * a), e.w * .35)
				c.draw_circle(e.b, e.w * 2.2, Color(e.col, .6 * a))
			"orb":
				var p: Vector2 = e.a.lerp(e.b, k) - Vector2(0, sin(k * PI) * e.arc)
				c.draw_circle(p, 18, Color(e.col, .3))
				c.draw_circle(p, 9, Color(e.col, .9))
				c.draw_circle(p, 4, Color(1, 1, 1, .9))
			"ring":
				var r: float = lerp(float(e.r0), float(e.r1), 1 - pow(1 - k, 2))
				_ellipse(c, e.p, r, Color(e.col, .8 * (1 - k)), 5)
			"flash":
				var r: float = e.r * (.6 + k * .6)
				c.draw_circle(e.p, r, Color(e.col, .45 * (1 - k)))
				c.draw_circle(e.p, r * .5, Color(1, 1, .9, .6 * (1 - k)))
			"bolt":
				var rr := RandomNumberGenerator.new()
				rr.seed = e.seed + int(e.t * 30)
				var pts: PackedVector2Array = e.pts
				for i in pts.size() - 1:
					var line := PackedVector2Array([pts[i]])
					for s in range(1, 6):
						line.append(pts[i].lerp(pts[i + 1], s / 6.0) + Vector2(rr.randf_range(-14, 14), rr.randf_range(-14, 14)))
					line.append(pts[i + 1])
					c.draw_polyline(line, Color(e.col, .35 * (1 - k)), 12)
					c.draw_polyline(line, Color(1, .95, .8, .95 * (1 - k)), 3.5)
			"strike":
				var t: float = e.t
				if t < e.del:
					var pulse := .5 + .5 * sin(t * 18)
					_ellipse(c, e.p, e.r, Color(1, .3, .2, .5 + .4 * pulse), 4)
					_ellipse(c, e.p, e.r * (1 - t / e.del), Color(1, .5, .3, .8), 3)
				else:
					var kk: float = (t - e.del) / (e.life - e.del)
					var w: float = 60 * (1 - kk)
					c.draw_rect(Rect2(e.p.x - w / 2, e.p.y - 2000, w, 2000), Color(1, .6, .4, .5 * (1 - kk)))
					c.draw_rect(Rect2(e.p.x - w / 6, e.p.y - 2000, w / 3, 2000), Color(1, 1, .9, .8 * (1 - kk)))
	for q in parts:
		var k: float = q.t / q.life
		c.draw_circle(q.p, q.s * (1 - k * .5), Color(q.col, 1 - k))
	if battle:
		for p in battle.proj:
			if p.k != "m":
				continue
			var a: float = p.get("a", 0.0)
			var dv := Vector2(cos(a), sin(a))
			var nv := Vector2(-dv.y, dv.x)
			var pp: Vector2 = p.p
			c.draw_circle(pp - dv * 14, 14, Color(1, .55, .2, .45))
			c.draw_colored_polygon(PackedVector2Array([pp + dv * 16, pp - dv * 10 + nv * 6, pp - dv * 10 - nv * 6]), Color(1, .9, .8))
			c.draw_circle(pp - dv * 12, 6, Color(1, .8, .4, .9))
