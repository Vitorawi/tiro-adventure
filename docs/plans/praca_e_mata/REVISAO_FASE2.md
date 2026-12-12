# Revisão da Fase 2 (Praça e mata) — Parte A: capítulos 12, 13 e 14

Desenho de 11/12/2026, pedido pelo Vitor depois de jogar no celular: "fico solto", "abre tela demais",
"o jogo fica demais no minijogo do Passear junto" e "o tutorial do passeio está errado".
**Estado: FASE 1 (só desenho).** Nada do jogo foi alterado; o único arquivo novo fora deste doc é a
medida `game/tests/praca_screens.gd` (não é teste; grava `build/praca_screens.txt`).
A Parte B (capítulos 15–17 e a passada final) fica para outra sessão; o que ela herda está na seção 9.

Princípios (iguais aos da primeira semana, ver `CLAUDE.md`):

1. Um toque leva a no máximo UMA tela.
2. O jogador sempre sabe o próximo toque (pílula do passo + mãozinha, nunca as duas brigando).
3. O minijogo do Passear junto é obrigatório só na primeira ida à Praça e na Trilha (o Mirante é da Parte B).
4. O passeio junto é ensinado primeiro; os dois jeitos só depois.
5. Tela grande só para crescer e fim de capítulo; passo concluído = ✓/aviso pequeno; "Novo!" nunca sozinho.
6. Nada repetido: uma ideia é dita uma vez, por um personagem, num lugar.

---

## 1. Como foi levantado

- **Código lido:** `scenes/main/main.gd` (`_announce`, `_on_quest_completed`, fila modal, `leash_walk_finished`),
  `Places.open_npc/open_leash/unlock_view`, `ProgressionUi.npc_introduction/npc_view/claim_quest_fx`,
  `WeekTutorial._pick/_locate/_special_target`, `WalksUi._walk_card/_frame`, `LeashWalk` (tutorial e fim),
  `WorldSelector._choose`, `GameState` (`talk_to`, `greet_friend`, `calm_friend`, `leash_walk_finish`,
  `skip_leash_walk`, `_gain_courage`, `_note_route`, `new_unlocks`), `quests.json`, `week_tutorials.json`,
  `courage.json`, `leash.json`, `friends.json`, `walks.json`, `worlds.json`.
- **Medida rodada:** `game/tests/praca_screens.gd` (headless). Faz `dev_start_teething`, conclui cada passo
  principal até o capítulo 14 e, a cada passo, imita o `_announce` (capítulo / "Novo!" / cerimônia) e lista as
  lições tardias que a `WeekTutorial` apresentaria. Resultado bruto em `build/praca_screens.txt`.
  Ela mede o que o jogo abre **sozinho**; as telas abertas **por toque** (conversa, menu, bandeja, resultado)
  vêm da leitura do código e estão marcadas "(código)" abaixo.
- **Ainda não medido:** toques reais num aparelho. O roteiro de celular fica para a Fase 2.

## 2. Roteiro de HOJE (do `dev_start_teething` ao fim do capítulo 14)

Legenda: **T** = toque; **[auto]** = o jogo abre sozinho (medido); **(código)** = lido no código.

### Capítulo 12 · A coleira (4 passos)

| # | Passo | O que o jogador vê | Mão / texto | Toques | Onde se perde |
|---|---|---|---|---|---|
| 0 | Crescer! (fim do 11) | cerimônia (marco) + **[auto] folha "Novo!" (Diárias e Semanais)** depois dela | — | 1 (fechar) + 1 | Duas telas seguidas; "Diárias/Semanais" não tem nada a ver com a coleira |
| 1 | `park_leash` Pôr a coleira | pílula "Pôr a coleira no Tiro"; **[auto] lição `leash_on`** | Mão: `BagTab` "Trouxe uma coleira só dele! Abra a Mochila." → `Item_first_leash` "Aqui está a coleira. Toque nela." → `GiveGrowth_first_leash` "Toque em Dar para pôr a coleira no Tiro." | 3 | Ao concluir sai **[auto] folha "Novo!" Nina** (a Praça ainda nem abriu: o ícone leva a um lugar trancado) |
| 2 | `park_first_walk` Passear junto até a Praça | **[auto] lição `leash_go`** (mão em `MapTab` → `MapButton` → `WorldCard_park`); o "Ir" da pílula começa o passeio direto (código) | "Agora vamos passear! Toque em Mapa." / "Toque aqui para escolher o lugar." / "A Praça está quase aberta! Toque nela para passear junto até lá." | 3 (mão) ou 2 (pílula → Ir) | Dois caminhos para o mesmo lugar; a mão manda por 3 toques, a pílula por 2 |
| 2b | Minijogo (tutorial, 26 s) | 5 balões pausados: "Segure o dedo: ele vem para perto" / "Solte: ele vai explorar" / "Deixe ele cheirar!" / "Segure agora!" / "Chegamos na Praça!" + Pular + Terminar | — | ~8 | — (já corrigido na sessão anterior) |
| 2c | Fim do passeio | **cartão de resultado** (`WalkResultSheet`, botão "Entrar na Praça") (código) **+ [auto] folha "Novo!" Praça** em seguida | — | 1 + 1 | **Duas telas dizendo "a Praça abriu"** (o cartão e a folha) |
| 3 | `park_meet_nina` Uma amiga na Praça | **[auto] lição `park_open`** (mão `MapTab` → `MapButton` → `WorldCard_park` → `@npc_nina`: 4 passos, 3 inúteis se o jogador já entrou pelo cartão) | "A Praça abriu! Toque em Mapa." … "Lá vai conhecer a Nina. Toque nela!" | 1–4 | Mão manda abrir o Mapa estando na Praça |
| 3b | Conversa da Nina | folha de apresentação com **3 falas** (Continuar, Continuar, Vamos!) e entrega automática do passo (código) | "Oi! Eu sou a Nina, e essa bagunceira é a Pipoca." / "Que yorkshire mais lindo! Passeio todo dia deixa qualquer cachorro feliz." / "Aparece sempre que quiser. A Pipoca vai adorar um amigo!" | 3 | 3 telas de papo para dizer quase nada; não diz o que fazer a seguir |
| 4 | `park_more_walks` Mais uma volta | pílula "Passear junto na Volta na praça ×2 + Curioso"; **[auto] lição `leash_panel`**: mão primeiro em `StartWalk_park_loop` ("Aqui ele passeia sozinho: volta depois e traz menos.", **toque avança**) e só depois em `LeashGo_park_loop` | "Aqui você vai junto: mais coragem, experiência e achados pelo cheiro. Se cansar no meio, toque em Terminar…" | 2 passeios × (menu + minijogo 50 s + cartão) | **O erro do Vitor:** a primeira mão e o botão de baixo/da esquerda são o "Deixar passear"; quem toca ali não faz o junto e o passo não anda |
| 4b | Curioso | **[auto] lição `courage_bar`** (mão em `CourageStrip`) | "Cada degrau abre um caminho novo." | 1 | Só aparece com o menu aberto |
| 4c | Fim do 12 | **[auto] cartão de capítulo** (1 novidade: Rua das flores) | — | 1 | — |

