# Almanaque do Tiro

Todo lugar do jogo em que ele aparece, conferido foto por foto no bebê e no Dentinhos em 02/01/2027.
GERADO por `tools/tiro_almanaque.py` (não edite à mão): lugar novo entra em `LUGARES` e em `game/tests/dog_almanac_shots.gd`.

## Estilo da home

O mais detalhado: a tela do Tiro, o rostinho e tudo que mostra ele de perto.

| Lugar | Foto (caso) | Situação |
|---|---|---|
| Tela do Tiro | `aba_tiro` | Certo. |
| Comendo | `comer` | Dentinhos: animação nova. |
| Tomando banho | `banho` | Dentinhos: animação nova. |
| Brincando com a bolinha | `brincar_home` | Animação nova nas duas fases. |
| Dormindo | `dormindo` | Dentinhos: animação nova. |
| Ganhando carinho | `carinho` | Certo. |
| Escolher a comida | `roda_comida` | Certo. |
| Escolher o xampu | `roda_banho` | Certo. |
| Tela dele quando está passeando | `passeando_home` | Certo. |
| Copinhos | `copinhos` | Certo. |
| Provador de roupas | `loja_roupas` | Ícones das 22 roupas refeitos. |
| Treino da Nina | `treino_nina` | Só abre no Dentinhos. |
| Crescimento | `crescimento` | No Dentinhos, o próximo a lápis (Aventureiro) ainda é o antigo. |
| Cerimônia de crescer | `cerimonia` | Certo. |
| Caderneta | `caderneta` | Certo. |
| Dia e noite | `dia_e_noite` | Certo. |
| Missões | `aba_missoes` | Certo. |
| Caderno | `caderninho` | Certo. |
| Caderno, parte do Tiro | `caderno_tiro` | Certo. |
| Caderno, passeios | `caderno_passeios` | Certo. |
| Cartão de capítulo | `cartao_capitulo` | Certo. |
| Almoço da turma | `almoco` | Certo. |
| Álbum | `album` | A tela está certa; as fotos estão nas pendências. |

## Estilo de jogo

Mais simples, com a mesma cara da home: cozinha, pesca, quintal, truques e passeios.

| Lugar | Foto (caso) | Situação |
|---|---|---|
| Cozinha | `fogao` | Certo. |
| Cozinha, Inventar | `fogao_inventar` | Certo. |
| Cozinha, habilidades | `fogao_habilidades` | Figura do faro refeita. |
| Cozinhar junto | `cozinhar_junto_jogo` | Certo. |
| Lagoa | `lagoa_mapa` | Certo. |
| Pescando | `lagoa_pesca` | Certo. |
| Bolinha | `bolinha_jogo` | Certo. |
| Chuva de petiscos | `chuva_jogo` | Certo. |
| Corrida | `corrida_jogo` | Certo. |
| Pega no ar | `pega_no_ar` | Certo. |
| Menu de truques | `palco_truques` | Certo. |
| Aula de truque | `aula_truque` | Certo. |
| Show de truques | `show_truques` | Certo. |
| Menu da Nina | `menu_nina` | No bebê tudo está trancado. |
| Menu de passeios | `passeios_menu` | O passeio só abre no Dentinhos; o bebê ainda tem o desenho antigo aqui, que o jogador não vê. |
| Passeio na coleira | `passeio_plataforma` | Só abre no Dentinhos. O desenho do bebê ainda é o antigo. |
| Passeio do mirante e do pôr do sol | `passeio_antigo` | Só abre no Dentinhos. O desenho do bebê ainda é o antigo. |

## Estilo de mapa

O pequeno que anda na Casa, no Sítio e na Praça. É um só nas duas fases.

| Lugar | Foto (caso) | Situação |
|---|---|---|
| Casa | `aba_mapa_casa` | Dentinhos mostrava outro cachorro; agora é o mesmo do bebê, um pouco maior. |
| Sítio | `aba_mapa_sitio` | Mesmo conserto da Casa. |
| Praça | `praca` | Mesmo conserto da Casa. |
| Mapa do vale | `aba_mapa_vale` | Certo. |
| Caminho do quintal | `caminho_quintal` | Certo. |

## Figuras e ícones refeitos

- `game/assets/sprites/ui/missions/open_rola.png`: Aviso de truque novo
- `game/assets/sprites/ui/kitchen/skill_sniff.png`: Faro de cozinha
- `game/web/loading/farm.webp`: Abertura do jogo
- `game/assets/sprites/ui/icons/outfit_*.png`: 22 roupas

## O que falta

**Fotos do Álbum: não mexer até o Vitor pedir (02/01/2027: "Não quero mexer nas fotos ainda").**

- Orelha em pé: `h_growth_teething`, `h_first_trick`, `h_first_walk`, `f_tooth`, `f_friend`, `f_rare`, `s_carrot_thief`, `s_hero_shadow`, `s_sock_hunter`, `s_soap_explorer`, `s_sprinkler`, `s_photobomb`, `s_begging`, `s_muddy`, `p_ball_hug`, `p_pipoca`, `p_sweater`, `d_first_cold`, `a_pipoca`, `a_four_friends`, `a_nina_class`, `a_whole_turma`.
- Traço antigo: `p_ball_king`, `s_golden_fish`, `a_legend_barriguda`, `a_legend_relampago`, `a_legend_vovo`.
- Certas: `h_arrival`, `h_growth_puppy`, `h_kitchen`, `h_week_group`, `h_first_night`, `f_bath`, `f_taste`, `s_foam_ghost`, `p_curled`.
- Quadro na parede da Casa (`game/assets/sprites/areas/house/casa/big_portrait.png`): orelha em pé.
- Aventureiro a lápis na tela de Crescimento (`ui/growth/dog_young*`) e tudo de Aventureiro em diante.
- Passeio na coleira do bebê: desenho antigo, mas o passeio só abre no Dentinhos.
