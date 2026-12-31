# Bolinha v3: regras e números (aprovado pelo Vitor em 22/12/2026: "gosto, porém garante que fique bem funcional e divertido")

Alvos visuais: `tools/art/bolinha_v3/fonte/alvo_gramado.png` e `alvo_quique.png`. O README desta pasta conta como chegamos aqui.
Substitui a Bolinha antiga inteira (`YardPlay` modo `ball`, `yard_throw/yard_flight/yard_finish_throw`). As outras brincadeiras não mudam.

## 1. Mundo
Unidades: u = px a 360 de largura. Três coordenadas: `x` (lado, 0 no centro), `z` (distância, 0 = quem joga, 1 perto, 2 meio, 3 fundo) e `h` (altura).
| z | y do chão na tela (780 de altura) | escala |
|---|---|---|
| 0 | 655 | 1,35 |
| 1 perto | 520 | 1,00 |
| 2 meio | 415 | 0,72 |
| 3 fundo | 335 | 0,52 |
Entre elas, interpolação suave. Tela x = 180 + x × escala; tela y = chão(z) − h × escala. Objetos moram em z 1, 2 ou 3 e só andam em x;
só a bolinha e quem busca usam z contínuo. Telas mais altas: o campo desce junto, o céu cresce. Metade visível de cada fileira = 180/escala.

## 2. Arremesso
- Puxar para trás e soltar (o dedo pode começar em qualquer ponto da metade de baixo). Um **anel no gramado** mostra onde ela cai e o
  pontilhado mostra o arco. Puxão curto = perto, longo = meio. Direção = para onde aponta. **Cai exatamente no anel. Zero sorte.**
- Alcance direto: z de 0,8 a 2,1. Se o anel está a menos de 0,18 de uma fileira, encaixa nela (ajuda de mira, só em z).
- Voo: 0,50 s até perto, 0,62 s até o meio. Arco baixo (pico ~70 u). Trava entre arremessos: 0,18 s. Nunca há espera por animação.
- Acerto na chegada: |x bolinha − x alvo| ≤ metade do alvo + 10 u (+6 nos níveis 1 e 2). Objetos altos no caminho (varal) barram durante o voo.
- Dedo solto fora/para cima = cancela sem gastar. Toque curto sem puxar = jogada curta para a frente.

## 3. Quique (o coração)
- **Trampolim** em z 1 (e um segundo em z 2 a partir do nível 6). Caiu nele: quica para a fileira seguinte + 1, ou seja, de z 1 vai a z 3;
  do trampolim em z 2 vai à **estrela** no alto (z 3, h ~120). De z 1, se houver trampolim em z 2 na linha do quique, a pessoa pode encadear: ver abaixo.
- **Direção do quique:** pelo ponto da batida. No centro segue reto a direção do arremesso; batendo na beirada desvia para aquele lado
  (até ±70 u no fundo). A mira mostra o quique inteiro nos níveis 1–2, metade nos 3–5 e só o começo depois.
- **Encadear:** quique em z 1 com força curta (anel na metade de baixo do trampolim) cai em z 2; na metade de cima vai a z 3.
  Se em z 2 cair no segundo trampolim, sobe à estrela (dois quiques).
- Tempo do quique: 0,60 s. Multiplica: 1 quique ×2, 2 quiques ×3.
- O trampolim desliza de lado (senoide ou vaivém), some atrás das beiradas nunca: sempre dá para usá-lo a cada ≤ 2,5 s.

## 4. Alvos e pontos (antes de multiplicar)
| Coisa | Onde | Pontos | Como reage |
|---|---|---|---|
| Torre de blocos | perto/meio | 10 por acerto, 3 acertos (base derruba tudo: 40) | desmonta |
| Ursinho | qualquer | 20 | dá cambalhota, espia de novo depois |
| Patinho de rodinhas (fila de 3) | meio | 20 cada; os 3 = +40 | gira e cai |
| Trenzinho | perto | vagão 15; os 2 vagões = +30 | carga voa |
| Balão | fundo | 50 | estoura |
| Presente | fundo | 80, raro | abre e solta 3 estrelinhas |
| Estrela dourada | alto, atrás | 200 | explosão de brilho |
Combo: acertos seguidos sem erro ×1,0 / 1,5 (3) / 2,0 (6) / 2,5 (10) / 3,0 (15). Erro (não acertou nada) volta um degrau, não zera.
Alvo acertado volta outro em ≤ 1,5 s: o campo nunca fica vazio; sempre ≥ 2 alvos ao alcance direto e ≥ 1 no fundo.

## 5. O Tiro e a bolinha
- **Uma bolinha só.** Jogou: a almofada fica vazia até o Tiro largar a bolinha nela. Nada reaparece sozinho. Com a
  **bolinha que apita** (comprada): duas, cada uma volta trazida por ele. **A dois:** duas bolinhas, cada um traz uma.
- Ele sai correndo no momento do arremesso e chega quase junto. Do soltar até voltar: perto ~1,5 s, meio ~2,0 s,
  fundo ~2,4 s (teto 2,8); errada +0,6 s (rola para longe); pegou no ar −30%. **Nunca mais de 3,4 s.**