**Resumo cap. 12:** 7 telas/avisos abertos sozinhos (medido) + 3 páginas de papo + 3 cartões de resultado
(1 de tutorial + 2 de volta) + 2 aberturas do menu de passeios + 3 minijogos de passeio (1 curto + 2 de 50 s)
≈ **18 janelas e ~35 toques** para 4 passos.

### Capítulo 13 · A Pipoca (4 passos)

| # | Passo | O que o jogador vê | Mão / texto | Toques | Onde se perde |
|---|---|---|---|---|---|
| 1 | `park_pipoca` Amiga da Pipoca | pílula "Concluir Amiga da Pipoca"; **o "Ir" abre o menu de Passeios na Volta na praça** (`go: leash park_loop`) | — | — | O passo é "tocar na Pipoca e fazer carinho no Tiro", mas o "Ir" manda passear. Sem lição própria |
| 1b | Encontro (código) | toque na Pipoca → bandeja de amigo (`FriendUi.tray`), aviso "Conheceu a Pipoca!"; Tiro treme com "!" (`ShyMark`), mão `@tiro`; toque no Tiro → aviso "O Tiro relaxou perto da Pipoca" + balão | — | 3 | OK, mas só se o jogador achar a Pipoca sozinho |
| 1c | **[auto] folha "Novo!"** (Amigos, Treino, Nossa praça, Truques: 4 itens) | — | — | 1 | Quatro lugares novos numa folha que o passo seguinte nem usa |
| 2 | `park_duo` Brincar com a Pipoca | **[auto] lição `duo`** mão em `PlayDuo_pipoca` (mas a bandeja da Pipoca ainda não abriu: a mão só aparece depois do 1º toque) | "Brinque de bolinha com a Pipoca." | 1 + minijogo da bolinha | Mão aponta um botão dentro de uma tela fechada |
| 3 | `park_talk` Fala, Tiro! | pílula; "Ir" → Nina → serviço Treino → `TrickTraining` (3 acertos) | — | ~6 | **[auto] folha "Novo!" Truques** logo depois |
| 4 | `park_flowers` Rua das flores | "Ir" abre o menu com a rota em destaque (código) | — | 3–4 | Aqui o passo aceita junto OU deixar, mas ninguém explicou isso |
| 4c | Fim do 13 | **[auto] cartão de capítulo** (1 novidade: pet shop) | — | 1 | — |

**Resumo cap. 13:** 4 telas sozinhas + 1 lição, ~3 bandejas/menus por toque ≈ **9 janelas, ~18 toques**.

### Capítulo 14 · A trilha (5 passos)

| # | Passo | O que o jogador vê | Mão / texto | Toques | Onde se perde |
|---|---|---|---|---|---|
| 1 | `trail_fred` Conhecer o Fred | "Ir" → `friend:fred` | — | 2–3 | **[auto] folha "Novo!" Guia** em seguida |
| 2 | `trail_guide` Além do portão | Guia sem apresentação; conversa (código) | — | 2–3 | Sem mão |
| 3 | `trail_walk` Passear junto pela Trilha | **[auto] lição `trail`** mão em `@trail` (o portão). Tocar no portão abre o menu com os DOIS botões; o "Ir" da pílula também abre o menu (só o 1º passeio começa direto) | "A trilha começa aqui. Toque no portão." | 2 + minijogo 50 s + cartão | **Mesmo erro do Vitor:** menu com "Deixar" ao lado de "Passear junto"; deixar não abre a mata |
| 3b | Fim do passeio | cartão de resultado **+ [auto] folha "Novo!" Natureza** | — | 2 | Duas telas "a mata abriu" |
| 4–5 | Madeira e pedrinhas | "Ir" → Natureza com seta | — | ~6 | OK |
| 5c | Fim do 14 | **[auto] cartão de capítulo** (1 novidade: passeio ao pôr do sol) | — | 1 | — |

**Resumo cap. 14:** 4 telas sozinhas + 1 lição + 1 minijogo + resultados ≈ **9 janelas, ~16 toques**.

### Contagem de hoje

| | Cap. 12 | Cap. 13 | Cap. 14 | Total |
|---|---|---|---|---|
| Abertas SOZINHAS (medido, por onde o script as viu) | 7 | 4 | 4 (+1 que é o cartão do 14, já no "cap 15") | **16** = 7 "Novo!" + 6 lições + 3 cartões de capítulo |
| Abertas por toque (código): papo, menu, resultado, bandeja | ~11 | ~5 | ~5 | **~21** |
| Minijogos de passeio obrigatórios | 3 | 0 | 1 | **4** |
| Janelas por capítulo (sozinhas + por toque) | ~18 | ~9 | ~9 | **~36** |

Observação do script: ele conta o capítulo no momento do aviso, por isso o "Novo!" que sai ao concluir o
último passo de um capítulo aparece no capítulo seguinte (ex.: o cartão do capítulo 12 aparece em "cap 13").
O total (16) é o que vale.

**Pilhas que o Vitor descreveu, confirmadas:** (a) fim do passeio = cartão de resultado + "Novo!" do mundo;
(b) `park_pipoca` + "Novo!" de 4 lugares; (c) coleira + "Novo!" Nina; (d) lição de mão em cima de passo que
já tem o "Ir"; (e) menu de passeios com "Deixar" em destaque no passo que exige junto.

## 3. Causas, uma por uma

1. **"Novo!" fora de hora.** `_announce` abre uma folha "Novo!" a cada quadro com novidade nova (7 vezes). A
   regra "nenhuma quando o próprio passo já leva até lá" não existe no código.
2. **Resultado + "Novo!".** `leash_walk_finished` enfileira o cartão de resultado e em seguida `_announce`,
   que abre "Novo!" do mundo que o próprio cartão já oferece com "Entrar".
3. **Lições redundantes.** `leash_go` e `park_open` mandam abrir o Mapa; a pílula e o cartão de resultado já
   levam ao mesmo lugar. `courage_bar` e `duo` apontam para dentro de telas ainda fechadas.
4. **Passo "Pipoca" e "Ir" errado.** `park_pipoca.go = leash: park_loop`; na Fase 1 do plano a Pipoca se
   encontrava dentro do passeio; hoje se encontra na Praça (commit "Pipoca: carinho no encontro").
5. **`open_leash`** só começa direto o passeio do tutorial (`leash_tutorial_pending`). A Trilha e a Volta na
   praça abrem o menu com "Deixar" visível. `leash_panel` ainda manda tocar em `StartWalk_park_loop` primeiro.
