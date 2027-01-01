class_name LakeTrio
extends RefCounted
## As três estrelas de um peixe lado a lado (pegou, pescou bem, gigante), cada uma com a barrinha do quanto falta, e a
## linha do raro. Usado no cartão do mapa, no fim da pescaria e no almanaque: o desenho é um só.

const TALL := 92.0
const RARE := 42.0


## Quanto cada barrinha mostra (0 a 1): `q` = melhor pescaria, `best_cm` = maior já pego.
static func fills(fish_id: String, stars: Array, q: float, best_cm: float) -> Array[float]:
	var giant := LakeGrowth.giant_cm(fish_id)
	return [1.0 if int(stars[0]) > 0 else 0.0, 1.0 if int(stars[1]) > 0 else clampf(q / float(LakeGrowth.cfg().well), 0.0, 1.0),
			1.0 if int(stars[2]) > 0 else clampf(best_cm / maxf(1.0, giant), 0.0, 1.0)]


static func captions(fish_id: String) -> Array[String]:
	var names := LakeStars.goals(fish_id)
	return [str(names[0]), str(names[1]), "%s %s cm" % [names[2], cm(LakeGrowth.giant_cm(fish_id))]]


## `pops` = quanto cada estrela está saltando agora (1 = parada).
static func paint(pen: LakePen, rect: Rect2, fish_id: String, stars: Array, fill: Array, a := 1.0, pops: Array = [1.0, 1.0, 1.0]) -> void:
	var wide := (rect.size.x - 16.0) / 3.0
	var words := captions(fish_id)
	for i in 3:
		var on := int(stars[i]) > 0
		var x := rect.position.x + i * (wide + 8.0)
		pen.alpha = a
		pen.box(x, rect.position.y, wide, TALL, 15.0, Color("ffefb4") if on else Color.WHITE, 2.0, Color("f0bd3c") if on else Color("ecd3a4"))
		pen.piece("star_on" if on else "star_off", x + wide * 0.5, rect.position.y + 27.0, 42.0 * float(pops[i]), a)
		pen.alpha = a
		pen.text(words[i], x + wide * 0.5, rect.position.y + 60.0, 14.5, LakePen.INK, "center", 0.0, LakePen.INK, wide - 10.0)
		bar(pen, Rect2(x + 12.0, rect.position.y + 74.0, wide - 24.0, 8.0), float(fill[i]), a)


static func bar(pen: LakePen, rect: Rect2, fill: float, a := 1.0) -> void:
	pen.alpha = a
	pen.box(rect.position.x, rect.position.y, rect.size.x, rect.size.y, rect.size.y * 0.5, Color("e9d3a6"))
	if fill > 0.02:
		pen.box(rect.position.x, rect.position.y, maxf(rect.size.y, rect.size.x * minf(1.0, fill)), rect.size.y, rect.size.y * 0.5, Color("ffb21e"))


## A linha do raro: o peixe da outra cor e as duas estrelas que ele vale. `on` = quantas acesas.
static func paint_rare(pen: LakePen, rect: Rect2, fish_id: String, on: int, a := 1.0, pops: Array = [1.0, 1.0]) -> void:
	var got := on > 0
	var mid := rect.position.y + rect.size.y * 0.5
	pen.alpha = a
	pen.box(rect.position.x, rect.position.y, rect.size.x, rect.size.y, 15.0, Color("ffefb4") if got else Color.WHITE, 2.0, Color("f0bd3c") if got else Color("ecd3a4"))
	pen.piece("rare_3", rect.position.x + 24.0, mid, 28.0, a)
	var fish := "shiny_" + fish_id.trim_prefix("fish_")
	var art := LakeArt.size(fish)
	pen.piece(fish, rect.position.x + 78.0, mid, minf(60.0, 32.0 * art.x / maxf(1.0, art.y)), a if got else a * 0.62)
	pen.alpha = a
	pen.text("Raro", rect.position.x + 116.0, mid, 17.0, LakePen.INK, "left")
	for i in LakeStars.rare_stars():
		pen.piece("star_on" if i < on else "star_off", rect.end.x - 56.0 + i * 32.0, mid, 28.0 * float(pops[i]), a)


static func cm(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else ("%.1f" % value).replace(".", ",")