- Enquanto espera dá para **puxar e mirar**; soltar antes não joga nem gasta. **"Vem!":** um toque no Tiro na busca dá
  arrancada de 30% no que falta, uma vez por ida (coração).
- **Pegou no ar:** errada que cai perto do caminho dele: ele pega, volta mais cedo, +5 e o combo fica.
- **Distrações de bebê** (do nível 2): um toque nele resolve na hora (+5); sem toque ele demora um pouco a sair.

## 6. O que atrapalha
- **Galinha** (nível 4+): cruza em z 1. Bolinha errada a ≤ 60 u dela: ela pega e anda; acertar a galinha com outra (sem machucar: susto e penas) faz soltar, +20.
  Sozinha solta em 4 s.
- **Varal** (7+): em z 2, com 3 roupinhas balançando e vãos; barra o que vai direto ao meio por trás dele e o quique baixo; a bolinha cai ali mesmo.
- **Cata-vento** (8+): em z 2; rebate para o lado em que gira, para um x fixo e mostrado: dá para usar a favor (vale ×2 se acertar algo).
- **Gatinho** (9+): espia na cerca (aviso 1 s), corre e leva a bolinha que está há mais de 2 s no chão. Acertar perto dele ou tocar nele: larga e foge.
- Nada tira pontos. Nunca se perde a partida.

## 7. Partida
- 3 ondas de 12 s + **Festa** de 6 s (~42 s; 21–27 arremessos). Entre ondas os objetos saem e entram andando.
- Combo: ×1,5 / ×2 / ×2,5 / ×3 com 2 / 4 / 6 / 9 acertos. Acerto direto só leva o combo até 1 (×1); **para subir o
  combo é preciso quicar**. Errar desce dois degraus, sem zerar. Um quique vale ×1,7; dois, ×2,2.
- **Pedido do Tiro** por onda (pelo menos um é do fundo). Cumpriu: +30 e **Bolona**.
- **Bolona** (também a cada 8 de combo): o Tiro traz a bolinha gigante no lugar da comum.
- **Festa:** bolinhas caem do céu na almofada, uma atrás da outra; balões no meio e no fundo.
- Mesma semente = mesma partida (motor puro).

## 8. Níveis (3 patinhas sobem; nunca desce)
| Nível | Novidade (texto) | Trampolim | Velocidade das coisas |
|---|---|---|---|
| 1 | "Use o trampolim!" | 1, largo 110 u, parado que muda de lugar a cada onda | paradas/lentas |
| 2 | "Patinhos andando!" | 110, parado | 28 u/s |
| 3 | "O trampolim anda!" | 100, 30 u/s | 34 |
| 4 | "Cuidado com a galinha!" | 96, 36 | 38 |
| 5 | "Olha o trenzinho!" | 90, 42 | 44 |
| 6 | "Dois quiques até a estrela!" | 88 + 80 no meio | 48 |
| 7 | "Varal no caminho!" | 84 + 76, 50 | 52 |
| 8 | "Cata-vento que rebate!" | 80 + 72, 56 | 58 |
| 9 | "Gatinho ladrão!" | 76 + 68, 62 | 64 |
| 10 | "Tudo junto!" | 72 + 64, 70 | 70 |
Pelo menos 6 arranjos ("cenas") por faixa de nível em `data/yard_ball.json`; uma cena não repete na mesma partida nem abre duas partidas seguidas.
Patinhas: calibradas pelo robô: 3 patinhas para robô médio 65% / 40% / 18% nos níveis 1 / 5 / 10 e para o bom 92% / 75% / 48%.
1 patinha só por jogar até o fim.

## 9. Primeira vez (tutorial, ~25 s, sem relógio)
1. Mãozinha puxando: "Puxe e solte!" (blocos parados). 2. "O Tiro busca!" (sem toque, anel nele). 3. "Quique no trampolim!" (balão no fundo; a mira mostra o quique inteiro; tenta até conseguir).
4. "Agora é com você!" e começa o nível 1. Falhar não pune; X pergunta antes.

## 10. Prêmios e ligações (não mudam)
- Limite de prêmios por período, felicidade, momento de Esperteza, moedas do recorde, `yard:ball`, `play_ball`/contadores que as missões usam (`week_fetch`), Bolinha a dois.
- A dois: o amigo também busca (duas idas ao mesmo tempo); placar "Tiro N · Amigo M" = bolinhas trazidas.
- Nível salvo em `week.play.ball_level` (campo opcional; `SAVE_VERSION` fica 47). O recorde antigo (até ~40 pontos) é zerado na primeira partida nova: a escala mudou.
- Subiu de nível: moedas pequenas, uma vez por nível (nível × 3).

## 11. Tela
Igual ao passeio: tela cheia, `main.set_tabs_hidden` + `set_hud_hidden`, plaquinhas creme (relógio, pontos, medalhas que enchem, X com confirmação), peças de `ui/leash/hud/`.
Bolinhas que restam: numa plaquinha pequena embaixo à direita. Pedido do Tiro: segunda linha, centrado.
Resposta: todo toque muda algo no mesmo quadro; trampolim amassa e estica (0,12 s), pausa de impacto de 40 ms no acerto bom, estrelinhas, número que sobe da peça, `Haptics`.
Fim: cartão com medalhas, pontos, recorde, prêmios, "Jogar de novo" e fechar; quando sobe, "Nível N: <novidade>".
Menos animação: sem pausa, tremor ou rastro.