6. **`park_more_walks`** obriga 2 passeios junto só para juntar coragem 6; a coragem do passeio é a única fonte
   grande (5, uma vez por período), por isso o jogador "fica no minijogo".

## 4. Roteiro NOVO (capítulos 12–14)

Formato: **mão** = alvo exato (`nome do nó`) + texto do balão palavra por palavra (personagem entre
parênteses); **✓** = aviso pequeno do `Notice`; **tela** = janela/folha/cartão. Meta: nenhum toque abre mais de uma tela.

Mudanças de regra geral (valem nos três capítulos; ver seção 7):

- **"Novo!" só dentro do cartão de capítulo ou da cerimônia.** Entre um capítulo e outro, as novidades esperam
  (continuam "não vistas"); o cartão do fim do capítulo lista todas. Nenhuma folha "Novo!" solta na Praça.
- **"Ir" de passo que pede Passear junto começa o minijogo direto** (qualquer caminho, não só o tutorial).
- **Menu de passeios:** se o passo ativo pede `leash_walk:<rota>`, esse caminho mostra SÓ "Passear junto"
  (com mão); "Deixar" some e uma linha curta diz "Este passo pede passear junto". Outros caminhos ficam normais.
- **Aviso "Cap. completo" já leva o Ir do próximo passo** (já existe, `NextStepCard`).

### Capítulo 12 · A coleira (3 passos: coleira → Praça → Nina)

| # | Passo | Tela(s) | Mão (alvo → texto) | Toques |
|---|---|---|---|---|
| 0 | Crescer! | 1 (cerimônia, marco). As novidades (Diárias/Semanais) esperam o cartão do cap. 12 | — | 1 |
| 1 | `park_leash` | nenhuma (Mochila é a aba; ✓ ao entregar) | `BagTab` → (Laís) "Trouxe uma coleira só dele! Abra a Mochila." · `Item_first_leash` → "Aqui está a coleira. Toque nela." · `GiveGrowth_first_leash` → "Toque em Dar para pôr a coleira no Tiro." (**igual a hoje**) | 3 |
| 2 | `park_first_walk` | 1 minijogo + 1 cartão de resultado (sem "Novo!") | `NextStep` (pílula) → (Laís) "Agora vamos passear! Toque aqui." · `StepCardGo` → "Toque em Ir: vamos passear até a Praça." (a mão do Mapa sai; o Mapa continua funcionando: o cartão da Praça trancada começa o passeio) | 2 + minijogo + 1 (cartão: "Entrar na Praça") |
| 3 | `park_meet_nina` | 1 conversa da Nina (2 páginas) + 1 cartão de capítulo | `@npc_nina` → (Laís) "Aquela é a Nina. Toque nela!" | 1 + 2 páginas + 1 |
| — | Nina, página 1 | (mesma folha) | — | — |
| — | Nina, página 2 | (mesma folha) | — | — |

Falas da Nina (`npcs.json → nina.introduction`, de 3 para **2**):

1. "Oi! Eu sou a Nina, e essa bagunceira é a Pipoca. Que filhote lindo!"
2. "Passear junto dá coragem e ele acha coisas pelo cheiro. Sem tempo? Deixe ele ir sozinho: volta depois e traz menos." → botão "Vamos!"

(É aqui, **depois** do primeiro passeio junto, que os dois jeitos são ensinados: num balão da Nina, sem lição extra.)

Cartão do capítulo 12 ("A coleira", `progression.json` capítulo 12): prêmio 20 moedas (+15 que saem do
`park_more_walks`, ver seção 7) e a lista de novidades guardadas: Diárias, Semanais, Nina, Praça, Volta na praça.
**Total cap. 12: 2 telas grandes (resultado + cartão de capítulo) + 1 conversa + 1 minijogo; ~13 toques.**

### Capítulo 13 · A Pipoca (4 passos)

| # | Passo | Tela(s) | Mão (alvo → texto) | Toques |
|---|---|---|---|---|
| 1 | `park_pipoca` (Conhecer a Pipoca; carinho no Tiro) | 1 bandeja de amigo (já existe) | `@npc_dog_pipoca` → (Nina) "A Pipoca está ali! Toque nela." · depois do encontro: `@tiro` → "Ele ficou com vergonha. Faça carinho nele!" (já existe, `_sync_calm_cue`) | 3 |
| 2 | `park_duo` | 1 bandeja + 1 minijogo (bolinha a dois) | `@npc_dog_pipoca` → (Nina) "Agora brinque com ela. Toque na Pipoca." · `PlayDuo_pipoca` → "Bolinha para os dois!" | 3 + minijogo |
| 3 | `park_talk` | 1 conversa da Nina + treino (3 acertos) | `@npc_nina` → (Nina) "Vou ensinar o Fala. Toque em mim!" · alvo do serviço Treino na conversa (nome a confirmar na Fase 2) → "Toque em Treino." | 3 + treino |
| 4 | `park_flowers` | 1 menu de passeios (os dois botões) + (se junto) 1 minijogo + 1 cartão | **Lição `walk_menu`** (Nina, 2 passos): `CourageStrip` → "Cada degrau de coragem abre um caminho novo." (toque avança) · `LeashGo_flower_street` → "Junto rende mais coragem. Ou toque em Deixar: ele vai sozinho e volta em 5 minutos." | 3 (+ junto) |
| fim | Cap. 13 | 1 cartão de capítulo (novidades: Amigos, Treino, Nossa praça, Truques, Rua das flores, pet shop) | — | 1 |

O passo 4 é o único lugar onde o jogador vê os dois botões pela primeira vez (explicados antes pela Nina).
**Total cap. 13: 1 cartão de capítulo + 1 conversa + 1 menu; 2 minijogos curtos (bolinha e truque) + passeio à escolha; ~17 toques.**

### Capítulo 14 · A trilha (5 passos)

| # | Passo | Tela(s) | Mão (alvo → texto) | Toques |
|---|---|---|---|---|
| 1 | `trail_fred` | 1 bandeja de amigo | `@npc_dog_fred` (nome a confirmar) → (Nina) "Aquele é o Fred, o beagle. Toque nele!" | 2 |
| 2 | `trail_guide` | 1 conversa do Guia (sem apresentação separada) | `@npc_guide` → (Laís) "O guia da trilha está perto do mirante. Toque nele!" | 2 |
| 3 | `trail_walk` | 1 minijogo + 1 cartão de resultado (sem "Novo!") | `NextStep` → (Guia) "A trilha tem galhos que estalam. Toque aqui." · `StepCardGo` → "Toque em Ir: vamos passear juntos pela trilha." (o portão `@trail` abre o menu só com "Passear junto") | 2 + minijogo + 1 |
| 4 | `trail_wood` | nenhuma (seta do "Ir" sobre a madeira, que já existe) | — | 3 |
| 5 | `trail_pebbles` | nenhuma | — | 3 |
| fim | Cap. 14 | 1 cartão de capítulo (Guia, Natureza, pôr do sol) | — | 1 |

