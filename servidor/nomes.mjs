// Os nomes do jogo para o painel: lê game/data e grava src/nomes.json. Roda em `npm run nomes` e sempre que o servidor é montado.
import { readFileSync, writeFileSync } from "node:fs";

const ler = (f) => JSON.parse(readFileSync(new URL(`../game/data/${f}.json`, import.meta.url), "utf8"));
const nomes = (d) => Object.fromEntries(Object.entries(d).filter(([, v]) => v?.name).map(([k, v]) => [k, v.name]));
const p = ler("progression");
const coisas = {
  ...nomes(p.upgrades), ...nomes(ler("recipes")), ...nomes(p.tricks), ...nomes(ler("walks").walks), ...nomes(ler("config").animals),
  ...nomes(ler("config").stations), ...nomes(ler("collections")), ...nomes(ler("worlds")), ...nomes(ler("npcs")), ...nomes(ler("items")),
};
const pratos = ler("dishes");
const saida = {
  missoes: nomes(ler("quests")),
  fases: Object.fromEntries(ler("growth").phases.map((f) => [f.id, f.name])),
  tipos: nomes(pratos.types),
  ingredientes: nomes(pratos.ingredients),
  pratos: Object.fromEntries(pratos.named.map((d) => [d.id, d.name])),
  coisas,
};
writeFileSync(new URL("src/nomes.json", import.meta.url), JSON.stringify(saida, null, 0) + "\n");