## 12. Motor (22/12/2026)
`game/scripts/state/yard_ball.gd` + `game/data/yard_ball.json`; robô `tests/helpers/yard_ball_bot.gd`, teste
`yard_ball_test`, medida `yard_ball_measure`. Os números do JSON valem sobre as seções 4, 6, 8 e 13.
- Trem e patos atravessam a tela (30 a 95 u/s); ursinho do fundo espia em cantos diferentes; caixas do fundo andam do nível 4.
- **Uma cara por onda** (`levels[].waves`): no meio um grupo que anda e no máximo um perigo parado (varal OU cata-vento);
  a onda do 2º trampolim não tem grupo no meio nem varal, e o cata-vento vai para a beirada.
- Perigos por nível: 2–3 galinha; 4 varal; 5–6 varal e galinha; 7 varal e cata-vento; 8 gatinho e varal; 9 galinha e gatinho;
  10 galinha mais um por onda (varal, cata-vento ou gatinho).
- O Tiro pega em 0,15 s e volta correndo pelo tempo que falta; a volta nunca passa de 3,4 s (3,8 s quando um bicho rouba).

Medida com 30 partidas por nível (metralhadora / médio / bom / distraído = bom que ignora os perigos):

| Nv | Mediana | Metr./médio | Distraído perde | Arremessos méd/bom | Acerto % méd/bom | Bolinhas pegas por perigo % méd/bom | Segundos perdidos | Cortes 2, 3 | 2 patinhas % méd/bom | 3 patinhas % metr./méd/bom |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 450 / 994 / 2464 / 2464 | 45% | 0% | 22 / 23 | 72 / 85% | 0.0 / 0.0% | 0.0 / 0.0 | 700,900 | 80 / 100 | 0 / 67 / 100 |
| 2 | 341 / 998 / 2123 / 1150 | 34% | 46% | 22 / 24 | 73 / 85% | 0.9 / 0.0% | 0.3 / 0.0 | 800,950 | 83 / 100 | 0 / 50 / 100 |
| 3 | 329 / 1101 / 2211 / 1135 | 30% | 49% | 21 / 23 | 68 / 86% | 1.3 / 0.4% | 0.3 / 0.1 | 800,1100 | 87 / 100 | 0 / 50 / 100 |
| 4 | 240 / 968 / 2271 / 1743 | 25% | 23% | 21 / 23 | 68 / 84% | 4.8 / 1.2% | 0.6 / 0.2 | 800,1100 | 77 / 100 | 0 / 27 / 100 |
| 5 | 211 / 920 / 1882 / 941 | 23% | 50% | 21 / 23 | 69 / 84% | 5.0 / 2.6% | 0.7 / 0.5 | 800,1100 | 70 / 100 | 0 / 30 / 100 |
| 6 | 298 / 945 / 2069 / 1079 | 32% | 48% | 21 / 23 | 62 / 82% | 3.6 / 1.4% | 0.7 / 0.3 | 800,1100 | 70 / 100 | 0 / 33 / 100 |
| 7 | 424 / 1108 / 1901 / 1686 | 38% | 11% | 21 / 22 | 64 / 80% | 2.4 / 1.2% | 0.3 / 0.2 | 800,1200 | 77 / 100 | 0 / 37 / 93 |
| 8 | 296 / 1020 / 1569 / 1464 | 29% | 7% | 21 / 23 | 62 / 76% | 1.9 / 1.0% | 0.3 / 0.1 | 800,1200 | 70 / 100 | 0 / 20 / 73 |
| 9 | 276 / 1044 / 1965 / 935 | 26% | 52% | 21 / 23 | 64 / 81% | 1.7 / 0.6% | 0.5 / 0.2 | 800,1200 | 73 / 100 | 0 / 20 / 90 |
| 10 | 216 / 957 / 1731 / 1075 | 23% | 38% | 21 / 23 | 64 / 78% | 2.8 / 1.7% | 0.5 / 0.4 | 800,1200 | 77 / 100 | 0 / 20 / 93 |