**Total cap. 14: 1 cartão de capítulo + 1 resultado + 1 conversa; 1 minijogo; ~14 toques.**

### Contagem do roteiro novo

| | Hoje | Novo |
|---|---|---|
| Telas/folhas abertas sozinhas | 16 (7 "Novo!" + 6 lições + 3 capítulos) | **3** (os 3 cartões de capítulo) |
| Folhas "Novo!" | 7 | **0** |
| Lições de mão (balões, não são janelas) | 6 | **9** curtas (≤ 2 frases), nenhuma sobre outra janela |
| Conversas só para falar | 3 páginas da Nina + Guia | 2 páginas da Nina; Guia só quando traz missão |
| Minijogos de Passear junto obrigatórios | 4 | **2** (Praça e Trilha) |
| Janelas por capítulo (12 / 13 / 14) | ~18 / ~9 / ~9 | **~5 / ~5 / ~4** |
| Toques por capítulo | ~35 / ~18 / ~16 | **~13 / ~17 / ~14** |

## 5. Menu de passeios e "Ir" (a correção do tutorial)

Situações e comportamento novo:

| Situação | "Ir" da pílula / do cartão | Menu (se abrir) |
|---|---|---|
| Primeira ida à Praça (`to_park` ainda não feito) | começa o minijogo (tutorial, com Pular) | não abre |
| Passo pede junto num caminho (Trilha; Mirante na Parte B) | **começa o minijogo direto** (Tiro cansado/dormindo → aviso curto com o motivo, sem abrir menu) | caminho em destaque com mão em `LeashGo_<rota>`; **"Deixar" não aparece**; nota: "Este passo pede passear junto." |
| Passo aceita qualquer jeito (Rua das flores) | abre o menu com o caminho primeiro | os dois botões; mão em `LeashGo_<rota>`; balão da Nina da seção 4 |
| Sem passo de passeio | menu normal | os dois botões, junto em verde quando há coragem do período |
| Tocar em "Deixar" num caminho que o passo exige junto | (botão não existe) | o "?" do cartão diz "Este passo pede passear junto"; lugar tocado no portão leva ao mesmo menu |

Tecnicamente: `GameState.leash_required(rota)` (passo ativo com objetivo `stat leash_walk:<rota>`);
`Places.open_leash` começa direto quando é verdadeiro; `WalksUi._walk_card` não cria `StartWalk_<rota>` e põe
`LeashRequired_<rota>` (nota) quando é verdadeiro; `WalksUi.build` conta `open:walks` (contador novo, para a lição).

## 6. Coragem: tabela passo a passo (capítulo fecha sem repetir passeio)

Fontes atuais mantidas: `leash_walk` 5 (1ª rodada do período, bônus para quem gosta), `friend_first` 3,
`trick_learned` 2, `route_first` 3 (só caminhos que não são `leash_only`), `free_walk` 1, sustos 1+1 (teto 2).
Fontes NOVAS (`courage.json → sources`): `first_leash` **3** (pôr a coleira), `npc_first` **4** (primeira conversa
com a Nina e com o Guia), `friend_calm` **2** (carinho no Tiro tímido no encontro), `duo_first` **3**
(primeira bolinha a dois com um amigo). Todas valem uma vez.

Degraus: Curioso 6 · Corajosinho 16 · Valente 30. A Pipoca exige Curioso, o Fred Corajosinho, a Trilha
Corajosinho + o Guia, o passo das pedrinhas Valente.

Caminho MÍNIMO (jogador pula a ida tutorial e só deixa passear fora da Trilha, que é junto):

| Passo | Ganho | Soma | Marco do capítulo |
|---|---|---|---|
| `park_leash` coleira | +3 | 3 | |
| `park_first_walk` (Pular) | 0 | 3 | |
| `park_meet_nina` (1ª conversa) | +4 | **7** | **cap. 12 fecha com Curioso (≥ 6)** |
| `park_pipoca` encontro | +3 | 10 | |
| `park_pipoca` carinho | +2 | 12 | |
| `park_duo` 1ª bolinha | +3 | 15 | |
| `park_talk` Fala | +2 | **17** | Corajosinho (≥ 16) já aqui |
| `park_flowers` Rua das flores (1º caminho, junto ou deixar) | +3 | **20** | **cap. 13 fecha com folga +4** |
| `trail_fred` | +3 | 23 | |
| `trail_guide` 1ª conversa | +4 | 27 | |
| `trail_walk` junto (1ª rodada do período) | +5 | **32** | **Valente (≥ 30) já aqui** |
| `trail_wood` / `trail_pebbles` | 0 | 32 | **cap. 14 fecha com folga +2** |

Caminho de quem JOGA o passeio (não pula, passeia junto sempre): soma +5 por período, +1/+1 por susto
segurado/acalmado (teto 2): chega mais cedo a cada degrau; nenhum passo exige isso. O `courage_level` da Pipoca
(1) e o do Fred (2) ficam satisfeitos nos dois caminhos. Se o jogador passear junto antes da hora, só sobra coragem.

Mudanças nos números do `courage.json` e nos objetivos: o `courage curious 6` que estava em `park_more_walks`
sai (o degrau vem da soma); `nina_routes` mantém `courage little_brave 16` (já satisfeito) e `guide_pebbles`
mantém `valiant 30` (já satisfeito pela Trilha).

## 7. Mudanças técnicas (Fase 2)

### JSON

