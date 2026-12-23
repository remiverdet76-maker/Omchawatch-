extends Node2D
## Affichage d'une troupe en combat (sprites pré-rendus, 8 directions).

var u = null
var sp: Sprite2D
var anim := 0.0
var last_name := ""

func _init(p_u) -> void:
	u = p_u
	sp = Sprite2D.new()
	add_child(sp)
	if u.air:
		z_index = 40
		sp.position.y = -D.UHEIGHT[u.u]
	_update()

func _update() -> void:
	var frames: int = D.UFRAMES[u.u]
	var f := int(anim * 8.0) % frames if u.mv and frames > 1 else 0
	var n := Art.unit_name(u.u, u.dir, f)
	if n != last_name:
		last_name = n
		Art.apply(sp, n)

func _process(dt: float) -> void:
	anim += dt
	position = D.iso(u.x, u.y)
	if u.air:
		sp.position.y = -D.UHEIGHT[u.u] + sin(anim * 2.5 + u.ph) * 6
	_update()
	queue_redraw()

func _draw() -> void:
	var r := 22.0 if u.u != "cruiser" else 60.0
	if u.u == "titan":
		r = 34.0
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
	draw_circle(Vector2.ZERO, r, Color(0, 0, 0, .28 if u.air else .35))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if u.hp < u.mhp:
		var top := sp.position.y - Art.anchor(last_name).y - 14
		var w := 44.0 if u.u != "cruiser" else 90.0
		draw_rect(Rect2(-w / 2 - 2, top - 2, w + 4, 10), Color(0, 0, 0, .7))
		draw_rect(Rect2(-w / 2, top, w * clampf(u.hp / u.mhp, 0, 1), 6), Color("#5aff8a"))