## 13. Perigos mais relevantes e mais claros (pedido do Vitor, 22/12/2026; vale sobre a seção 6 e a tabela da 8)
Regra de ouro: todo perigo **avisa antes**, tem **cara de perigo** e, se pegar, **custa algo que se vê** (combo volta a zero e a bolinha demora).
Nunca tira pontos nem encerra a partida.
| Perigo | O que faz | Como se evita | Como se usa a favor |
|---|---|---|---|
| **Galinha** | anda até o TRAMPOLIM e sobe nele por ~3 s: ele não quica enquanto ela estiver lá. Bolinha que bate nela: ela pega e sai correndo; o Tiro persegue (~2 s) | esperar descer ou atirar antes de ela chegar | tocar nela: susto e ela sai (1 toque a cada 4 s) |
| **Varal** | cortina de roupinhas no meio, andando de lado; barra direto e quique | passar pelos vãos | derrubar uma roupa abre o vão por 5 s |
| **Cata-vento** | suga e desvia a bolinha que passa a ≤ 40 u para o lado em que gira | desviar da faixa de vento desenhada | mirar nele para acertar o que está ao lado (seta mostra) |
| **Gatinho** | espia na cerca 1 s, corre para a bolinha caída ou para o Tiro voltando e rouba; o Tiro persegue | tocar nele antes de chegar | acertá-lo de leve: larga um presente |
Presença: a partir do nível 2 há sempre um perigo em ação em ≥ 50% do tempo; nível 5+ ≥ 70%; nível 9–10 dois juntos.
Nunca bloqueiam tudo: sempre existe um alvo bom livre, e o trampolim fica livre ≥ 55% do tempo.
Níveis: 1 aprender · 2 galinha · 3 trampolim anda · 4 varal · 5 trenzinho rápido · 6 dois quiques até a estrela · 7 cata-vento · 8 gatinho ·
9 galinha e gatinho juntos · 10 tudo junto.

Na tela:
- Perigo tem contorno vermelho-coral suave e pulsante, e uma plaquinha "!" coral quando entra ou vai agir. Alvos nunca usam vermelho em volta.
- **A mira avisa:** se o caminho bate num perigo, anel e pontilhado ficam vermelhos a partir dali, com um X pequeno no ponto da batida. Cata-vento: a mira mostra o desvio.
- Galinha no trampolim: a lona afunda com ela, e o aro dourado apaga (fica cinza).
- Vento do cata-vento: faixas brancas curvas indo para o lado que empurra.
- Quando pega: tremidinha, combo quebra em pedacinhos, "Ops!" e o bicho foge com a bolinha bem visível, maior que o normal na boca/bico.
- Primeira vez de cada perigo: 1 parada curta com uma frase ("Galinha no trampolim! Toque nela!"), uma vez por save.

## 14. Qualidade de imagem e animação no nível do passeio (pedido do Vitor, 22/12/2026)
"Eu achei que a qualidade das imagens, a animação ficou melhor no de pular." Causas vistas lado a lado: fundo com listras e grama
texturizada que briga com os brinquedos; Tiro descabelado, com poucos quadros e poses que trocam aos saltos; bichos e brinquedos deslizando.

Fontes novas em `tools/art/bolinha_v3/fonte/` (fundo transparente, menos os fundos):
| Arquivo | Grade | Quadros, na ordem de leitura |
|---|---|---|
| `fundo3.png` 1152×2560 | cena | substitui o fundo atual (`fundo2.png` foi estudo, não usar) |
| `tiro2_frente.png` | 4×2 | galope vindo, bolinha JÁ na boca: `front_0..7` |
| `tiro2_costas.png` | 4×2 | galope indo: `back_0..7` |
| `tiro2_lado.png` | 4×2 | galope de lado (direita): `side_0..7` |
| `tiro2_poses.png` | 4×4 | L1 sentado de costas, rabo: `watch_0..3` · L2 `jump_0..3` · L3 `ready_0, ready_1, happy, dizzy` · L4 `butterfly, scratch_0, scratch_1, flop` |
| `bichos2.png` | 6×3 | L1 `hen_walk_0..5` · L2 `cat_run_0..5` · L3 `hen_sit_0, hen_sit_1, hen_scare_0, hen_scare_1, hen_flee_0, hen_flee_1` |
| `brinquedos2.png` | 3 linhas | L1 `duck, duck_quack, duck_squash, wheel` · L2 `loco, wagon_pink, wagon_blue, rider_up, rider_down` · L3 `bear, bear_squash, bear_tall, balloon, balloon_squash, balloon_burst` |

Regras de animação (as mesmas que fazem o passeio parecer fluido):
1. Recorte com a MESMA escala por folha e pés na mesma linha; cabeça sem pular de lado entre quadros (alinhar pelo centro do corpo).
2. Quadro escolhido pela DISTÂNCIA percorrida (pata não patina), 14 a 18 quadros/s no galope; indo e vindo na diagonal usa `side` quando o
   movimento lateral domina, com troca só uma vez e na fase equivalente.
3. Todo movimento tem aceleração, freada e um pouco de antecipação/achatamento; nada começa ou para de uma vez. Posição interpolada entre passos.
4. Rodas são peças separadas e giram pela distância; corpo do pato/vagão balança por cima delas; passageiro acena.
5. Cada acerto: achata (`*_squash`) 0,08 s, estica, volta com mola. Balão estoura com `balloon_burst`.
6. Sombra macia sob tudo, que encolhe com a altura. Brinquedos do fundo levemente mais claros (ar), sem perder contorno.
7. Imagens ≥ 2× o tamanho na tela, filtro suave com mipmaps; nada borrado nem serrilhado em 412×915.
8. Fundo vivo: nuvens andando devagar, bandeirinhas e folhas balançando de leve, uma ou duas borboletas. Desliga em Menos animação.
9. Peças antigas que continuam (blocos, trampolim, varal, cata-vento, presente, estrela, boia, bola) ganham contorno/saturação iguais aos novos.