| Arquivo | Mudança |
|---|---|
| `quests.json` | **Remover `park_more_walks`**; mover as 15 moedas dele para `park_meet_nina` (que hoje não paga nada); `nina_pipoca.requirements.quests` = `["park_meet_nina"]`; `park_pipoca.go` = `{"world":"park","place":"friend:pipoca"}`; `trail_walk` mantém `go: leash forest_trail`; diálogos de `park_first_walk`/`park_pipoca`/`trail_*` revisados curtos (≤ 2 frases); remover de `quests.json` a ref. `park_more_walks` (linha ~2257) |
| `progression.json` | capítulo 12: descrição "Ponha a coleira, passeie até a Praça e conheça a Nina." (já é); `unlocks_text` do 12 mantém; capítulo 13: "Conheça a Pipoca, brinque com ela, ensine o Fala e passeie na Rua das flores." |
| `courage.json` | `sources`: `first_leash` 3, `npc_first` 4, `friend_calm` 2, `duo_first` 3 |
| `npcs.json` | `nina.introduction` de 3 para 2 falas (texto da seção 4) |
| `week_tutorials.json` | `leash_go` → mão em `NextStep` e `StepCardGo` (cap. 12, `quest park_first_walk`); `park_open` → só `@npc_nina` (sem Mapa); **remover `leash_panel` e `courage_bar`**; **novo `walk_menu`** (`quest park_flowers`, `done route:flower_street`, passos `CourageStrip` e `LeashGo_flower_street`, `resume` no portão); **novo `pipoca_hi`** (`@npc_dog_pipoca`, `done friend_met:pipoca`, quest `park_pipoca`); `duo` ganha 1º passo `@npc_dog_pipoca`; `training` (alvo `@npc_nina` e depois o serviço Treino); `trail` → `NextStep` + `StepCardGo`; **novo `trail_fred`/`trail_guide`** só com `@npc_...` (nomes a confirmar na Fase 2). Todas `late: true`, uma por passo, balão do personagem (Laís no 12, Nina no 13, Guia no 14) |
| `leash.json` | `story_events.pipoca_meet` fica (bônus se o jogador encontrar a Pipoca no passeio), mas deixa de ser o caminho da história (`quest` = `park_pipoca` continua válido) |
| `worlds.json` | nada (`park` e `nature` já abrem pelo `leash_walk:*`) |

### GDScript

| Arquivo / função | Mudança |
|---|---|
| `autoload/game_state.gd` | **`leash_required(rota)`** (passo ativo/principal com objetivo `leash_walk:<rota>`); `deliver_growth("first_leash")` → `_gain_courage("first_leash")`; `talk_to` → `_gain_courage("npc_first")` na 1ª conversa com `nina` e `guide` (lista no `courage.json → npc_first_ids`); `calm_friend` → `friend_calm`; `duo_finish` → `duo_first` (1ª vez por amigo, contador `play_duo:<id>`); `SILENT_UNLOCKS` ou deferimento (abaixo); `_dev_complete_quest` conta as fontes novas (atalho DEV precisa dar a coragem certa) |
| `scenes/main/main.gd` `_announce` | **não abrir "Novo!" solto**: só `show_chapter(chapter, unlocks)` e a cerimônia; `unlocks` não vistos esperam. Remover o `_queue_modal(... _announce)` que empilha "Novo!" depois do resultado do passeio |
| `scripts/ui/places.gd` `open_leash` | começar `LeashWalk.start` direto quando `leash_required` (e tratar `leash_walk_error` com aviso curto); manter foco no menu quando não é obrigatório |
| `scripts/ui/walks_ui.gd` `_walk_card/_frame` | se `leash_required(id)`: sem `StartWalk_<id>`, nota `LeashRequired_<id>` ("Este passo pede passear junto."), `LeashGo_<id>` verde; `build()` conta `open:walks` (`GameState.note_screen_opened("walks")`) |
| `scripts/ui/week_tutorial.gd` | alvos `NextStep`/`StepCardGo` (confirmar `_control_rect` acha o `StepCard` aberto); lição nunca sobre folha/minijogo aberto (já existe `_sheet_open/_minigame`); `_special_target("npc_…")` aceita `dog_pipoca`/`dog_fred` |
| `scripts/ui/task_help.gd` | texto "Como fazer" do passo de junto ("Toque em Ir: o passeio é jogado") e fontes de coragem (linha 677 do `courage` lista as 4 novas) |
| `scripts/ui/world_selector.gd` | já começa o passeio pelo cartão da Praça trancada; nada |
| `tests/helpers/praca_session_route.gd` | robô: remover a espera de `park_more_walks`; passear junto só nos 2 passos; checar `leash_required` |
| `docs/PROGRESSION.md`, `CLAUDE.md`, `AGENTS.md` | um parágrafo curto nos dois, mesmo texto |

### Testes

- **Ajustar** (sem mascarar defeito): `praca_story_test` (`NEW_STEPS[12]` = 3 passos e a espera do `park_more_walks`
  sai; a conta de moedas do capítulo 12), `ato3_chapters_test` (lista do 12), `growth_story_test` (linha 84:
  `displayed_main_quest` vira `park_meet_nina`), `praca_pipoca_test` (linhas ~102–108: o passo anterior à Pipoca),
  `friends_test` (linha 32: usar `park_meet_nina`), `praca_prototype_test`, `praca_trail_test`, `courage_test`,
  `week_tutorial_test`, `content_test`, `texts_test`.
- **Novo `praca_fase2_test`** (registrar em `tools/test_areas.json`, suite + áreas `park` e `story`): parte de
  `dev_start_teething`, joga com ações reais até o fim do capítulo 14 e confere: (1) história avança sem repetir
  passeio e só 2 `LeashWalk` (Praça e Trilha), o resto "Deixar passear"; (2) a tabela da seção 6 (somas e degraus
  nos marcos); (3) `leash_required`, `open_leash` direto e o menu sem `StartWalk_` no passo que exige junto, com
  os dois botões no passo da Rua das flores; (4) contagem de telas: zero folhas "Novo!" soltas (usa a lógica do
  `praca_screens.gd` extraída para um helper), 3 cartões de capítulo; (5) o caminho de quem Pula o 1º passeio
  fecha o capítulo 12 com Curioso.
- **Capturas** (`tests/praca_fase2_shots.gd`, 360×780, sem `--headless`, abrir cada uma) em
  `build/screenshots/fase2_a/`: cada mão/balão dos capítulos 12–14, Missões em cada capítulo, o menu de passeios
  em cada situação (primeira ida, junto obrigatório, Rua das flores, menu normal) e os 3 cartões de capítulo.

## 8. Riscos

- **Fred depende de visitante** (`_friend_visitor`, janela de 3 h): só ele é elegível no capítulo 14 (Mel e
  Bolota pedem degrau 3), então deve estar sempre presente. Conferir na Fase 2; senão `trail_fred` precisa de
  `always` ou do mesmo tratamento da Pipoca.
- **Pular o 1º passeio** deixa o jogador sem a explicação do Passear junto (a conversa da Nina cobre isso).
  Coragem do caminho mínimo fecha o 12 com 7 (folga de 1); se o `npc_first` mudar de 4, rever.
- **Adiar "Novo!"** deixa o selo/ícone de lugares novos sem apresentação até o fim do capítulo; conferir `Places`
  (selo `PlaceNew`) e o `WeekTutorial` que usa `new_unlocks`.
- **Mão em `NextStep`/`StepCardGo`**: o `StepCard` só existe depois do toque na pílula; o `_locate` precisa
  de um passo `advance: tap` (como `leash_panel` já usava) e não pode fechar o card.
- **Bolinha a dois e Fala** continuam minijogos obrigatórios (curtos, ~20 s e 3 acertos). Decisão a confirmar
  com o Vitor: aceitar também o carinho no lugar da bolinha (`park_duo` = `play_duo:pipoca` ou `pet`)?
