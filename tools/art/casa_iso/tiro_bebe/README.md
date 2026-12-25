# Tiro bebê quadro a quadro: arte de origem

Regras e números em `docs/plans/isometrico/05_TIRO_BEBE.md`. Tudo gerado no Scenario em 25/12/2026.

| Arquivo | O que é |
|---|---|
| `guia.webp` | As 5 vistas em pé (frente, frente-lado, lado, costas-lado, costas) sobre verde; imagem de início e de fim de cada clipe |
| `quadros.webp` + `quadros.json` | Os 192 desenhos escolhidos (240 px de altura em pé), já com contorno e origem no chão; entrada de `tools/iso_pet_art.py` |
| `scripts/` | Como os clipes viraram quadros: `quadros.py` (MP4 → PNG), `chaveia.py` + `lib.py` (recorte do verde), `ciclo.py`, `laco.py`, `mede.py`, `tira.py`, `folha.py` (achar e conferir os laços) e `monta.py` (escolha, origem, contorno, folha) |

Os clipes (MP4 de 3 s, 960 × 960) não ficam no repositório. No Scenario (projeto do jogo), os que entraram:

| Clipe | Asset |
|---|---|
| andar de frente | `asset_e7UDk7LXkCxPYnFff9SLy5vp` |
| andar de frente-lado | `asset_qTjH66Jud7PCD7uQnGtQBsZ2` |
| andar de lado | `asset_8vfLU6f1JxYrxfiL7eqwiGaa` |
| andar de costas-lado | `asset_aCmSjBS2ELMczZbKwwcszMiW` |
| andar de costas | `asset_51e48tthvr3skp71B4uYwchx` |
| giro | `asset_A8PusygWg8KUEAbeNAe77aSK` |
| parado (abana, pisca, late) | `asset_VGB6LJSqusMCuooeRqcbomMA` |
| sentar | `asset_1b121mAsu23QJJ7RPuyfbfAB` |
| deitar e dormir | `asset_bkzZL9QCjFj4VJqyKPaALhwX` |
| farejar | `asset_WybxZZHRj4qMxyK1yeGxb1QG` |
| cavar | `asset_6T7bHYMyKufZv88RM5TchRC6` |
| barriga para cima (não usado: barriga branca) | `asset_kgpCGnv6yinvZo4cX2no2jD8` |

Refazer o atlas do jogo (na raiz do repositório): `py -X utf8 tools/iso_pet_art.py` e depois o `--import` do Godot.
Refazer os quadros a partir dos clipes: baixar cada MP4 para `scripts/clipes/<nome>.mp4` (nomes em `monta.py`: `w_s`,
`w_se`, `w_e`, `w_ne`, `w_n`, `giro`, `p_idle`, `p_sit`, `p_sleep`, `p_sniff`, `p_dig`), `quadros.py`, `chaveia.py` e
`monta.py <esta pasta>` (numpy, scipy, Pillow e imageio-ffmpeg).
