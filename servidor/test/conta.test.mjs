// As telas da conta no jogo de verdade (Godot, sem tela) contra o servidor de verdade: criar, esquecer a senha, trazer o jogo, sair e apagar.
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { servidor } from "./ajuda.mjs";

const pasta = fileURLToPath(new URL("../../game", import.meta.url));

test("as telas da conta funcionam do começo ao fim", { timeout: 110_000 }, async () => {
  const s = await servidor();
  const arquivo = join(mkdtempSync(join(tmpdir(), "tiro-")), "codigo");
  const correio = setInterval(() => {
    if (s.cartas.length > 0) writeFileSync(arquivo, /\d{6}/.exec(s.cartas.at(-1).text)[0]);
  }, 50);
  try {
    const saida = await new Promise((ok, erro) => {
      let t = "";
      const p = spawn(process.env.GODOT_BIN ?? "godot", ["--headless", "--path", pasta, "-s", "res://tests/account_live.gd", "--", `--cloud=${s.url}`, `--code=${arquivo}`]);
      p.stdout.on("data", (d) => (t += d));
      p.stderr.on("data", (d) => (t += d));
      p.on("error", erro);
      p.on("close", () => ok(t));
      setTimeout(() => p.kill(), 100_000).unref();
    });
    const r = JSON.parse(/RESULT (.*)/.exec(saida)?.[1] ?? assert.fail(saida.slice(-3000)));
    assert.deepEqual(r, {
      created: true, new_game: true, wrong: "E-mail ou senha não conferem.", asked: true, bad_code: "Código errado ou vencido.",
      choose: true, brought: true, restarted: true, left: true, back: true, bad_delete: "A senha não confere.", deleted: true, still_here: true,
    });
    assert.equal((await s.contas.prepare("SELECT count(*) n FROM contas WHERE email IS NOT NULL").first()).n, 0, "a conta apagada não deixa e-mail");
  } finally {
    clearInterval(correio);
    await s.fechar();
  }
});