- **Rua das flores** pede 5 min de espera se for "Deixar": é a única espera dos capítulos 12–14. Aceito (é
  opcional jogar junto), mas pode-se baixar `seconds` para 120.
- **Saves:** quest removida ≠ formato novo; não precisa subir `SAVE_VERSION`. Saves zerados valem de qualquer jeito.

## 9. O que fica para a Parte B

- Capítulos 15–17: mesma regra de "Novo!" e lições; `lookout_scare` (`story_events.bike`, junto OBRIGATÓRIO
  na rota `sunset_walk`) e `lookout_walk` (Mirante) são os minijogos da Parte B; revisar `park_mel`, `park_bolota`,
  Bolota/Mel como visitantes, lições `wood_order`/`milk_dish`.
- Revisar o cartão de capítulo (conteúdo e ordem) dos capítulos 15–17 e as "?" dos passos de madeira, carroça e curral.
- Passada final: contagem de telas do `dev_start_teething` ao Aventureiro, roteiro do celular e o parágrafo no `CLAUDE.md`/`AGENTS.md`.

---

## 10. Resultado da implementação (11/12/2026, local, sem commit)

**Contagem final** (`game/tests/praca_screens.gd`, escreve `build/praca_screens.txt`; não é teste):

| | Hoje | Depois |
|---|---|---|
| Telas grandes abertas sozinhas (dev_start_teething → fim do cap. 14) | 16 (7 "Novo!" + 6 lições + 3 capítulos) | **4** (1 Crescer/prêmio do Dentinhos, que é marco, + 3 cartões de capítulo de ≤ 3 novidades); "Novo!" solto: **0** |
| Lições de mão/balão (não são janelas) | 6 | 9 curtas, nenhuma sobre outra janela |
| "Pegar" à mão (cada um ≈ 2–3 toques e 1 folha) | ≈ 14 | **1** (`growth_3_teething`, o marco de crescer); os outros 13 passos se entregam sozinhos (✓ na pílula, moedas voando) |
| Minijogos de Passear junto obrigatórios | 4 | **2** (ida à Praça, que dá para Pular, e a Trilha) |
| Telas por capítulo (12 / 13 / 14) | ~18 / ~9 / ~9 | 4 / 4 / 4 (inclui lições de mão) |

Regra: um toque abre no máximo UMA tela; fim de passeio não empilha "Novo!".

**Passos (antes → depois):** cap. 12 = coleira → Praça → Nina (`park_more_walks` saiu); `nina_meet`/`nina_walk` e todos os passos
`shared_with` dos caps. 12–14 têm `auto_claim`; item que não cabe na mochila continua manual.

**Coragem (mínimo sem repetir passeio):** coleira 3 (`first_leash`) + 1ª conversa com Nina 4 (`npc_first`) = 7 → cap. 12 fecha em Curioso;
Pipoca 3 (`friend_first`) + carinho 2 (`friend_calm`) + 1ª bolinha a dois 3 (`duo_first`) + Fala 2 (`trick_learned`) = 17 → Corajosinho;
Rua das flores (rota nova, 3) ≥ 20; Fred 3 + Guia 4 + Trilha junto 5+ ≥ 30 → Valente. (Guia entra em `npc_first_ids`.)

**Decisões do coordenador aplicadas:** Fred garantido por `_forced_friend` (testado); Bolinha a dois e Fala ficam; Rua das flores
mantém 300 s e a lição `walk_menu` mantém a mão no "Passear junto" e diz que "Deixar" volta em 5 minutos; lições `leash_go`/`park_open`
apontam para a pílula (`NextStep` → `StepCardGo`) e `@npc_nina`; o cartão de capítulo lista só novidades não usadas
(`GameState.chapter_unlock_list`, `_unlock_used`), as já usadas ficam vistas em silêncio; nada de selo vermelho para o que já foi usado.

**Menu/"Ir":** `GameState.leash_required(rota)`; `Places.open_leash` começa o minijogo direto quando a história pede junto; no menu o
cartão do caminho pedido não tem "Deixar" e mostra "Este passo pede passear junto." (`LeashRequired_<rota>`); nos outros casos há os dois botões.
A conversa com a Nina fecha depois do "Vamos!" (`close_after_intro`), sem `npc_view` por cima.

**Testes:** novo `praca_fase2_test` (PASS; fluxo completo com ações reais, tabela de coragem, menu em 4 situações, só 2 junto, 0 Pegar, e
casos fora de ordem: cumprimentar/acalmar antes da hora, carinho/duplo pagamento, dar a coleira duas vezes, ler lições sem passo).
Ajustados para o fluxo novo e PASS: praca_story, praca_friends, praca_pipoca, praca_prototype, praca_trail, growth_story, ato3_chapters,
ato3_help, week_tutorial, friends, park, content. Capturas: `build/screenshots/fase2_a/` (21 PNGs, `tests/praca_fase2_shots.gd`).

**Fica para a Parte B:** capítulos 15–17 (bancada, curral/leite, mirante), a campanha do `progression_test`/robô (`praca_session_route.gd`
ainda não passeia junto nem conhece o fluxo novo) e a medida de ritmo.

---

# PARTE B — capítulos 15, 16 e 17 e a passada final (11/12/2026)

Pedido do coordenador: "a revisão inteira pronta antes de publicar". Mesmas regras da Parte A (tela grande só para
crescer e fim de capítulo; passo e marco `shared_with` se entregam sozinhos; "Novo!" só no cartão de capítulo e só com o
que ainda não foi usado; lição `late` curta, sem nada por cima e na voz certa; "Ir" e "?" que levam a algo que funciona;
"Pular" discreto; um toque abre no máximo uma tela).

## B1. Roteiro de HOJE (medido com `praca_screens.gd` estendido até o fim do capítulo 17)

Medida bruta (antes de mexer em qualquer coisa, `build/praca_screens_hoje_B.txt`): do `dev_start_teething` ao fim do
capítulo 17 são **36 telas grandes** (20 "Pegar à mão", 11 lições, 5 cartões de capítulo); só os capítulos 15–17 respondem
por **23** delas (8 + 8 + 7) e o Aventureiro ainda abre mais 1 "Pegar" (`growth_6_explorer`, que é o marco certo).
Cada "Pegar à mão" = pílula → cartão do passo → Pegar ≈ 3 toques e 1 folha.

