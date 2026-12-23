extends Node2D
## Affichage d'un bâtiment (colonie ou combat) à partir des images pré-rendues.

var b = null              # Dictionary (colonie) ou Battle.BB (combat)
var enemy := false
var battle = null
var ghost := false
var ghost_ok := true
var selected := false
var base: Sprite2D
var head: Sprite2D
var seg_x: Sprite2D
var seg_y: Sprite2D
var scaf: Sprite2D
var overlay: Node2D
var bubble: Sprite2D
var drone: Sprite2D
var key := ""
var tsec := 0.0
var last_hp := -1.0
var last_hit := 0
var last_anim := true
var last_sel := false
var anim_f := -1
var animated := false

class Overlay extends Node2D:
	var host
	func _draw() -> void:
		host._draw_overlay(self)

func _init(p_b, p_enemy := false, p_battle = null) -> void:
	b = p_b
	enemy = p_enemy
	battle = p_battle
	base = Sprite2D.new()
	add_child(base)
	head = Sprite2D.new()
	add_child(head)
	seg_x = Sprite2D.new()
	add_child(seg_x)
	seg_y = Sprite2D.new()
	add_child(seg_y)
	scaf = Sprite2D.new()
	add_child(scaf)
	overlay = Overlay.new()
	overlay.host = self
	overlay.z_index = 50
	add_child(overlay)
	refresh()

func _t() -> String:
	return b.t if b is Dictionary else b.t

func _l() -> int:
	return int(b.l)

func _s() -> int:
	return D.B[_t()].s

func wall_at(x: int, y: int) -> bool:
	if battle:
		return battle.wall_at(x, y)
	return G.home_wall_at(x, y)

func place_at(x: int, y: int) -> void:
	var s := _s()
	position = D.iso(x + s / 2.0, y + s / 2.0)

func refresh() -> void:
	var t := _t()
	var l := maxi(1, _l())
	var s := _s()
	place_at(int(b.x), int(b.y))
	var dead: bool = battle != null and b.dead
	var building: bool = not enemy and b is Dictionary and b.busy != null
	var k := "%s|%d|%s|%s|%s" % [t, D.tier_of(l), dead, building, _l() == 0]
	if t == "wall" and not dead:
		k += "|%s%s" % [wall_at(int(b.x) + 1, int(b.y)), wall_at(int(b.x), int(b.y) + 1)]
	if k == key:
		return
	key = k
	head.visible = false
	seg_x.visible = false
	seg_y.visible = false
	scaf.visible = false
	base.modulate = Color.WHITE
	animated = false
	if dead:
		Art.apply(base, "b/rubble%d" % mini(s, 4) if not b.trap else "")
		base.visible = not b.trap
		return
	if t == "rock":
		Art.apply(base, "b/rock")
	elif t == "wall":
		var tn := "b/wall_%s%d" % ["e" if enemy else "p", D.tier_of(l)]
		Art.apply(base, tn + "_post")
		if wall_at(int(b.x) + 1, int(b.y)):
			Art.apply(seg_x, tn + "_x")
			seg_x.visible = true
		if wall_at(int(b.x), int(b.y) + 1):
			Art.apply(seg_y, tn + "_y")
			seg_y.visible = true
		# les segments partent du poteau et passent derrière le poteau voisin
		seg_x.z_index = 0
		seg_y.z_index = 0
	else:
		Art.apply(base, Art.bname(t, l, enemy))
		if t == "laser" or t == "cannon":
			head.visible = true
			_update_head()
	animated = not building and _l() > 0 and Art.anim_name(t, l, enemy, 0) != ""
	anim_f = -1
	if _l() == 0:
		base.modulate = Color(1, 1, 1, .35)
	if building and s >= 2:
		Art.apply(scaf, "b/scaf%d" % mini(s, 4))
		scaf.visible = true

func _update_head() -> void:
	var ang: float = b.ang if battle else (-PI * .25 + sin(tsec * .4 + b.id) * .9)
	var n := Art.head_name(_t(), maxi(1, _l()), enemy, ang)
	if head.texture != Art.tex(n):
		Art.apply(head, n)

func _animate() -> void:
	if not animated or ghost:
		return
	var f := int(tsec * 7.0 + _phase()) % 6
	if f != anim_f:
		anim_f = f
		var n := Art.anim_name(_t(), maxi(1, _l()), enemy, f)
		if n != "":
			base.texture = Art.tex(n)

func _phase() -> float:
	return float(int(b.x) * 7 + int(b.y) * 3)