## 15. Vontade de jogar mais: coleção de bolinhas, barra de nível e desafio do dia (aprovado pelo Vitor, 22/12/2026)
"Gostei da ideia. E principalmente das bolinhas." As bolinhas são só enfeite: NUNCA mudam física, pontos ou semente.

### Coleção (`yard_ball.json → skins`, 8 bolinhas; arte `fonte/bolinhas.png`, grade 4×2 nesta ordem)
| id | Nome | Como ganha | Rastro no ar |
|---|---|---|---|
| `red` | Vermelhinha | desde o começo | branco |
| `tennis` | Tênis | nível 3 | verde-limão |
| `watermelon` | Melancia | 3 desafios do dia | sementinhas |
| `rainbow` | Arco-íris | nível 5 | arco-íris |
| `star` | Estrelinha | nível 7 | estrelas |
| `ladybug` | Joaninha | 8 desafios do dia | bolinhas pretas e vermelhas |
| `gold` | Dourada | nível 10 | brilho dourado |
| `galaxy` | Galáxia | mestre: `master_score` pontos no nível 10 | roxo com planetinhas |

Posse é DERIVADA (nível, nº de desafios, `week.play.ball_master`), sem lista no save; escolhida em `week.play.ball_skin` (inválida = `red`).
A bolinha escolhida aparece em TODO lugar: boia, voo, chão, boca do Tiro (frente, lado, costas), bico/boca dos bichos, bolona, festa, menu.
Nos quadros `front_*` a bola vermelha pintada vira um furo (a região dela fica transparente) e a bolinha é desenhada ATRÁS do quadro,
centrada no furo e um pouco maior: a boca cobre a borda de cima sozinha. Sem brilho vermelho sobrando.

### Barra de nível (`week.play.ball_xp`, 0–99)
Partida completa: 3 patinhas = sobe na hora (barra volta a 0); 2 = +50; 1 = +15 (só com 5 acertos ou mais). Chegou a 100, sobe um nível e zera.
Nunca desce. No nível 10 não há barra: vira "Mestre" com a meta de `master_score`. Moedas de subir continuam (3 × nível novo).

### Desafio do dia (um, junta em quantas partidas quiser)
Sorteado pelo dia + `taste_seed`, só entre o que o nível já tem: `bounce` 6 quiques com acerto · `balloon` 6 balões · `duck` 6 patinhos ·
`star` 2 estrelas (nível em que há estrela) · `hen` espantar a galinha 3 vezes (2+) · `catch` 2 bolinhas no ar pelo Tiro · `wish` 3 pedidos.
Contagem vem do `replay`, nunca da tela. Prêmio: 10 moedas + 1 selo (`week.play.ball_seals`). Vira no mesmo relógio do dia do jogo (6h),
fica congelado no dia em que foi sorteado; relógio atrasado não reabre. Partida a dois também conta.

### Mestre e foto
Passar de `master_score` no nível 10 (calibrar: robô bom consegue em ~1 de cada 4) grava `ball_master` e dá a Galáxia.
Chegar ao nível 10 tira a foto `p_ball_king` "Rei das bolinhas" no Álbum (evento novo `ball_level`, `when: {ball_level: 10}`; imagem
`fonte/foto_mestre.png` → 768² em `ui/album/illustrated/`), seção de brincadeiras se existir.

### Telas
- **Cartão da Bolinha no quintal:** bolinha escolhida como ícone, "Nível N" + barrinha, "Hoje: 6 balões · 2/6" (ícone + n/m, ✓ quando pronto) e
  botão redondo "Bolinhas" (≥ 44 px, selo quando há bolinha nova não vista).
- **Coleção:** janela `FrameCard`/`PurchaseCard`, grade 4×2, bolinha grande girando devagar em cima com nome; tocar numa que tem = usar na hora
  (contorno dourado); na que falta = sombra escura + "Chegue ao nível 5" / "Desafios do dia: 1/3".
- **Fim da partida**, em ordem: patinhas, pontos (e "Faltaram 80 para a 3ª patinha" se faltou ≤ 20%), barra enchendo animada (com o nível dos dois
  lados), desafio do dia se avançou, prêmios. Subiu: faixa "Nível 5: Olha o trenzinho!". No máximo 1 linha de texto por assunto; cabe em 360×780.
- **Bolinha nova:** depois da barra, a bolinha pula para o meio, gira com brilho, nome e botões "Usar" (verde) e "Depois". Uma por vez.
- Menos animação: tudo aparece pronto.

**Regra feita (23/12/2026), telas à parte.** `master_score` = 2100 (robô bom no nível 10: 75% das partidas abaixo de 2099).
Partidas médias do nível 1 ao 10, antes → depois da barra (robô): bom 9,6 → 9,4; médio 28 → 18; distraído trava no 9 → 14;
metralhadora trava no 1 → 60. Foto `p_ball_king` em "Primeiras vezes" (53 fotos). Saves já no nível 10 ganham a foto na
próxima partida. DEV → Praça: "Ganhar todas as bolinhas" e "Novo desafio do dia".