| Cap. | Passo | O que acontece hoje | Onde se perde |
|---|---|---|---|
| 15 | `main_4_bench` bancada, `build_planks`, `main_4_materials` armazém, `build_chew` graveto, `cart_crate` caixote | 5 × "Pegar à mão" (≈ 15 toques, 5 folhas) | passo concluído abre tela; o "Ir" de cada um já funciona (compra/bancada) |
| 15 | `cart_crate` | lição `wood_order` sem personagem, aponta `Order_cart_wood_crate` ANTES de existir o caixote | a mão fala "faça na bancada e entregue aqui" mas o pedido nem está na tela |
| 15 | `build_reel_rod` (`shared_with merchant_fishing`) | "Pegar à mão" do passo e prêmio com item (isca) na linha | marco que deveria se entregar sozinho |
| 15 | `park_mel` | "Ir" leva à **Rua das flores** (`go leash`): abre o menu de passeios, não a Mel; Mel só aparece por rodízio; "Pegar à mão" depois | Passo diz "Conhecer a Mel", Ir leva para outro lugar; Mel não é garantida na Praça |
| 15→16 | fim do capítulo 15 | cartão de capítulo com 0 novidades | tela só para dizer "acabou" (fim de capítulo é permitido) |
| 16 | `farm_cow_barn`, `farm_first_cow`, `farm_milk`, `farm_milk_porridge`, `lais_fish_stew` | 5 × "Pegar à mão" (≈ 15 toques) + lição `milk_dish` | idem |
| 16 | `milk_dish` | 3 passos que só existem com o fogão aberto, sem personagem, sem dizer como chegar | a mão não leva ao fogão |
| 16 | `park_bolota` | "Pegar à mão"; objetivo "Dar um petisco" sem dizer que é o picolé de banana com leite | o jogador dá carrot_snack e o passo não anda |
| 17 | `lookout_scare` (susto da bicicleta) | passo próprio com "Ir" que leva ao Pôr do sol (`sunset_walk`) = **minijogo obrigatório nº 3**, em qualquer horário (a trava das 17–21 h já não existe), + "Pegar à mão" | dois passos e dois minijogos para uma ideia; o jogador não sabe por que precisa ir ao Pôr do sol |
| 17 | `lookout_roll` (`shared_with nina_roll`) | "Pegar à mão" ×3 (`bloblo_chest`, `nina_friends`, `nina_roll`): o passo exige **baú comprado e 4 corações de amigos antes do Rola**, porque a linha da Nina é sequencial | requisitos escondidos |
| 17 | `lookout_walk` (Mirante, junto) | minijogo nº 4, "Pegar à mão" | — |
| 17→18 | `growth_6_explorer` | Pegar à mão (marco de crescer) e cerimônia | certo, fica |

Minijogos obrigatórios do Passear junto de hoje: ida à Praça (Pular), Trilha, **Pôr do sol, Mirante** = 4.
Telas por toque que NÃO entram na medida (código): menu de passeios, resultado do passeio (`WalkResultSheet`) ao fim de cada junto,
cartão do passo ao tocar na pílula.

**Contagem hoje:** Dentinhos → Aventureiro = **36 telas grandes sozinhas** (+1 do Aventureiro) · ≈ 60 toques só nos "Pegar"
· 4 minijogos obrigatórios de Passear junto · coragem pedida: 70 pontos e `leash_walks` 8 (**8 minijogos**).

## B2. Roteiro NOVO (com os balões escritos)

**Capítulo 15 — A bancada (7 passos, todos se entregam sozinhos)**

| Passo | Pílula | Ir | Balão / fala |
|---|---|---|---|
| `main_4_bench` Comprar a bancada | "Comprar a bancada" | compra da bancada no Sítio | Bloblo: "Quanta madeira! Com uma bancada eu faço tábua, tijolo e um mundo de coisas." |
| `build_planks` Fazer tábuas | "Fazer tábuas na bancada" | bancada | — (a bandeja já mostra a receita) |
| `main_4_materials` Armazém | "Construir o armazém" | compra do armazém | — |
| `build_chew` Graveto de mastigar | "Fazer o graveto…" / "Dar o graveto ao Tiro" | bancada, depois Cuidar do Tiro | — |
| `cart_crate` Caixote | "Fazer um caixote" → "Entregar o caixote na carroça" | bancada, depois carroça (`cart_item:crate` já leva à carroça) | **Lição `wood_order` (voz do Feirante), só DEPOIS de existir o caixote:** passo 1 `NextStep` "Toque aqui e em Ir: o Feirante espera o caixote na carroça." → passo 2 `Order_cart_wood_crate` "O caixote ficou pronto! Toque no pedido e entregue." |
| `build_reel_rod` (`shared_with merchant_fishing`) | "Concluir Uma vara melhor" | bancada | Feirante (linha): "Vara de bambu é boa pra lambari. Peixe grande pede molinete!" (o prêmio com isca só vira manual se não couber) |
| `park_mel` Conhecer a Mel | "Conhecer a Mel" | **Praça, `friend:mel`** (a Mel é garantida pelo `_forced_friend`, requisito Valente já cumprido no 14) | **Lição `mel_hi` (voz da Nina):** `NextStep` "Toque aqui e em Ir: a Mel está na Praça." → `@npc_dog_mel` "Aquela é a Mel! Toque nela." Encontro sem bandeja por cima (mesmo caminho da Pipoca). Notice: "Conheceu a Mel!" |

Fim do 15: cartão de capítulo (fim de capítulo é tela permitida), sem "Novo!" solto. Toques: ~9 (era ~24).

**Capítulo 16 — O curral e o leite (6 passos, todos se entregam sozinhos)**

| Passo | Ir | Texto |
|---|---|---|
| `farm_cow_barn` Comprar o curral | compra do curral | Bloblo: "As tábuas deram! Agora dá para montar o curral." |
| `farm_first_cow` Primeira vaca | curral (ficha "Comprar vaca") | — |
| `farm_milk` Trigo e leite | canteiros → curral | Bloblo: "Ela come trigo e dá leite. Planta trigo e dá de comer para ela." |
| `farm_milk_porridge` Mingau com leite | **fogão da Casa** | Lição `milk_dish` (voz da vovó Bloblo): `NextStep` "Toque aqui e em Ir: o leite entra no mingau, lá no fogão." → `InventHalf` "Toque em Inventar: o leite entra no mingau!" → `InvType_mingau` "Escolha Mingau." → `InvCell_milk` "O leite! Só cabe um por prato." |
| `lais_fish_stew` Ensopado | fogão | — |
| `park_bolota` Conhecer o Bolota | Praça, `friend:bolota` | Lição `bolota_hi` (Nina): `NextStep` "Toque aqui e em Ir: o Bolota está na Praça." → `@npc_dog_bolota` "O Bolota! Toque nele e depois dê um petisco." Objetivo agora diz **"Dar o picolé de banana com leite ao Bolota"**; o "?" (`TaskHelp`) já leva à receita do picolé (prato `petisco` banana+leite). |

Fim do 16 com Destemido (48) cumprido pela soma (tabela abaixo).

**Capítulo 17 — O Mirante (3 passos)**

