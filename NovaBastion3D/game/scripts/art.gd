extends Node
## Accès aux images pré-rendues dans Blender (autoload « Art »).

var man := {}
var cache := {}

func _ready() -> void:
	var f := FileAccess.open("res://art/manifest.json", FileAccess.READ)
	if f:
		man = JSON.parse_string(f.get_as_text())

func has(name: String) -> bool:
	return man.has(name)

func tex(name: String) -> Texture2D:
	if not cache.has(name):
		cache[name] = load("res://art/" + name + ".png") if man.has(name) else null
	return cache[name]

func anchor(name: String) -> Vector2:
	var a = man.get(name)
	return Vector2(a[0], a[1]) if a else Vector2.ZERO

func size(name: String) -> Vector2:
	var a = man.get(name)
	return Vector2(a[2], a[3]) if a else Vector2.ZERO

## Applique une image à un Sprite2D en le calant sur son point d'ancrage.
func apply(sp: Sprite2D, name: String) -> void:
	sp.texture = tex(name)
	sp.centered = false
	sp.offset = -anchor(name)

func sprite(name: String) -> Sprite2D:
	var sp := Sprite2D.new()
	apply(sp, name)
	return sp

func bname(t: String, l: int, enemy: bool) -> String:
	if t.begins_with("trap_"):
		return "b/" + t
	if t == "boss":
		enemy = true
	elif t == "naval" or t == "shield":
		enemy = false
	return "b/%s_%s%d" % [t, "e" if enemy else "p", D.tier_of(l)]

## Image d'animation (bâtiments animés) : frame 0..5, ou "" si le bâtiment n'est pas animé.
func anim_name(t: String, l: int, enemy: bool, f: int) -> String:
	var n := "%s_a%d" % [bname(t, l, enemy), f]
	return n if man.has(n) else ""

func head_name(t: String, l: int, enemy: bool, ang: float) -> String:
	var k := posmod(int(round(-ang / (TAU / 16.0))), 16)
	return "%s_h%02d" % [bname(t, l, enemy), k]

func unit_name(u: String, dir: int, frame: int, pirate := false) -> String:
	return "u/%s%s_d%d_f%d" % ["p_" if pirate else "", u, dir, frame]

## Direction de rendu (0..7) d'après un vecteur de déplacement sur la grille.
static func dir8(dx: float, dy: float) -> int:
	return posmod(int(round(atan2(-dy, dx) / (TAU / 8.0))), 8)

## Vignette (pour l'interface) : renvoie la texture d'un bâtiment.
func thumb(t: String, l := 1) -> Texture2D:
	if t == "wall":
		return tex("b/wall_p%d_post" % D.tier_of(l))
	if t == "rock":
		return tex("b/rock")
	if t == "laser" or t == "cannon":
		return tex(bname(t, l, false) + "_full")
	if t.begins_with("trap_"):
		return tex("b/" + t)
	return tex(bname(t, l, false))

func uthumb(u: String) -> Texture2D:
	return tex(unit_name(u, 7, 0))