## 16. A FORÇA MANDA NA DISTÂNCIA (o Vitor jogou, 23/12/2026; vale sobre 2, 3, 8, 9 e o que 13 diz do trampolim)
"Praticamente eu só tenho que jogar no trampolim. E no trampolim eu não consigo mirar se vai mais longe, um pouco mais perto. Ficou meio
travado... tem que deixar regular pra chegar até mais lá longe." Causa: `aim.pull` parava em z 2,1, tinha trechos em que puxar mais quase não
mudava nada, a mira grudava nas fileiras e o fundo só existia pelo trampolim, com destino fixo.

### Mira
- Puxada de 14 a 130 u cobre o campo INTEIRO, de z 0,75 a 3,25, sem degrau nem trecho morto: cada u de puxada move o anel o mesmo tanto NA TELA
  (linear em y de tela, não em z). Direção lateral como hoje. O anel nunca gruda; anda liso junto com o dedo, também de volta.
- Voo direto a qualquer distância: 0,5 s perto a 0,85 s no fundo; arco mais alto quanto mais longe.
- **Cai e rola:** ao cair, a bolinha rola um pouco para a frente (z +0,35, 0,25 s) e acerta o que estiver no caminho. Vale um alvo entre z −0,15 e
  z +0,35 do ponto da queda e na largura dele. Curto um pouco ainda acerta; longo demais passa por cima. É isso que dá graça à força.
- A previsão mostra o alvo que será atingido (contorno claro nele, anel verde) já contando o movimento dele. Nada mais ajuda.
- Voo direto para o fundo passa por cima do meio: só o varal (altura) e o cata-vento (vento) mexem nele, com o aviso da mira de hoje.

### Pontos e combo
Perto 20, meio 35, fundo 60 (blocos, urso, balão etc. ajustam em torno disso). Combo sobe a cada acerto seguido de QUALQUER tipo e
errar zera. Tem de valer a pena variar: o pedido do Tiro e as ondas pedem alvos em distâncias diferentes, com pelo menos um alvo bom em
cada fileira o tempo todo.

### Trampolim = bônus
- Existe só em algumas ondas (nível 3+, no máximo 1 de cada 3), um só, na fileira do meio, pequeno e andando. Nenhum objetivo depende dele.
- Acertou: a bolinha sobe alto e cai sozinha no melhor alvo do fundo (estrela, presente ou balão, o mais valioso), valendo o DOBRO. É prêmio
  por pontaria, então não há o que mirar depois. A mira mostra o salto inteiro com brilho dourado.
- Sai o "dois quiques". Estrela e presente podem ser acertados direto, com a força certa.
- No robô bom, trampolim ≤ 25% dos pontos; no médio ≤ 15%.

### Perigos sem depender do trampolim
- **Galinha:** passeia pela fileira de perto ou do meio, para e cisca NA FRENTE de um alvo bom; bolinha que cai ou rola nela é levada. Tocar espanta.
  Só senta no trampolim nas ondas em que ele existe.
- Varal, cata-vento e gatinho como estão.

### Níveis (texto do nível)
1 "Puxe mais para ir longe!" · 2 galinha · 3 trampolim bônus · 4 varal · 5 trenzinho · 6 estrela lá no fundo, andando · 7 cata-vento ·
8 gatinho · 9 galinha e gatinho · 10 tudo junto. Dificuldade = velocidade e tamanho dos alvos, não mira escondida.

### Tutorial (3 passos, sem prender)
"Puxe e solte!" (alvo perto) → "O Tiro busca!" → "Puxe mais para ir longe!" (balão no fundo; a mãozinha puxa mais) → "Agora é com você!".

### Metas do robô (iguais às de antes, 3 patinhas médio/bom nos níveis 1/5/10: 65/40/18 e 95/80/50)
Distribuição dos acertos do robô bom: perto 20–35%, meio 30–40%, fundo 30–45%. Metralhadora (mesma força sempre) ≤ 45% do médio.
Tempo sem poder jogar: mediana ≤ 1,9 s, fundo ≤ 2,5 s. Recalibrar cortes, `master_score` e desafio `bounce` (vira `far`: "5 no fundo").
Quem já tem nível, barra, selos e bolinhas mantém tudo; recorde recomeça (`ball_v` 4).

### 16.1 Pedido do Tiro fica até cumprir (o Vitor, 23/12/2026)
"Gostei da ideia de ter que acertar 3 coisas específicas, porém acho que está muito rápido que muda."
- O pedido NUNCA troca por tempo nem por onda: só quando é cumprido. A contagem (1/3) nunca se perde. O próximo entra 1,5 s depois do prêmio.
- O tipo pedido está sempre em campo, com pelo menos um alvo livre e alcançável; ao trocar de onda a cena nova também o traz
  (tipos que só existem em algumas ondas não são pedidos). Na festa o pedido continua valendo se o tipo existir nela, senão fica guardado.
- Partida com 2 ondas de 18 s em vez de 3 de 12 s (+ festa): menos troca, mais tempo para mirar. A troca de onda é suave: o que é do
  pedido fica, o resto sai e entra aos poucos.
