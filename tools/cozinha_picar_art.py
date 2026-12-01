# Recorta as peças do passo "Picar" (Cozinhar junto) geradas no Figma.
# Fontes: tools/art/cozinha_picar/fonte/*.png (fundo magenta puro, gerados pelo
# generate_image do MCP do Figma, arquivo "Tiro Adventure — Cozinha").
# Saída: game/assets/sprites/ui/cook_together/*.png (alfa limpo, recorte justo).
# Uso: py -X utf8 -I tools/cozinha_picar_art.py   (depois: godot --import e mipmaps)
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "art" / "cozinha_picar" / "fonte"
OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "cook_together"

LO = 60    # magenta abaixo disto = opaco
HI = 200   # magenta acima disto = transparente


def key_magenta(img: Image.Image) -> Image.Image:
	"""Tira o fundo magenta: alfa pelo excesso de magenta e "desmistura" a borda."""
	img = img.convert("RGB")
	r, g, b = img.split()
	m = ImageChops.subtract(ImageChops.darker(r, b), g)
	alpha = m.point(lambda v: 255 if v <= LO else (0 if v >= HI else int(255 * (HI - v) / (HI - LO))))
	px = list(img.getdata())
	al = list(alpha.getdata())
	out = []
	for (pr, pg, pb), a in zip(px, al):
		if a == 0:
			out.append((0, 0, 0, 0))
		elif a == 255:
			out.append((pr, pg, pb, 255))
		else:
			f = a / 255.0
			# observado = f*cor + (1-f)*magenta  ->  cor = (observado - (1-f)*magenta) / f
			nr = (pr - (1 - f) * 255) / f
			nb = (pb - (1 - f) * 255) / f
			ng = pg / f
			out.append((max(0, min(255, int(nr))), max(0, min(255, int(ng))), max(0, min(255, int(nb))), a))
	res = Image.new("RGBA", img.size)
	res.putdata(out)
	return res


def spans(occupied: list[bool], min_gap: int = 12) -> list[tuple[int, int]]:
	"""Faixas ocupadas separadas por pelo menos min_gap posições vazias."""
	result: list[tuple[int, int]] = []
	start = -1
	gap = 0
	for i, on in enumerate(occupied):
		if on:
			if start < 0:
				start = i
			gap = 0
			end = i
		elif start >= 0:
			gap += 1
			if gap >= min_gap:
				result.append((start, end + 1))
				start = -1
	if start >= 0:
		result.append((start, end + 1))
	return result


def opaque_mask(img: Image.Image) -> Image.Image:
	return img.getchannel("A").point(lambda v: 255 if v > 128 else 0)


def rows_of(img: Image.Image) -> list[tuple[int, int]]:
	mask = opaque_mask(img)
	w, h = mask.size
	return spans([mask.crop((0, y, w, y + 1)).getbbox() is not None for y in range(h)])


def cols_of(img: Image.Image) -> list[tuple[int, int]]:
	mask = opaque_mask(img)
	w, h = mask.size
	return spans([mask.crop((x, 0, x + 1, h)).getbbox() is not None for x in range(w)])


