// O jogo de verdade (Godot, sem tela) falando com o servidor de verdade: joga, envia, cria conta e recupera em outro aparelho.
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { servidor } from "./ajuda.mjs";

const godot = process.env.GODOT_BIN ?? "godot";
const pasta = fileURLToPath(new URL("../../game", import.meta.url));

test("o jogo manda, a nuvem guarda e outro aparelho recebe igual", { timeout: 60_000 }, async () => {
  const s = await servidor();
  try {
    const saida = await new Promise((ok, erro) => {
      let t = "";
      const p = spawn(godot, ["--headless", "--path", pasta, "-s", "res://tests/cloud_live.gd", "--", `--cloud=${s.url}`]);
      p.stdout.on("data", (d) => (t += d));
      p.stderr.on("data", (d) => (t += d));
      p.on("error", erro);
      p.on("close", () => ok(t));
    });
    const r = JSON.parse(/RESULT (.*)/.exec(saida)?.[1] ?? assert.fail(saida.slice(-3000)));
    assert.deepEqual([r.fails, r.left, r.rev, r.rev2, r.create, r.sign_in, r.bring], [0, 0, 1, 2, "", "", ""], JSON.stringify(r));
    assert.equal(r.wrong, "E-mail ou senha não conferem.");
    assert.ok(r.back && r.session_game && r.games.includes(r.jogo));
    assert.equal(r.rev3, 3);
    const h = s.historico;
    const estoque = Object.fromEntries((await h.prepare("SELECT recurso, tem FROM estoque WHERE jogo = ?").bind(r.jogo).all()).results.map((l) => [l.recurso, l.tem]));
    assert.equal(estoque.carrot, r.carrot);
    assert.equal(estoque.coins, r.coins_end, "o livro do servidor bate com o jogo");
    const q = await h.prepare("SELECT (SELECT count(*) FROM sessoes WHERE jogo = ?1) s, (SELECT count(*) FROM divergencias WHERE jogo = ?1) d, (SELECT count(*) FROM marcos WHERE jogo = ?1 AND marco = 'fase:puppy') m, (SELECT saiu FROM economia_dia WHERE motivo = 'sold' AND recurso = 'carrot') v").bind(r.jogo).first();
    assert.deepEqual(q, { s: 2, d: 0, m: 1, v: 6 });
  } finally {
    await s.fechar();
  }
});
