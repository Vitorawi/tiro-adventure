# Passeios v2 — níveis claros e recompensa em todo o processo

Pedido do Vitor (15/12/2026): "Pensa a interface para ficar bem mais claro os níveis de cada passeio. Repensa toda
a interface de processo dos passeios, com recompensa etc., deixa isso bem completo, extenso e profissional."

## O que está ruim hoje

- Menu Passeios (`WalksUi`, folha antiga de madeira `item_frame`, não o molde v2 das lojas): o nível é uma moedinha de
  ~28 px no canto da foto; as patinhas são de 18 px e mostram o melhor de SEMPRE (não dizem nada sobre o nível atual);
  não aparece o que falta para subir nem o que se ganha ao subir; cada cartão ocupa ~210 px (cabe 1,5 por tela).
- Painel Níveis (`LevelUi.panel`): 10 linhas de texto quase iguais, começando pelo 10; o atual some no meio.
- Cartão "Voltou do passeio!" (`WalkResultSheet`): pílulas de tamanhos e cores diferentes, faixas gritantes
  ("Caminho novo!", "Conheceu a Pipoca!") como botões grandes, nível e patinhas separados, sem "o que faltou".

## Regras que não mudam

Nada de regra de jogo, prêmio, save (`SAVE_VERSION` fica 47; nenhum campo novo no save), física, JSON de conteúdo ou
fala. Só interface. Nada de arte nova gerada: use as peças v2 que já existem (`CookV2`, `ShopV2`, `FramePanel`,
`FrameCard`, `cv_*.png`, `LevelUi.medal`, `CourageUi`, ícones de `ui/icons`). Fonte nunca abaixo de 12 px (nomes 14),
alvos >= 44 px, um único botão verde por tela, nada de "✓" em texto (use `FrameCard.check_icon`/`cv_check`).

Dados disponíveis (todos já existem):
- `GameState.leash_level(rota)` 1..10, `leash_master(rota)`, `leash_record(rota)` (pontos),
  `park.leash_record[rota].combo`, `park.leash_best[rota]` (melhor patinhas de sempre),
  `leash_level_gift(rota, n)` → `{coins, items?}` (moedas 8×n; achado da rota nos níveis 5 e 10).
- `leash.json → game.levels[n]` (velocidade etc.; `LevelUi.changes(n)/news(n)/change_line(n)` já traduzem em texto),
  `game.paws` = [0.4, 0.68]: 1 patinha = completou; 2 = 40% dos pontos possíveis; 3 = 68%. 3 patinhas num passeio
  INTEIRO = +1 nível (terminar cedo não sobe). A primeira vez no caminho e passeios da história são sempre nível 1.
- `LevelUi.medal(nível, px, nome, on_tap)`: bronze 1–3, prata 4–6, ouro 7–9, estrela 10 (Mestre).
- `walks.json` (tempo, energia, achados `loot`, `leash.finds`), `WalksUi._finds(id)`, `walk_error`,
  `leash_walk_error`, `leash_buddies`, coragem (`CourageUi`).

## Tela 1 — Menu Passeios (molde v2, igual às lojas)

Abrir pelo `FramePanel` (corpo = `LiveBox` com meta `frame_panel`, como `SellUi`/`OrdersUi`), placa "Passeios",
botão (i) redondo ao lado da placa (abre o Como fazer `stat:walk`, como hoje `WalksInfo`), X, toque fora fecha.
Linha 2 do HUD e `WorldBar` somem enquanto aberto (o `FramePanel` já cuida).

De cima para baixo, dentro do miolo creme:
1. **Faixa de coragem** compacta `CourageStrip` (o mesmo `CourageUi` de hoje, uma linha): degrau atual → próximo.
2. **Status** (só quando existe): passeio em andamento `WalkStatus` (foto pequena, anel com tempo, "Chamar de volta")
   ou bagagem de sobra `CollectWalk`. Mesmos nós/ações de hoje, em `cv_card`.
3. **Companheiro** (`LeashBuddy_<id>`, quando há) e **Treino na coleira** `TrainingCard`/`TrainingGo` — cartões baixos.
4. **Lista de caminhos** (`CookLane`, barra `cv_scroll_*`), um cartão `WalkCard_<id>` por caminho, ~150 px:
   - Esquerda: foto do caminho 96×72 (escala uniforme) com o **medalhão do nível grande (40 px) sobreposto no canto**
     `LevelMedal_<id>` (toque abre o detalhe). Mestre: estrela + brilho dourado no cartão (`cv_card_on`).
   - Direita: nome (16), linha "Nível 3 de 10" com uma **barrinha de 10 segmentos** `LevelTrack_<id>` (feitos mel,
     atual pulsando, futuros apagados), chips de tempo e energia.
   - Linha do objetivo `LevelGoal_<id>`: três patinhas vazias (24 px) + "3 patinhas → Nível 4" + chip do presente do
     próximo nível (moeda +32; ícone do achado nos níveis 5/10). Mestre: "Mestre do caminho" + recorde.
   - Ações (mantidas, o guia `walk_choice` aponta para elas): `LeashGo_<id>` "Passear junto" (verde só no primeiro
     caminho/foco) e `StartWalk_<id>` "Deixar · 2 min" (amarelo). Bloqueado: `Locked_StartWalk_<id>` com cadeado e
     motivo; cartão a 62% com chips de requisito (como hoje).
   - Tocar no cartão (fora dos botões) abre o **detalhe do caminho** (tela 2).
   - "Pode achar" sai do cartão e vai para o detalhe (deixa a lista curta e legível).
5. Rodapé da lista: `WalkDiaryButton` "Diário" (botão amarelo pequeno), como hoje.

