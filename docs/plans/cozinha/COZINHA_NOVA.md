# Cozinha nova (Cozinhar + Inventar em tela cheia)

Pedido do Vitor (25/12/2026): repensar toda a tela da cozinha, aproveitar o espaço, guiar para o que missão, Feirante e Tiro
pedem, e deixar o Inventar divertido como a caixa de sementes da horta. Protótipo tocável em artifact privado, **ainda sem
a opinião dele**. Nada publicado: push na `main` publica, então pedir o OK dele antes.

## Estado (25/12/2026): código escrito, NUNCA compilado nem rodado
- Arte: `tools/cozinha_nova_art.py` -> `assets/sprites/ui/kitchen/` (falta o `--import` do Godot).
- `kitchen_orders.gd` (lista de pedidos), `kitchen_rail.gd` (varal), `kitchen_pot.gd` (panela), `kitchen_pan.gd` (bocas do
  fogão = fila), `kitchen_card.gd` / `kitchen_pager.gd` (cartões em páginas), `kitchen_chip.gd` (tipos), `kitchen_fx.gd`
  (voos e respingos), `kitchen_panel.gd` (`KitchenPanel extends CookPanel`, a tela). `card_pager.gd` e `page_card.gd` são
  cópias sem mudança da banca nova (outra conversa): ao juntar as duas, fica um arquivo só.
- Ligado em `CookPanel.open` (só `stove`; as outras estações não mudam), `packs.json` (a cozinha, a panela e o Tiro
  cozinheiro ficam no pacote principal) e `web_lossy_imports.py`.

## Falta
1. `--import`, conferir o parse, abrir o fogão e corrigir o que aparecer; `tools/web_lossy_imports.py`.
2. Capturas em 360x737/780, 390x844 e 412x915, comparando com o protótipo (`build/cozinha_prototipo/`).
3. Guias (`week_tutorial.gd`: `InventView`/`CookInvent`, lições `cook`, `invent`, `milk_dish`) e `main.notice_bottom`.
4. `kitchen_test` novo em `tools/test_areas.json`; ajustar os testes que citam a tela antiga do fogão; limpar `CookInvent`,
   `CookInventPicker` e a casca compacta do fogão se ficarem sem uso.
5. `CLAUDE.md`/`AGENTS.md` e "Estado atual" do ROADMAP; OK do Vitor; só então publicar.