func _process(dt: float) -> void:
	tsec += dt
	if battle:
		var dead: bool = b.dead
		if dead and not key.contains("|true|"):
			key = ""
			refresh()
		visible = not b.hidden
		if not dead:
			_animate()
			if head.visible:
				_update_head()
			var hl: int = 1 if b.hit > 0 else (2 if b.frz > 0 else 0)
			if hl != int(last_hit):
				last_hit = hl
				base.modulate = [Color.WHITE, Color(1.8, 1.8, 1.8), Color(.55, .8, 1.35)][hl]
				head.modulate = base.modulate
		if b.hp != last_hp:
			last_hp = b.hp
			overlay.queue_redraw()
		return
	if head.visible:
		_update_head()
	_animate()
	if ghost:
		var c := Color(.6, 1, .7, .8) if ghost_ok else Color(1, .45, .45, .8)
		base.modulate = c
		head.modulate = c
	var anim: bool = b.busy != null or (D.B[_t()].has("prod") and b.store >= 1)
	if anim or anim != last_anim:
		overlay.queue_redraw()
	last_anim = anim
	if ghost or selected != last_sel:
		last_sel = selected
		queue_redraw()

func _draw() -> void:
	# empreinte au sol (sélection / fantôme de placement)
	if not (selected or ghost):
		return
	var s := _s()
	var h := s / 2.0
	var pts := PackedVector2Array([D.iso(-h, -h), D.iso(h, -h), D.iso(h, h), D.iso(-h, h)])
	var col := Color(.4, 1, .6) if (ghost_ok or not ghost) else Color(1, .35, .35)
	if selected and not ghost:
		col = Color(1, .95, .5)
	draw_colored_polygon(pts, Color(col, .22))
	pts.append(pts[0])
	draw_polyline(pts, Color(col, .9), 4)

func _bar(c: CanvasItem, y: float, w: float, f: float, col: Color) -> void:
	c.draw_rect(Rect2(-w / 2 - 3, y - 3, w + 6, 16), Color(0, 0, 0, .7))
	c.draw_rect(Rect2(-w / 2, y, w * clampf(f, 0, 1), 10), col)

func _draw_overlay(c: CanvasItem) -> void:
	var t := _t()
	var top := -Art.anchor(base_name()).y + 10
	if battle:
		if not b.dead and b.hp < b.mhp:
			_bar(c, top - 20, 60 + _s() * 14, b.hp / b.mhp, Color("#ff5a4a") if enemy else Color("#5aff8a"))
		return
	if b.busy != null:
		var rem: float = float(b.busy.end) - G.now()
		var f: float = 1.0 - rem / maxf(1.0, float(b.busy.dur))
		_bar(c, top - 26, 120, f, Color("#ffc83a"))
		var txt := D.fmt_t(rem)
		var font := ThemeDB.fallback_font
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		c.draw_string_outline(font, Vector2(-w / 2, top - 34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 7, Color(0, 0, 0, .8))
		c.draw_string(font, Vector2(-w / 2, top - 34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
		# drone bâtisseur en vol stationnaire
		var dp := Vector2(sin(tsec * 1.7) * 40, top - 70 + sin(tsec * 3.1) * 8)
		var dt := Art.tex("u/drone")
		if dt:
			c.draw_texture(dt, dp - Art.anchor("u/drone"))
			if fmod(tsec, .5) < .25:
				c.draw_line(dp + Vector2(0, 10), Vector2(randf_range(-30, 30), top + 60), Color(1, .85, .3, .8), 3)
	var d: Dictionary = D.B[t]
	if d.has("prod") and b.l > 0 and b.busy == null and b.store >= maxf(D.prod_cap(b.l) * .08, 15):
		var it := Art.tex("ui/ic_" + d.prod)
		if it:
			var bob := sin(tsec * 3 + b.id) * 6
			var p := Vector2(0, top - 40 + bob)
			c.draw_circle(p, 34, Color(0, 0, 0, .45))
			c.draw_circle(p, 30, Color(1, 1, 1, .92))
			var sz := it.get_size() * .42
			c.draw_texture_rect(it, Rect2(p - sz / 2, sz), false)

func base_name() -> String:
	var t := _t()
	if t == "rock":
		return "b/rock"
	if t == "wall":
		return "b/wall_%s%d_post" % ["e" if enemy else "p", D.tier_of(_l())]
	return Art.bname(t, maxi(1, _l()), enemy)