## Tela 2 — Detalhe do caminho (dentro do mesmo painel)

Abre por cima da lista dentro da moldura (padrão `NotebookDim` + `NotebookDetail` do caderninho: fundo escurecido no
miolo, cartão de papel, X `RouteDetailClose`; toque fora do cartão fecha). Nó raiz `RouteDetail_<id>`. Rola se não
couber. Conteúdo:
1. **Herói**: foto larga do caminho, nome (20), selo do medalhão 56 px + "Nível 3 de 10" (ou "Mestre").
2. **Trilha de níveis** `LevelPath` horizontal com os 10 níveis (rola de lado se precisar, abre centrada no atual):
   bolinha por nível (`Level_<n>`, meta `state` done/current/next), linha ligando, o atual maior e pulsando; em cima de
   cada bolinha um ícone pequeno do presente (moeda; achado no 5 e no 10; estrela no 10). Tocar numa bolinha seleciona
   e mostra embaixo `LevelInfo`: "Nível N", presente (chips), o que muda (`LevelUi.change_line(n)`), estado (feito /
   você está aqui / próximo).
3. **Como subir** `LevelHow`: três patinhas explicadas em uma linha cada, com ícone:
   1 = "Termine o passeio"; 2 = "Faça 45% dos pontos"; 3 = "Faça 75% dos pontos → sobe de nível".
   E "Terminar antes não sobe de nível".
4. **Seus números** `RouteStats`: chips `Recorde N`, `Melhor combo ×N`, `Melhor: N patinhas`, `Passeios N`
   (`stat leash_walk:<id>` e `walk:<id>`).
5. **Pode achar** `WalkFinds_<id>`: a mesma grade de hoje (pratinhos coloridos, ✓ ícone verde se já tem, "?" se não,
   estrela no raro, borda dourada no lendário; toque mostra o nome).
6. **Ações** no pé: `RouteLeashGo_<id>` verde "Passear junto · Nível 3" e `RouteWalkGo_<id>` amarelo "Deixar · 2 min"
   (mesmas ações dos botões do cartão; bloqueio = `cv_button_locked` com motivo).

O painel antigo `LevelUi.panel`/`open_panel` passa a abrir este detalhe (mantenha a função como atalho).

## Tela 3 — Começo do passeio (runner)

Sem mudança de regra. A faixa `LevelBanner` de ~1 s já existe; garanta que diga "Nível 3 · faça 3 patinhas para o
Nível 4" e mostre o medalhão. (Opcional, só se simples: duas marquinhas na barra de pontos nos 45% e 75%.)

## Tela 4 — Cartão "Voltou do passeio!" (Passear junto) — `FrameCard` v2

> SUBSTITUÍDO em 18/12/2026: o cartão ficou limpo (patinhas grandes, UMA frase, uma fileira de ganhos, dica opcional e botões). O desenho abaixo é histórico; veja o parágrafo "Cartão Voltou do passeio limpo e direto" em `docs/ROADMAP.md`.

Uma janela só, com ordem fixa e o mesmo estilo de pílula em tudo (`FrameCard.pill`):
1. Placa "Voltou do passeio!", X.
2. **Cabeçalho**: postal pequeno (escala inteira) + nome do caminho + selo pequeno "Primeira vez" quando for.
3. **Patinhas** `ResultPaws`: três patinhas grandes (48 px) que acendem uma a uma; ao lado "N pontos", e embaixo
   `Recorde N` (com selo dourado "Novo recorde!" `NewRecord` quando bater) e `Combo ×N`.
4. **Nível** `ResultLevel` (cartão `cv_card`; dourado `cv_card_on` quando subiu):
   - Subiu: medalhão antigo → seta → medalhão novo (o novo entra com pulinho), "Nível 4!" e os chips do presente
     (moedas que voam para a pílula de moedas como hoje; achado no 5/10). Mantém o nó `LevelUpBanner`.
   - Não subiu: medalhão atual + "Nível 3" + linha do que faltou: "Faltaram N pontos para 3 patinhas" (calcule com o
     `tally` do relatório: `ceil(0.75 × max_score) − score`) ou "Termine o passeio para subir" (terminou cedo) ou
     "Primeira vez: o nível conta a partir do próximo".
   - Mestre: estrela + "Mestre do caminho".
5. **Ganhos** `ResultGains`: uma fileira de chips iguais — moedas, XP, coragem (+ a régua de coragem compacta só se
   mudou de degrau, senão só o chip "+12 coragem").
6. **Achados** `ResultFinds` (a grade de hoje, `Found_<item>`, "Novo!").
7. **Novidades** `ResultNews` (Caminho novo, Conheceu a Pipoca...): chips pequenos numa linha, NÃO botões grandes.
8. **Ações**: verde `CloseResult` "Oba!" e amarelo `AgainResult` "De novo" (começa o mesmo caminho com
   `LeashWalk.start(rota)` se `leash_walk_error` vazio; senão `cv_button_locked` com o motivo). Mantém `EnterWorld`
   quando o resultado leva a um mundo novo (no lugar do "De novo").

Cartão do passeio **Deixar** (automático): mesmo molde, sem Patinhas/Nível; Ganhos, Achados, Novidades, "Oba!".
Raro/lendário/roupa continuam no `ModalCard` como hoje.

## Medidas e capturas (FAIL se falhar)

Três resoluções (360×780, 390×844, 412×915): nada fora da tela/sob HUD ou abas (exceto itens de lista rolada),
alvo < 44, texto < 12 px ou cortado, mais de 1 verde, imagem distorcida, ícone pixel em escala não inteira.
Capturas em `build/screenshots/passeios_v2/`.