- Prêmio maior, é o centro da partida: 1º pedido 60, 2º 90, 3º em diante 120 (sem multiplicador). Médio cumpre 2 por partida, bom 3 a 4.
- Tela: plaquinha maior (ícone 34 u), os 3 lugares como bolinhas que se enchem com o próprio desenho, brilho no alvo pedido em campo
  (contorno claro pulsando devagar), e no terceiro acerto uma festa curta: "Isso!" + pontos voando ao placar. O pedido novo entra com um
  pulinho e fica grande por 1 s no meio antes de ir para o lugar.

**Motor feito (23/12/2026), ajustes sobre o texto acima.** Pontos por fileira 28/42/52 (em torno de 20/35/60, que deixava o robô
só no fundo). O trampolim some 9 s depois de usado e tem 40–46 de largura. O erro pego no ar também zera o combo
(`catch_reach` 0,46, porque a bolinha rola). Volta: 1,3 / 1,75 / 2,35 s por fileira. Cortes em `levels[].paws`; `master_score` 2950.

### 16.2 O Tiro corre como filhote (o Vitor, 23/12/2026)
"Só estou achando o Tiro muito rápido, aí ficou estranho." Hoje a volta inteira leva 1,3/1,75/2,35 s (perto/meio/fundo).
- Volta inteira 1,8/2,5/3,3 s, com arrancada e freada; teto 4,0 s (roubada 4,6). Nunca acima de ~70% da velocidade de antes em nenhum trecho,
  inclusive ao pegar no ar, perseguir ladrão e com a torcida (o toque acelera 20%, não 30%).
- Patas no ritmo do movimento: galope 10 a 13 quadros/s no máximo; perto da boia ele desacelera e dá os últimos passos em trote.
- Para não virar espera: ondas de 15 s (partida ~35 s; até 31/12/2026 eram 22 s e ~50 s) e **mirar adiantado**: enquanto ele volta já dá para puxar e ver a mira inteira;
  a bolinha chega, encaixa no elástico e aí é só soltar. Soltar antes de ela chegar não joga nada, só recolhe o elástico.
- Metas: 17 a 22 arremessos por partida, mesmas patinhas por perfil (recalibrar cortes, `master_score` e desafio se preciso).

**16.2 feito (23/12/2026).** Corrida em `yard_ball.json → run` (330 u/s, 396 com a torcida, arranque 1300 u/s², trote 90), na
tela; voltas 1,8/2,5/3,2 s, ondas de 22 s. O pegar no ar não teleporta mais. Fileira do meio 36 pontos; cortes e `master_score`
(2200) recalibrados. Cada bicho expõe `speed` (u/s) para a tela escolher galope ou trote.

## 17. ENCOSTOU, ACERTOU + PEDIDO CLARO (o Vitor, 23/12/2026; vale sobre 16 "Cai e rola" e a tela de 16.1)
"O ponto de colisão está muito difícil, várias vezes a bolinha passou pelo obstáculo. E o balão pode ser qualquer cor, né? As pessoas vão
tentar acertar o da cor que está pedindo."

### 17.1 Colisão (motor)
Causa: só contava a QUEDA no chão (z −0,15/+0,35 da fileira) e a largura quase seca. O balão é desenhado a 44+ u do chão: quem põe o anel em cima
do desenho dele passa do limite e a bolinha atravessa. No voo, nada além de varal e vento existia.
- **O que a bolinha encosta na tela, ela acerta.** No voo e na rolagem, ao cruzar a distância de cada fileira (1, 2, 3), compara a bolinha (centro x, altura h,
  raio de verdade do desenho) com o corpo DESENHADO do objeto (largura e altura vistas, balão com o barbante). Tocou = acerto ali, na hora e na altura do toque; a bolinha
  não segue além. Vale o primeiro do caminho (torre alta na frente segura a bolinha; passar por cima só se passa visivelmente por cima).
- **Generoso com alvo:** folga lateral = raio da bolinha + ~8 u (níveis 1–2: +14; nunca menos que hoje) e altura + ~8 u. Quem põe o anel em cima de QUALQUER parte do
  desenho (inclusive a metade de cima de urso e balão no fundo) acerta. Caiu um pouco curto: rola até 0,5 em z. Entre fileiras quase não sobra buraco.
- **Justo com perigo:** varal, galinha e gatinho batem quando o desenho da bolinha encosta de verdade (folga ≤ 4 u), nunca atravessam nem pegam de longe.
- A locomotiva também é acerto (pontos de vagão, apita, balança e continua andando).
- Dois alvos encostados: vale o mais perto do centro; empate, o do pedido.
- A mira usa a MESMA conta: alvo aceso = alvo que vai ser acertado. Sem surpresa na chegada.
- Prova: uma partida medida conta "a bolinha encostou no desenho e não acertou". Hoje e depois; meta 0.
- Recalibrar cortes de patinha: 3 patinhas médio 65/45/25 e bom 95/85/65 nos níveis 1/5/10 (mais fácil acertar NÃO pode virar passeio para o bom).

