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
    assert.ok(r.hidden_now && r.gone_left === 0, "as despedidas foram");
    assert.deepEqual(r.games_after, [r.jogo], "jogo excluído não aparece na lista");
    const passos = (await s.historico.prepare("SELECT p.tipo FROM passos p JOIN sessoes s ON s.id = p.sessao WHERE s.jogo = ? ORDER BY p.em, s.id, p.n").bind(r.gone).all()).results.map((l) => l.tipo);
    assert.ok(passos.includes("sold") && passos.at(-1) === "excluiu", "o histórico do excluído chegou inteiro: " + passos);
    assert.equal(r.deleted, "");
    assert.deepEqual((await s.contas.prepare("SELECT uid FROM jogos").all()).results.map((l) => l.uid), [r.new_id], "conta apagada não volta com o número velho " + JSON.stringify(r.end));
    assert.notEqual(r.new_id, r.jogo);
    const h = s.historico;
    const estoque = Object.fromEntries((await h.prepare("SELECT recurso, tem FROM estoque WHERE jogo = ?").bind(r.jogo).all()).results.map((l) => [l.recurso, l.tem]));
    assert.equal(estoque.carrot, r.carrot);
    assert.equal(estoque.coins, r.coins_end, "o livro do servidor bate com o jogo");
    const q = await h.prepare("SELECT (SELECT count(*) FROM sessoes WHERE jogo = ?1) s, (SELECT count(*) FROM divergencias WHERE jogo = ?1) d, (SELECT count(*) FROM marcos WHERE jogo = ?1 AND marco = 'fase:puppy') m, (SELECT saiu FROM economia_dia WHERE motivo = 'sold' AND recurso = 'carrot') v").bind(r.jogo).first();
    assert.deepEqual(q, { s: 3, d: 0, m: 1, v: 7 });
  } finally {
    await s.fechar();
  }
});