| Passo | Pílula | Ir | Texto |
|---|---|---|---|
| `lookout_roll` Rola | "Ensinar o Rola" | treino da Nina (`training`) | Nina: "Ele está tão corajoso que já pode aprender o Rola! Vá treinar comigo, na Praça." **Não** é mais `shared_with` da linha da Nina: o baú e os 4 corações deixam de ser pré-requisito escondido (a linha continua e paga o `nina_roll` quando chega nele). |
| `lookout_walk` Mirante (3º e último junto) | "Passear junto até o Mirante" + "Chegar a Aventureiro" | começa o minijogo direto (`leash_required`) | Laís: "Lá de cima dá para ver a mata inteira. No caminho pode passar uma bicicleta e assustar o Tiro: é só fazer carinho nele. Vamos subir juntos?" **O susto da bicicleta passa a acontecer DENTRO do passeio do Mirante** (`story_events.bike` → `route park_lookout`, `quest lookout_walk`): sem passo próprio, sem Pôr do sol, sem trava de horário. |
| `growth_6_explorer` | "Cuidar do Tiro até ele crescer" | painel de crescimento | marco: cerimônia + Pegar |

`lookout_scare` sai do jogo (passo e quest). `sunset_walk` continua um caminho comum, opcional.

## B3. Tabela da coragem até o Aventureiro (70) sem repetir passeio

Caminho MÍNIMO, medido pelo `praca_fase2_test` (só ações reais; jogador pulou a ida à Praça, deixou passear a Rua das flores, e
fez só os três junto obrigatórios, todos no mesmo período, o pior caso para `leash_walk` 5):

| Marco | Ganho | Soma | Degrau |
|---|---|---|---|
| fim do capítulo 14 (medido) | — | 36 | Valente |
| `park_mel` encontro (`friends.json → mel.courage`) | **+6** | 42 | |
| `park_bolota` encontro (`bolota.courage`) | **+8** | **50** | **Destemido (48) cumprido no fim do 16, com folga 2** |
| `lookout_roll` (`trick_learned`) | +2 | 52 | |
| `lookout_walk`: caminho novo (`route_first`) | +3 | 55 | |
| `lookout_walk`: susto da bicicleta acalmado (`story_calm`) | +2 | 57 | |
| `lookout_walk`: **chegar lá em cima** (`walks.json → park_lookout.leash.first_courage`) | **+14** | **71** | **Aventureiro (70) fecha no Mirante** |

Quem passeia junto sempre soma +5 por período e +1/+1 por susto (teto 2) a mais; nenhum passo exige isso. O Mirante pede Destemido
(48) para abrir, e o capítulo 16 termina em 50. Fontes novas: `courage` por amigo (campo opcional em `friends.json`, o resto
continua `friend_first` 3) e `first_courage` por caminho (paga uma vez, só passeio inteiro, fora da regra do período).

**Decisão sobre `leash_walks 8` (Para crescer do Aventureiro):** exigir 8 passeios JUNTO forçaria 5 minijogos além dos 3 obrigatórios
(o contador `leash_walk` só sobe no minijogo ou no Pular). Conta de quanto o jogo já dá sem repetir: Praça (1, pode ser Pular),
Rua das flores (1, Deixar passear), Trilha (1), Mirante (1) = **4 passeios**; mais um caminho novo para o requisito `routes 4`
(Pôr do sol ou Volta na praça) = **5**. Troquei o requisito por `walks` (contador `walk`, que conta o junto e o "Deixar passear"),
**meta 5**, "Passeios": 5 = o que o caminho já pede. Quem quiser pode fazê-los todos no junto (mais coragem), ninguém é obrigado.

## B4. Mudanças técnicas e riscos

- `quests.json`: `auto_claim` nos passos principais dos capítulos 15–17 e em `merchant_fishing`/`nina_roll`; `park_mel` e
  `park_bolota` com "Ir" na Praça e rótulo do picolé; `lookout_scare` removido; `lookout_roll` independente (`trick_learned:roll`);
  `lookout_walk` leva o susto; `nina_roll` passa a exigir `park_bolota` (não mais `lookout_scare`).
- `leash.json → story_events.bike`: `quest lookout_walk`, `route park_lookout`.
- `growth.json`: `leash_walks 8` → `walks` (`counter walk`, 5).
- `friends.json`: `courage` por amigo (Mel 6, Bolota 8). `GameState.greet_friend` lê o campo.
- `walks.json`: `park_lookout.leash.first_courage` 14. `GameState.leash_walk_finish` paga uma vez, só no passeio inteiro.
- `week_tutorials.json`: `wood_order` (Feirante, só depois do caixote, 2 passos), `milk_dish` (vovó, 4 passos), novas `mel_hi` e `bolota_hi`.
- Achados na conferência das capturas (corrigidos): (a) `@npc_dog_<amigo>` não achava Fred/Mel/Bolota (só `dog_pipoca` está em `worlds.json`):
  `WeekTutorial._special_target` e `RoomView.week_tutorial_rect("friend:<id>")` agora apontam o visitante da Praça; (b) o amigo recém-conhecido sumia
  em 0,5 s porque o rodízio voltava ao Fred assim que o passo cumpria: `greet_friend` fixa o visitante até o fim da janela; (c) o pedido de
  madeira da carroça ficava no fim da lista e a lição não o achava: com o passo do caixote ativo ele vem primeiro (`cart_order_ids`).
- Riscos: (1) o Mirante fecha o Aventureiro com margem de 1 no pior caso; (2) `nina_roll` agora vem depois do baú/corações na linha da
  Nina (não bloqueia a história); (3) a campanha do robô (`praca_session_route.gd`) leu `leash_walks` e passa a ler `walks`;
  (4) `walks.json` foi reformatado pelo script (mesmo conteúdo, diferenças de espaço).

## Parte C — Treino na coleira e começo calmo (12/12/2026)

- Pedido do Vitor: o começo da Praça estava corrido. Ordem nova: coleira → Treino (`park_training`, `leash_training`) → primeira ida calma (30 s, só obstáculos/petiscos) → Nina; capítulo 13: Volta na praça (`park_loop_walk`, cheiro e susto com dica) → Pipoca (apresentada pela Nina) → resto.
- Treino: `LeashWalk.start_training()`, três lições com o primeiro obstáculo congelado e a mão, depois "Tudo junto"; sem castigo. Card "Treino" no menu de Passeios para repetir.
- Física única (`LeashRules.motion_*`/`grade_inputs`) para tela, bot e `validate`; pulos maiores, duplo e abaixar desde o 1º passeio; poderes a partir do 3º.
- Coragem: a ida (+5) e a Volta passaram a pagar coragem (Mirante fecha em 74, Destemido ≥ 48 no fim do cap. 16): sem compensação necessária. `pipoca_meet` saiu.
- Testes ajustados: `praca_fase2/story/friends/pipoca/prototype`, `leash_game/ui`, `ato3_help`.
