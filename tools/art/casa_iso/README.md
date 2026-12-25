# Casa isométrica: arte de origem

Tudo gerado no Scenario (`model_openai-gpt-image-2-5-sunburst`, qualidade média, 5 CU por folha) a partir da arte que o
jogo já tinha, em 24/12/2026. Plano em `docs/plans/isometrico/`.

| Arquivo em `fonte/` | O que é | Quem usa |
|---|---|---|
| `casa_grande_2.png` | Pintura final da Casa (1648×2176, 1,6 px por unidade) | `tools/casa_iso_art.py` → `room.webp` |
| `casa_grande_1.png` | Primeira versão (emendas no céu); só referência | — |
| `moveis_1.png` | 12 móveis em alta (sobraram baú aberto, tigela com ração e bola) | `tools/casa_iso_art.py` |
| `enfeites_1.png` | 16 enfeites; os de parede são de frente e o script inclina (sobrou o abajur) | `tools/casa_iso_art.py` |
| `filhote_pecas_1.png` | Tiro filhote: poses e peças | `tools/iso_figuras_art.py` |
| `jovem_poses_1.png`, `adulto_poses_1.png` | Tiro jovem e adulto, mesma geometria | `tools/iso_figuras_art.py` |
| `lais_pecas_1.png` | Laís: poses e peças | `tools/iso_figuras_art.py` |

A Laís quadro a quadro está em `lais/` e o Tiro bebê quadro a quadro em `tiro_bebe/` (README próprio).

`refs/` guarda as pranchas enviadas como referência; `guia_casa.py` desenha a guia de geometria da sala e
`ceu_casa.py` a máscara usada no retoque do céu. `figuras.json` diz onde cortar cada peça dos bonecos.

Refazer (na raiz do repositório):

    py -X utf8 tools/casa_iso_art.py      # PNGs da Casa em game/assets/sprites/areas/house/casa/
    py -X utf8 tools/build_house.py       # game/data/rooms/house.json
    py -X utf8 tools/iso_figuras_art.py   # atlas dos bonecos

Depois, `tools/web_lossy_imports.py` e o `--import` do Godot.

Regras que deram certo no pedido de imagem: mandar a guia de geometria junto com a arte atual, dizer que o desenho
antigo só mostra **o que** é o objeto, pedir células separadas sem sombra no chão e parede sempre de frente.