**17.1 feito no motor (23/12/2026):** conta única `Run.contact` (mira e voo) com os corpos desenhados em `yard_ball.json → bodies`; o voo e a rolagem (até 0,5) param no primeiro contato; a locomotiva vale um vagão (evento `toot`); varal/cata-vento/galinha só quando o desenho encosta (galinha fugindo não pega). Medida: o jogador "mira no desenho" foi de 26/21% para 91/81% nos níveis 1/5. Patinhas (2 e 3) 700/1200 nos níveis 1–5 até 1100/1950 no 10; mestre 3300.

### 17.2 Pedido (tela)
- Placa: à esquerda o desenho do GRUPO, grande e colorido; à direita o nome em cima e os 3 lugares embaixo.
  Balão = cacho com os três (rosa, azul e amarelo) e "Qualquer balão". Blocos = torrinha com três peças diferentes e "Bloquinhos". "Ursinhos", "Patinhos".
- Lugar vazio é só um círculo claro (sem desenho apagado). Lugar cheio mostra O QUE foi acertado, na cor certa (balão azul estourado = balão azul).
- Quando o pedido entra, fica ~1,2 s grande no meio e TODOS os alvos que valem dão um pulinho juntos com um anel dourado, de todas as cores.
  Enquanto o pedido dura, todos os que valem mantêm o brilho atual.
- Texto ≥ 12 px, uma linha, sem cobrir o placar; plaquinha cabe em 360 px também na Bolinha a dois.

**Escolha entre vizinhos (23/12/2026).** Vale o alvo que a bolinha mais encosta no desenho (no balão, o próprio balão antes do barbante);
quase empate (3 u), o do pedido; balão escondido atrás de outro alvo encostado perde para quem está na frente. Corpos: galinha 37 de meia largura,
patinho desde o chão, barbante do balão só até -32. Alvo acertado em cheio ganha do
perigo em que a bolinha só raspa. Varal e cata-vento só batem depois de aparecer inteiros na troca de cena.

## 18. NÍVEIS 6 A 10 MAIS DIFÍCEIS SEM IRRITAR (o Vitor aprovou, 23/12/2026; vale sobre 16 "Pontos" do nível 6 em diante)
Medido: tirar folga de acerto traz de volta o "passou e não acertou" (não fazer); só diminuir pune quem joga pior. A mistura é a melhor.
**Níveis 1 a 5 não mudam em nada** (velocidade, tamanho, pontos, cortes). A folga de acerto (17.1) também não muda em nível nenhum.

- **Mais movimento:** velocidade dos alvos +8/15/22/28/35% nos níveis 6/7/8/9/10; o fundo anda mais perto do ritmo do meio (`far_scale` por nível, 0,5 → 0,75).
  Movimento sempre liso e previsível, sem mudar de direção de surpresa; a mira continua prevendo certo.
- **Um pouco menores:** tamanho 0,98/0,96/0,94/0,91/0,88. Encolhe o DESENHO e o CORPO juntos, com o pé no mesmo chão (nunca só o corpo). Perigos e trampolim não encolhem.
- **Pontos pela dificuldade (nível 6+), não pela distância:** parado e grande vale pouco, andando ou pequeno vale mais. Partida: bloquinho 15 perto/20 meio/30 fundo,
  urso 30, vagão e locomotiva 30, patinho 40, balão 50, presente 70, estrela 120. O motor pode ajustar ±20% pelo que o robô mostra ser difícil de verdade.
- **Alvo dourado (nível 6+):** um por vez, entre os que ANDAM (balão, patinho, vagão, urso que anda), vale o DOBRO. Fica dourado até ser acertado ou sair de cena;
  outro aparece ~2 s depois, longe do último. Nunca escondido atrás de outro ao aparecer. A estrela já é dourada por natureza e não acumula.
- **Tela:** o dourado precisa ser diferente do brilho branco do pedido: contorno dourado grosso, estrelinhas girando em volta e a plaquinha "×2" (≥ 14 px) em cima.
  Pedido e dourado podem ser o mesmo alvo e os dois sinais aparecem. Ao acertar, estouro dourado e o número maior. Texto do nível 6: "Dourado vale o dobro!";
  na primeira vez, dica curta uma vez só. Menos animação: sem girar.
- **Metas (3 patinhas, ≥ 40 partidas por medida):** bom 85/80/72/66/60% e médio 38/33/28/22/18% nos níveis 6/7/8/9/10. Acerto do médio ≥ 68% e "mira no desenho" ≥ 72% em todos.
  Quem só atira no alvo mais fácil faz ≤ 65% dos pontos do bom. Recalibrar `paws` de 6 a 10 e `master_score` (bom chega nele em ~20% das partidas do nível 10).

**18 feito no motor (23/12/2026):** `size`/`faster`/`far_scale`/`gold`/`hard` por nível em `yard_ball.json`, `hard_points`, `gold` (um por vez, à vista por 1,5 s); 3 patinhas em 1800/1900/2000/2200/2000 nos níveis 6–10, mestre 3400. A meta do bom no nível 10 (60%) não cabe junto com a do médio (18%): o bom fica em ~79%. Testes em quatro partes (`yard_ball_test`, `_bots_`, `_state_`, `_levels_`).