def components(img: Image.Image, step: int = 4, min_cells: int = 200) -> list[Image.Image]:
	"""Separa as peças que se tocam em x por área conectada (máscara reduzida 1/step).
	Cada peça volta no tamanho original, só com os próprios pixels."""
	mask = opaque_mask(img).resize((img.width // step, img.height // step), Image.NEAREST)
	w, h = mask.size
	on = [v > 0 for v in mask.getdata()]
	label = [0] * (w * h)
	groups: list[list[int]] = []
	for start in range(w * h):
		if not on[start] or label[start]:
			continue
		group_id = len(groups) + 1
		stack = [start]
		label[start] = group_id
		cells = []
		while stack:
			i = stack.pop()
			cells.append(i)
			x, y = i % w, i // w
			for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
				if 0 <= nx < w and 0 <= ny < h:
					j = ny * w + nx
					if on[j] and not label[j]:
						label[j] = group_id
						stack.append(j)
		groups.append(cells)
	result: list[Image.Image] = []
	for group_id, cells in enumerate(groups, 1):
		if len(cells) < min_cells:
			continue
		small = Image.new("L", (w, h), 0)
		small.putdata([255 if v == group_id else 0 for v in label])
		# engorda 1 célula para não comer a borda suave
		small = small.resize(img.size, Image.NEAREST).filter(ImageFilter.MaxFilter(step * 2 + 1))
		piece = Image.new("RGBA", img.size, (0, 0, 0, 0))
		piece.paste(img, (0, 0), small)
		result.append(piece)
	return result


def trim(img: Image.Image, pad: int = 4) -> Image.Image:
	box = opaque_mask(img).getbbox()
	if box is None:
		return img
	x0, y0, x1, y1 = box
	return img.crop((max(0, x0 - pad), max(0, y0 - pad), min(img.width, x1 + pad), min(img.height, y1 + pad)))


def fit(img: Image.Image, max_w: int) -> Image.Image:
	if img.width <= max_w:
		return img
	h = round(img.height * max_w / img.width)
	return img.resize((max_w, h), Image.LANCZOS)


def save(img: Image.Image, name: str) -> None:
	OUT.mkdir(parents=True, exist_ok=True)
	img.save(OUT / name)
	print(f"{name}: {img.width}x{img.height}")


def main() -> int:
	sheet = key_magenta(Image.open(SRC / "cenoura_folha.png"))
	rows = rows_of(sheet)
	if len(rows) != 2:
		print(f"ERRO: esperava 2 linhas na folha da cenoura, achei {rows}")
		return 1
	top = sheet.crop((0, rows[0][0], sheet.width, rows[0][1]))
	save(fit(trim(top), 780), "carrot.png")
	bottom = sheet.crop((0, rows[1][0], sheet.width, rows[1][1]))
	cols = cols_of(bottom)
	names = ["slice_1", "slice_2", "slice_3", "cut_face", "cube_1", "cube_2", "cube_3"]
	if len(cols) != len(names):
		print(f"ERRO: esperava {len(names)} peças na linha de baixo, achei {len(cols)}: {cols}")
		return 1
	for (x0, x1), name in zip(cols, names):
		save(fit(trim(bottom.crop((x0, 0, x1, bottom.height))), 180), name + ".png")
	save(fit(trim(key_magenta(Image.open(SRC / "tabua.png"))), 960), "board.png")
	save(fit(trim(key_magenta(Image.open(SRC / "tigela.png"))), 420), "bowl.png")
	table = Image.open(SRC / "mesa.png").convert("RGB")
	save(table.resize((768, 1152), Image.LANCZOS), "table.png")
	# Fundo da cozinha (janela + mesa), tela inteira.
	kitchen = Image.open(SRC / "cozinha_fundo.png").convert("RGB")
	save(kitchen.resize((768, 1152), Image.LANCZOS), "kitchen.png")
	# Folha já transparente: mão, pata esquerda, pata direita, tigela de papinha.
	extras = Image.open(SRC / "mao_patas_tigela.png").convert("RGBA")
	cols = cols_of(extras)
	names = [("hand", 240), ("paw_left", 240), ("paw_right", 240), ("puree", 240)]
	if len(cols) != len(names):
		print(f"ERRO: esperava {len(names)} peças na folha da mão/patas, achei {len(cols)}: {cols}")
		return 1
	for (x0, x1), (name, max_w) in zip(cols, names):
		save(fit(trim(extras.crop((x0, 0, x1, extras.height))), max_w), name + ".png")
	# Tiro (Filhotinho) espiando por cima da mesa: Scenario (GPT Image 2.5 Sunburst), referências
	# tools/art/puppy_identity/reference.png + recorte do mockup do Vitor; opção "a" escolhida.
	peek = Image.open(SRC / "tiro_espiando_a.png").convert("RGBA")
	save(fit(trim(peek, 2), 480), "tiro_peek.png")
	# Topo dos passos (proposta do Figma em topo_proposta.png): peças sem texto, fundo transparente.
	top = Image.open(SRC / "topo_pecas.png").convert("RGBA")
	trows = rows_of(top)
	if len(trows) != 3:
		print(f"ERRO: esperava 3 linhas nas peças do topo, achei {trows}")
		return 1
	layout = [
		[("top_plank", 1200)],
		[("step_cut", 240), ("step_stir", 240), ("step_serve", 240), ("step_empty", 240)],
		[("top_button", 360), ("top_ribbon", 1100)],
	]
	for (y0, y1), names in zip(trows, layout):
		band = top.crop((0, y0, top.width, y1))
		bcols = cols_of(band)
		if len(bcols) != len(names):
			print(f"ERRO: esperava {len(names)} peças na faixa {y0}-{y1}, achei {len(bcols)}: {bcols}")
			return 1
		for (x0, x1), (name, max_w) in zip(bcols, names):
			save(fit(trim(band.crop((x0, 0, x1, band.height)), 2), max_w), name + ".png")
	# A tábua da folha de peças saiu dourada; a da proposta é marrom rústica: gerada à parte.
	save(fit(trim(key_magenta(Image.open(SRC / "topo_tabua.png"))), 1200), "top_plank.png")
	# Mexer: panela vista de cima com a sopa; folha com aro de madeira, colher, vapor, gota e brilho.
	save(fit(trim(key_magenta(Image.open(SRC / "mexer_panela.png"))), 900), "pot.png")
	stir = Image.open(SRC / "mexer_pecas.png").convert("RGBA")
	scols = cols_of(stir)
	if len(scols) != 2:
		print(f"ERRO: esperava 2 colunas (aro | colher e miúdos) no Mexer, achei {scols}")
		return 1
	save(fit(trim(stir.crop((scols[0][0], 0, scols[0][1], stir.height)), 2), 1000), "stir_ring.png")
	right = stir.crop((scols[1][0], 0, scols[1][1], stir.height))
	rrows = rows_of(right)
	if len(rrows) != 2:
		print(f"ERRO: esperava 2 linhas (colher | miúdos) no Mexer, achei {rrows}")
		return 1
	save(fit(trim(right.crop((0, rrows[0][0], right.width, rrows[0][1])), 2), 700), "spoon.png")
	small = right.crop((0, rrows[1][0], right.width, rrows[1][1]))
	mcols = cols_of(small)
	names = ["steam", "drop", "sparkle"]
	if len(mcols) != len(names):
		print(f"ERRO: esperava {len(names)} miúdos no Mexer, achei {len(mcols)}: {mcols}")
		return 1
	for (x0, x1), name in zip(mcols, names):
		save(fit(trim(small.crop((x0, 0, x1, small.height)), 2), 160), name + ".png")
	# Servir (encher até a linha): concha inclinada, tigela do Tiro e coluna com salsinha, rodela e brilho.
	serve = Image.open(SRC / "servir_pecas.png").convert("RGBA")
	vcols = cols_of(serve)
	if len(vcols) != 2:
		print(f"ERRO: esperava 2 colunas (concha + tigela | miúdos) no Servir, achei {vcols}")
		return 1
	# O cabo da concha passa por cima da coluna da tigela: separa as duas por área conectada.
	pair = serve.crop((vcols[0][0], 0, vcols[0][1], serve.height))
	parts = components(pair)
	if len(parts) != 2:
		print(f"ERRO: esperava 2 peças (concha, tigela) no Servir, achei {len(parts)}")
		return 1
	parts.sort(key=lambda p: p.getbbox()[0])
	save(fit(trim(parts[0], 2), 520), "ladle.png")
	save(fit(trim(parts[1], 2), 760), "dog_bowl.png")
	col = serve.crop((vcols[1][0], 0, vcols[1][1], serve.height))
	vrows = rows_of(col)
	names = ["parsley", "garnish_slice", "serve_sparkle"]
	if len(vrows) != len(names):
		print(f"ERRO: esperava {len(names)} miúdos no Servir, achei {len(vrows)}: {vrows}")
		return 1
	for (y0, y1), name in zip(vrows, names):
		save(fit(trim(col.crop((0, y0, col.width, y1)), 2), 160), name + ".png")
	return 0


if __name__ == "__main__":
	sys.exit(main())
