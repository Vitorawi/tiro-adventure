# Arte (Scenario, `model_openai-gpt-image-2-5-sunburst`, 22/12/2026)

Fontes em `tools/art/passeio_plataforma/fonte/`; recorte `tools/passeio_art.py` → `game/assets/sprites/ui/leash/course/`. Só Pillow (sem numpy).
| Fonte | Conteúdo (ordem de leitura) | Saída |
|---|---|---|
| tiro_galope.png 2048×1024 (4×2) | galope | `tiro_run_0..7` |
| tiro_acoes.png 1536² (4×4) | impulso, subindo, alto, caindo, pousando, cambalhota ×3, rasteiro A, rasteiro B, deslize, tropeço, molhado, voo, farejando correndo, cavando | `tiro_takeoff, tiro_rise, tiro_apex, tiro_fall, tiro_land, tiro_flip_0..2, tiro_crawl_0..1, tiro_slide, tiro_hurt, tiro_wet, tiro_fly, tiro_sniff, tiro_dig` |
| lais.png 1536² (4×3) | corrida ×8, pulo, descida, puxando, comemorando | `lais_run_0..7, lais_jump, lais_fall, lais_pull, lais_cheer` |
| amigos.png 1280×1536 (4×6) | galope de 4: pipoca, fred, mel, bolota, pacoca, nuvem | `friend_<id>_run_0..3` |
| terreno.png 2048×768 | bloco comprido | `ground_left`, `ground_mid` (repete em x), `ground_right`, `soil` (repete nos dois eixos) |
| plataformas.png 1536² | tábua, banco, copa, tronco, toldo, toldo afundado, vitória-régia, balsa, prancha da gangorra, base da gangorra | `plank_*`, `bench_*`, `leaf_*` (cada um left/mid/right), `trunk`, `awning`, `awning_down`, `lily`, `raft`, `seesaw_board`, `seesaw_base` |
| objetos.png 1536² (4×4) | cacto, ouriço A/B, bola, bandeirinhas, galho, colmeia, pombo A/B, montinho, buraco, placa sobe, placa desce, bandeira, flores, poste | `pot, hedgehog_0..1, ball, bunting, branch, hive, pigeon_0..1, mound, hole, sign_up, sign_down, flag, flowers, lamp` |
| coletaveis.png 1536×1152 (4×3) | biscoito, biscoito de lado, osso, osso vazio, patinha de cheiro, ímã, bandana, turbo, bolha, respingo, poeira, brilho | `treat_0..1, bone, bone_slot, puff, power_magnet, power_bandana, power_turbo, bubble, splash, dust, star` |
| agua.png | faixa de água | `water` (repete em x) |
| fundo_longe.png 2048×1536, fundo_meio.png 2048×1024 | parallax | `sky.webp`, `mid.webp` com emenda invisível (mistura das bordas) |
