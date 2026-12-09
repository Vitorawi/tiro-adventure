# Prompts do Scenario — Praça e mata (etapa 09)

## P1 — Tiro Dentinhos de coleira (piloto, 2 saídas)
- Modelo `model_openai-gpt-image-2-5-sunburst`, quality medium, 1536x1536, background transparent, numOutputs 2.
- Job `job_h2tp8RsULr6sXPzLLUcHTPGo`; assets `asset_cAsHfYSyowdo81dbsw7DJxBD` (P1_a.png) e `asset_8PS7Y8ShmRFcLdDwgW9SLh7d` (P1_b.png).
- Custo: 8 CU (estimativa dry_run da própria chamada; sem leitura de cuCost no retorno). Acumulado da etapa: 8 CU.
- Referências (enviadas ao Scenario): `ui/yard/anim/run_0.png` (asset_w8mCMuWw4UcmJLhAwKgysrro), `ui/yard/anim/catch_0.png` (asset_A1UEJeEnVhpmXMyEnws7ehtU). Projeto Default Project (proj_xVyw9Z5BixZne3DZDLTU8Hhb). Sem task_id.
- Prompt exato:

> A sprite sheet of 16 separate animation frames of the same character arranged in a 4 by 4 grid, side view facing right, same size and same ground line in every cell, each frame centered in its own square cell with generous empty space around it, nothing touching the cell edges. The character is the same small Yorkshire terrier puppy as in the reference images (young body, black-and-tan coat with steel-blue dark back and warm tan face, chest and legs, soft fluffy fur, big dark brown eyes), wearing a thin red collar with a small metal leash ring. Cozy hand-drawn cartoon illustration for a mobile farm game about a puppy: thick warm brown outline, soft smooth shading, a small white highlight on the upper left, warm saturated colors, gentle rounded shapes. Same style, lighting and line weight as the reference images. NOT pixel art, no text, no letters, no numbers, no labels, no grid lines, no background, no ground shadow, no leash line. In reading order: 1-6) a walking cycle of six frames, trotting calmly to the right, legs alternating, tail up and wagging gently; 7-8) two frames pulling forward hard on the leash, body leaning forward at a strong angle, front paws reaching, eager face; 9-10) two frames cowering and trembling, body low and tucked, ears pinned back, tail between legs, scared eyes; 11-12) two frames sniffing the ground, nose down near the floor, tail up; 13-14) two frames greeting, sniffing forward toward another dog, tail wagging happily; 15) standing proud with chest puffed out and head high, happy; 16) sitting down sulking, ears drooping, head slightly lowered, grumpy pout.

## Correção do andar (P1w, 2 saídas, 1536x1024, medium, transparente) — 7 CU
- Job `job_sKswZxnhYy4TjTUqkLqfTxAv`; arquivos `P1w_a.png` (escolhida, esquerda da prancha) e `P1w_b.png`. Referência: P1 (asset_8PS7Y8ShmRFcLdDwgW9SLh7d = P1_b). Grade 3x2, 6 quadros de andar com patas alternando.
- Escolha: a saída A (pernas bem diferentes entre quadros; B quase igual a ela).

## Folhas (1536x1536, medium, transparente, 1 saída, ref P1_b)
- P2 Laís/guia/peças — `P2.png`, job `job_ypZXuuRsByFxJSmLtBriAGYZ`, 5 CU (refs: `ui/stage/char_lais.png` = asset_s9rMsVkNrsSBwPxTnkg7PkNk + P1_b).
- P3 Sustos/cenário pequeno — `P3.png`, job `job_52waErmHvgyTgVyrVCEs9gH7`, 4 CU. Células 13–16: muro, canteiro, arbusto, cerca (no lugar da "sobra").
- P4 Amigos de lado (Pipoca/Fred/Mel/Bolota; linha = cão; colunas: andar A, andar B, cheirando, sentado) — `P4.png`, job `job_dQZQSKo1Tcj52yZcg4mVY8wQ`, 4 CU.
- P5 Coragem/peças (medalhões 1–6, barra, osso, pegadas, bandeira, patinha pronta, aro, placa, plaquinha, tigela, folhas) — `P5.png`, job `job_KWwxARJKChYiFcz7QzXYZCXS`, 4 CU.

## P7 — cenários (1536x1024, medium, sem ref). Camada "longe" opaca (cada 3 CU; salvas como .jpg)
- praça `job_uvRSF7AsrQVht2kVjau5B9pg`, flores `job_5E9USwFS97qDZbiZF4egdG5c`, bosque `job_3ui7EEt9UUAyWLRQUayc6iw1`, pôr do sol `job_ZyJK9TZBSaAVzFS7jiRU7nfk`, mirante `job_DCYfTfJsfF4oB6YcnxyCkhuH`: `P7_<rota>_far.jpg`.
- Camada "meio" transparente: só a da praça saiu (`job_9ZE1NK2EdUsSA3mCV9uPAYvH`, asset_AxqWAYSUfZetgk9xin5qsuhN, ~4 CU, NÃO baixada). As outras quatro foram RECUSADAS: 429 PlanLimitReachedError (plano cu-basic, 1498,75 de 1500).
- Camadas de chão (1536x256): não geradas; plano era recortar da base do `_far`.

## Custo
P1 8 + andar 7 + P2 5 + P3 4 + P4 4 + P5 4 + far 15 + meio (praça) ~4 = ~51 CU nesta etapa (a franquia da equipe estourou por uso anterior, não por esta etapa).

## Fechamento da etapa 09
Total gasto no Scenario: ~51 CU (P1, correção do andar, P2–P5, P7 longe x5 e meio da praça). As camadas do meio de flores/bosque/pôr do sol/mirante foram recusadas (429, cota do plano) e NÃO geradas; o chão dessas rotas foi recortado da base da imagem `_far` (sem CU). Nada mais foi gerado.
