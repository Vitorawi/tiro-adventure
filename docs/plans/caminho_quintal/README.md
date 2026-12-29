# Caminho do quintal

Pedido do Vitor (28/12/2026): jogou meio dia e fez tudo o que o Dentinhos pede; o jogo "só apresenta as mecânicas e acaba".
Quer fases de verdade nas brincadeiras, como um mapinha, somando estrelas. Esta é a primeira parte: só as brincadeiras.

## O que ele decidiu

- Gostou das estrelas: a pessoa pega estrela onde gosta mais.
- O Show de truques fica SEPARADO do caminho.
- Chefes ficam para depois; por enquanto só a porteira.
- Aprovou o protótipo e pediu no jogo "com a barra de ícones embaixo, amadeirado, confy, bem amigável e dinâmico".

## Como é

- 20 fases numa trilha: Bolinha 1, Chuva 1, Bolinha 2, Chuva 2... até o nível 10 de cada uma.
- Cada fase guarda até três estrelas: as patinhas da melhor partida. Uma estrela abre a fase seguinte.
- A cada 5 fases há uma porteira com baú. Ela pede o total de estrelas: 8, 18, 30 e 42 (de 15, 30, 45 e 60 possíveis).
  O baú paga uma vez: 20, 30, 40 e 60 moedas.
- Tocar numa fase aberta mostra o balão com Jogar. Fase fechada só explica. Dá para rejogar qualquer fase aberta.
- Ao sair da partida a tela volta ao caminho, as estrelas novas saltam e o Tirinho anda até a fase da vez.
- A aba Mais guarda a Corrida e o Pega no ar, que não têm níveis.

## Onde está

| O quê | Onde |
|---|---|
| Regras | `GameState`, bloco "Caminho do quintal": `yard_path`, `yard_stage_stars/open/error/level`, `open_yard_gate` |
| Números | `data/growth.json → week_play.path` (`per_gate`, `gates[{stars, coins, name}]`) |
| Tela | `scripts/ui/yard_path.gd` (`YardPath extends PlayBox`) |
| Volta da partida | `PlayBox.back_to_path`, `YardPlay._close` |
| Save | `week.play.path_stars` ("ball:3" → estrelas) e `path_gates`; sem `SAVE_VERSION` novo |
| Teste | `tests/yard_path_test.gd`; fotos e filme `tests/yard_path_shots.gd -- --movie` |

Quem já jogava: cada nível já passado vale 2 estrelas. Uma fase só abre se a anterior tiver estrela, então quem subiu só
a Bolinha joga a Chuva para destravar o resto.

## O que falta decidir

- Ligar ao Para crescer (a ideia era o Dentinhos pedir a segunda porteira, 18 estrelas) e o que fazer com os 6 dias.
- Chefes na quinta fase de cada trecho.
- Cenário próprio de cada trecho (hoje é cor e flores, sem arte nova).
- Ver no iPhone de verdade.
