class_name BagUi
extends RefCounted
## Peças de madeira ilustrada compartilhadas: moldura NinePatch, botão sem visual e ícones dos depósitos (Mochila).
## As imagens ficam em `assets/sprites/ui/home/bag_*.png` (geradas por `tools/bag_art.gd`, ~3x o tamanho final);
## as molduras são NinePatchRect em escala 1/3, então sempre moram num Control comum (nunca direto num container).

## Ícone ilustrado de cada depósito e de cada filtro (`bag_icon_<id>.png`); o resto cai no ícone pixel do jogo.
const ICONS := ["fridge", "chest", "silo", "warehouse", "all", "food", "crop", "material", "product", "find", "trail", "keepsake"]


static func tex(file: String) -> Texture2D:
	return load(HomeUi.DIR + "bag_" + file + ".png") as Texture2D


static func icon(id: String) -> Texture2D:
	return tex("icon_" + id) if id in ICONS else null


## Moldura NinePatch que acompanha o tamanho de `host`. `margins` (esquerda, cima, direita, baixo) em pixels finais;
## `inset` encolhe/expande a área ocupada (positivo = para dentro).
static func frame(host: Control, file: String, margins: Vector4, node_name: String = "", inset: Vector4 = Vector4.ZERO) -> NinePatchRect:
	var result := NinePatchRect.new()
	result.texture = tex(file)
	result.patch_margin_left = roundi(margins.x * 3.0)
	result.patch_margin_top = roundi(margins.y * 3.0)
	result.patch_margin_right = roundi(margins.z * 3.0)
	result.patch_margin_bottom = roundi(margins.w * 3.0)
	result.scale = Vector2.ONE / 3.0
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if node_name != "":
		result.name = node_name
	host.add_child(result)
	var fit := func() -> void:
		result.position = Vector2(inset.x, inset.y)
		result.size = (host.size - Vector2(inset.x + inset.z, inset.y + inset.w)).max(Vector2.ONE) * 3.0
	host.resized.connect(fit)
	fit.call()
	return result


## Botão sem visual próprio (o desenho vem dos filhos), com o apertar de sempre.
static func plain_button(on_pressed: Callable) -> Button:
	var result := UiKit.button("", on_pressed, &"GhostButton")
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		result.add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	return result
