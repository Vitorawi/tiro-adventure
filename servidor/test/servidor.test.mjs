import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { gunzipSync } from "node:zlib";
import { marca, novo, pacote, servidor } from "./ajuda.mjs";

let s;
before(async () => { s = await servidor(); });
after(() => s.fechar());

const entrar = async () => (await s.chamar("POST", "/v1/visitante", { aparelho: s.aparelho() })).acesso;
const cartaDe = (jogo, sessao, mais = {}) => ({
  jogo: { uid: jogo, lugar: 1, canal: "dev", criado_em: Date.now() - 1000 },
  sessao: { uid: sessao, comecou_em: Date.now() - 60_000, ativo_s: 50, versao: "abc", plataforma: "ios", ...mais.sessao },
  passos: mais.passos ?? [], resumo: mais.resumo ?? { capitulo: 1, fase: "newborn", moedas: 10 }, save: mais.save,
});
const um = (banco, sql, ...v) => banco.prepare(sql).bind(...v).first();

test("visitante, conta, entrada em outro aparelho e saída", async () => {
  const acesso = await entrar();
  const jogo = novo();
  assert.equal((await s.chamar("POST", "/v1/sincronizar", pacote(cartaDe(jogo, novo())), acesso)).ok, true);
  assert.equal((await s.chamar("POST", "/v1/conta/criar", { email: "a@b", senha: "12345678" }, acesso)).erro, "email_invalido");
  assert.equal((await s.chamar("POST", "/v1/conta/criar", { email: "Lia@exemplo.test", senha: "123" }, acesso)).erro, "senha_curta");
  assert.equal((await s.chamar("POST", "/v1/conta/criar", { email: "Lia@exemplo.test", senha: "cachorro1" }, acesso)).ok, true);
  const guardada = await um(s.contas, "SELECT segredo FROM credenciais");
  assert.match(guardada.segredo, /^pbkdf2-sha256\$100000\$[0-9a-f]{32}\$[0-9a-f]{64}$/);

  const outro = await entrar();
  const jogoDoOutro = novo();
  await s.chamar("POST", "/v1/sincronizar", pacote(cartaDe(jogoDoOutro, novo())), outro);
  assert.equal((await s.chamar("POST", "/v1/conta/criar", { email: "lia@EXEMPLO.test", senha: "cachorro1" }, outro)).erro, "email_ja_usado");
  assert.equal((await s.chamar("POST", "/v1/conta/entrar", { email: "lia@exemplo.test", senha: "errada12", aparelho: s.aparelho() }, outro)).status, 401);
  const dentro = await s.chamar("POST", "/v1/conta/entrar", { email: "lia@exemplo.test", senha: "cachorro1", aparelho: s.aparelho() }, outro);
  assert.deepEqual(new Set(dentro.jogos.map((j) => j.uid)), new Set([jogo, jogoDoOutro]), "os jogos do visitante passaram para a conta");
  assert.equal((await s.chamar("GET", "/v1/conta", undefined, outro)).status, 401, "a entrada de visitante fechou");
  assert.equal((await s.chamar("POST", "/v1/conta/sair", {}, dentro.acesso)).ok, true);
  assert.equal((await s.chamar("GET", "/v1/conta", undefined, dentro.acesso)).status, 401);
});

test("recuperar a senha por e-mail", async () => {
  const acesso = await entrar();
  await s.chamar("POST", "/v1/conta/criar", { email: "rui@exemplo.test", senha: "senha-velha" }, acesso);
  const naoExiste = await s.chamar("POST", "/v1/senha/pedir", { email: "ninguem@exemplo.test" });
  const existe = await s.chamar("POST", "/v1/senha/pedir", { email: "rui@exemplo.test" });
  assert.equal(naoExiste.fala, existe.fala, "a resposta não conta quem tem conta");
  for (let i = 0; i < 50 && s.cartas.length === 0; i++) await new Promise((r) => setTimeout(r, 50));
  assert.equal(s.cartas.length, 1);
  const codigo = /\d{6}/.exec(s.cartas[0].text)[0];
  const trocar = (c) => s.chamar("POST", "/v1/senha/trocar", { email: "rui@exemplo.test", codigo: c, senha: "senha-nova", aparelho: s.aparelho() });
  const errado = codigo === "111111" ? "222222" : "111111";
  assert.equal((await trocar(errado)).erro, "codigo_errado");
  const certo = await trocar(codigo);
  assert.equal(certo.status, 200);
  assert.equal((await trocar(codigo)).status, 401, "o código vale uma vez");
  assert.equal((await s.chamar("GET", "/v1/conta", undefined, acesso)).status, 401, "as entradas antigas fecharam");
  assert.equal((await s.chamar("GET", "/v1/conta", undefined, certo.acesso)).conta.email, "rui@exemplo.test");
  assert.equal((await s.chamar("POST", "/v1/conta/entrar", { email: "rui@exemplo.test", senha: "senha-velha", aparelho: s.aparelho() })).status, 401);

  // Cinco chances por código, nem uma a mais, mesmo tudo ao mesmo tempo.
  await s.chamar("POST", "/v1/senha/pedir", { email: "rui@exemplo.test" });
  for (let i = 0; i < 50 && s.cartas.length === 1; i++) await new Promise((r) => setTimeout(r, 50));
  const dois = /\d{6}/.exec(s.cartas[1].text)[0];
  await Promise.all(Array.from({ length: 5 }, () => trocar(dois === "111111" ? "222222" : "111111")));
  assert.equal((await trocar(dois)).status, 401);
});

test("muitas tentativas de senha param", async () => {
  const r = [];
  for (let i = 0; i < 12; i++) r.push((await s.chamar("POST", "/v1/conta/entrar", { email: "x@exemplo.test", senha: "chute-" + i, aparelho: s.aparelho() })).status);
  assert.deepEqual([r[9], r[10], r[11]], [401, 429, 429]);
});

test("passos, estoque e economia: repetir não conta duas vezes", async () => {
  const acesso = await entrar();
  const [jogo, sessao] = [novo(), novo()];
  const passos = [
    [1, 1000, "harvest", "carrot", "map:farm", 10, { carrot: 3 }, { harvest: 1, "produce:carrot": 3 }, 0],
    [2, 2000, "sold", "carrot", "map:farm", 22, { carrot: -2, coins: 12 }, { sold: 2 }, 0],
    [3, 2500, "marco", "capitulo:2", "pet", 22, 0, 0, { a: 40 }],
  ];
  const c = cartaDe(jogo, sessao, { passos, sessao: { inicio: { coins: 10 } }, resumo: { capitulo: 2, fase: "puppy", moedas: 22 } });
  const juntos = await Promise.all([1, 2, 3].map(() => s.chamar("POST", "/v1/sincronizar", pacote(c), acesso)));
  assert.ok(juntos.some((r) => r.ate_n === 3) && juntos.every((r) => r.ate_n === 3 || r.status === 409), JSON.stringify(juntos.map((r) => r.status)));
  assert.equal((await s.chamar("POST", "/v1/sincronizar", pacote(c), acesso)).ate_n, 3);
  const h = s.historico;
  assert.equal((await um(h, "SELECT count(*) q FROM passos WHERE sessao = (SELECT id FROM sessoes WHERE uid = ?)", sessao)).q, 3);
  assert.deepEqual(await um(h, "SELECT tem, entrou, saiu FROM estoque WHERE jogo = ? AND recurso = 'carrot'", jogo), { tem: 1, entrou: 3, saiu: 2 });
  assert.deepEqual(await um(h, "SELECT tem, entrou, saiu FROM estoque WHERE jogo = ? AND recurso = 'coins'", jogo), { tem: 22, entrou: 12, saiu: 0 });
  assert.deepEqual(await um(h, "SELECT entrou, saiu, vezes FROM economia_dia WHERE motivo = 'sold' AND recurso = 'coins'"), { entrou: 12, saiu: 0, vezes: 1 });
  assert.deepEqual(await um(h, "SELECT sessoes, passos, ativo_s, capitulo, fase, moedas FROM jogadores WHERE jogo = ?", jogo),
    { sessoes: 1, passos: 3, ativo_s: 50, capitulo: 2, fase: "puppy", moedas: 22 });
  assert.equal((await um(h, "SELECT ativo_s FROM marcos WHERE jogo = ?", jogo)).ativo_s, 40);
  const extrato = (await h.prepare("SELECT motivo, recurso, mudou FROM extrato WHERE jogo = ? ORDER BY n, recurso").bind(jogo).all()).results;
  assert.deepEqual(extrato, [{ motivo: "harvest", recurso: "carrot", mudou: 3 }, { motivo: "sold", recurso: "carrot", mudou: -2 }, { motivo: "sold", recurso: "coins", mudou: 12 }]);

  // O pacote seguinte leva o último passo de novo mais um novo; só o novo entra.
  const mais = cartaDe(jogo, sessao, { passos: [passos[2], [4, 9000, "feed", "carrot", "pet", 22, { carrot: -1 }, 0, 0]], sessao: { ativo_s: 80, fim: true } });
  assert.equal((await s.chamar("POST", "/v1/sincronizar", pacote(mais), acesso)).ate_n, 4);
  assert.deepEqual(await um(h, "SELECT sessoes, passos, ativo_s FROM jogadores WHERE jogo = ?", jogo), { sessoes: 1, passos: 4, ativo_s: 80 });
  assert.ok((await um(h, "SELECT terminou_em t FROM sessoes WHERE uid = ?", sessao)).t > 0);

  // A próxima sessão abre com um saldo que o livro não explica.
  await s.chamar("POST", "/v1/sincronizar", pacote(cartaDe(jogo, novo(), { sessao: { inicio: { coins: 500 } } })), acesso);
  assert.deepEqual(await um(h, "SELECT recurso, esperado, veio FROM divergencias WHERE jogo = ?", jogo), { recurso: "coins", esperado: 22, veio: 500 });
  assert.equal((await um(h, "SELECT tem FROM estoque WHERE jogo = ? AND recurso = 'coins'", jogo)).tem, 500);
});

test("jogo salvo: revisões, conflito entre aparelhos e volta igual", async () => {
  const acesso = await entrar();
  const jogo = novo();
  const mandar = (txt, base) => s.chamar("POST", "/v1/sincronizar",
    pacote(cartaDe(jogo, novo(), { save: { rev_base: base, salvo_em: Date.now(), versao_save: 47, marca: marca(txt) } }), txt), acesso);
  const textos = ["um", "dois", "três"].map((x) => JSON.stringify({ x, lixo: x.repeat(5000) }));
  assert.equal((await mandar(textos[0], 0)).rev, 1);
  assert.equal((await mandar(textos[0], 0)).rev, 1, "a resposta se perdeu: mandar igual não cria outra");
  assert.equal((await mandar(textos[1], 1)).rev, 2);
  const conflito = await mandar(textos[2], 1);
  assert.equal(conflito.conflito.rev, 2);
  const vale = await s.chamar("GET", `/v1/jogos/${jogo}/copia`, undefined, acesso);
  assert.equal(gunzipSync(vale.bytes).toString(), textos[1]);
  assert.equal(vale.cab.get("X-Rev"), "2");
  assert.equal(gunzipSync((await s.chamar("GET", `/v1/jogos/${jogo}/copia?conflito=1`, undefined, acesso)).bytes).toString(), textos[2], "a outra cópia está guardada");
  assert.equal((await mandar(textos[2], 2)).rev, 3, "a pessoa escolheu o deste aparelho");
  assert.equal((await um(s.contas, "SELECT count(*) q FROM copias c JOIN jogos j ON j.id = c.jogo_id WHERE j.uid = ?", jogo)).q, 1, "fica só a última do dia");
  const intruso = await entrar();
  assert.equal((await s.chamar("GET", `/v1/jogos/${jogo}/copia`, undefined, intruso)).status, 404);
  assert.equal((await s.chamar("POST", "/v1/sincronizar", pacote(cartaDe(jogo, novo())), intruso)).erro, "jogo_de_outra_conta");
});

test("pacotes estranhos são recusados", async () => {
  const acesso = await entrar();
  const erro = async (b, a = acesso) => (await s.chamar("POST", "/v1/sincronizar", b, a)).erro;
  assert.equal(await erro(pacote(cartaDe(novo(), novo())), null), "sem_acesso");
  assert.equal(await erro(new Uint8Array([1, 2])), "pacote_vazio");
  assert.equal(await erro(new Uint8Array([255, 255, 0, 0, 1])), "pacote_cortado");
  assert.equal(await erro(new Uint8Array([2, 0, 0, 0, 1, 2])), "carta_invalida");
  assert.equal(await erro(pacote({ ...cartaDe(novo(), novo()), esq: 9 })), "esquema_desconhecido");
  const prod = cartaDe(novo(), novo());
  prod.jogo.canal = "prod";
  assert.equal(await erro(pacote(prod)), "canal_errado");
  const bomba = pacote({ lixo: "a".repeat(6_000_000) });
  assert.equal(await erro(bomba), "grande_demais");
});

test("apagar a conta leva tudo, e a limpeza tira o histórico", async () => {
  const acesso = await entrar();
  const jogo = novo();
  await s.chamar("POST", "/v1/sincronizar", pacote(cartaDe(jogo, novo(), { passos: [[1, 1, "feed", "", "", 0, { carrot: 1 }, 0, 0]] })), acesso);
  await s.chamar("POST", "/v1/conta/criar", { email: "tchau@exemplo.test", senha: "cachorro1" }, acesso);
  assert.equal((await s.chamar("DELETE", "/v1/conta", { senha: "outra-coisa" }, acesso)).status, 401);
  assert.equal((await s.chamar("DELETE", "/v1/conta", { senha: "cachorro1" }, acesso)).ok, true);
  assert.equal(await um(s.contas, "SELECT 1 FROM contas WHERE email_chave = 'tchau@exemplo.test'"), null);
  assert.equal(await um(s.contas, "SELECT 1 FROM jogos WHERE uid = ?", jogo), null);
  const w = await s.mf.getWorker("tiro");
  await w.scheduled({ cron: "20 7 * * *" });
  for (const t of ["sessoes", "jogadores", "estoque", "jogadores_dia", "apagar"])
    assert.equal(await um(s.historico, `SELECT 1 FROM ${t} WHERE jogo = ?`, jogo), null, t);
});

test("painel: convite vale uma vez e só a equipe entra", async () => {
  const { selo } = await import("./selo.mjs");
  const agora = Date.now();
  await s.contas.prepare("INSERT INTO codigos (tipo, resumo, criado_em, expira_em) VALUES ('equipe', ?, ?, ?)")
    .bind(selo("tempero-de-teste", "equipe:convite-1"), agora, agora + 60_000).run();
  const aceitar = (convite, email) => s.chamar("POST", "/painel/convite", { convite, email, senha: "senha-da-equipe" });
  assert.equal((await aceitar("errado", "chefe@exemplo.test")).status, 401);
  assert.equal((await aceitar("convite-1", "chefe@exemplo.test")).ok, true);
  assert.equal((await aceitar("convite-1", "outro@exemplo.test")).status, 401);
  const { acesso } = await s.chamar("POST", "/v1/conta/entrar", { email: "chefe@exemplo.test", senha: "senha-da-equipe", aparelho: s.aparelho() });
  for (const r of ["geral", "marcos", "economia", "jogos", "jogo?jogo=x", "passos?sessao=1", "ritmo", "ritmo?jogo=x", "nomes"])
    assert.equal((await s.chamar("GET", "/painel/api/" + r, undefined, acesso)).status, 200, r);
  assert.equal((await s.chamar("GET", "/painel/api/geral", undefined, await entrar())).status, 403);
  assert.equal((await s.chamar("GET", "/painel/api/geral")).status, 401);
});

test("ritmo: cada missão, capítulo e partida vira número no painel", async () => {
  const agora = Date.now() - 1_000_000;
  const passo = (n, seg, tipo, alvo, dados) => [n, seg * 1000, tipo, alvo, "pet", 0, 0, 0, dados];
  const umJogo = async (folga) => {
    const jogo = novo();
    const passos = [
      passo(1, 60, "marco", "missao:welcome", { cap: 1, tipo: "main", quem: "lais", t: 60, aberta: 60, jogo: 50 + folga }),
      passo(2, 100, "marco", "capitulo:1", { cap: 1, t: 100, moedas: 10, fase: "newborn", feito: { harvest: 2, "harvest:carrot": 2 } }),
      passo(3, 150, "jogo", "bolinha", { cap: 2, nivel: 1, estrelas: 1, pontos: 300, s: 35 }),
      passo(4, 200, "jogo", "bolinha", { cap: 2, nivel: 1, estrelas: 3, pontos: 900, s: 35 }),
      passo(5, 210, "jogo", "bolinha", { cap: 2, nivel: 1, desistiu: 1, s: 5 }),
      passo(6, 400, "marco", "capitulo:2", { cap: 2, t: 250 + folga, moedas: 30, fase: "puppy", feito: { harvest: 7, "harvest:carrot": 5, "harvest:potato": 2 } }),
    ];
    const c = cartaDe(jogo, novo(), { passos, sessao: { comecou_em: agora } });
    c.jogo.criado_em = agora;
    assert.equal((await s.chamar("POST", "/v1/sincronizar", pacote(c), await entrar())).ate_n, 6);
    return jogo;
  };
  const [a] = [await umJogo(0), await umJogo(20)];
  const { acesso } = await s.chamar("POST", "/v1/conta/entrar", { email: "chefe@exemplo.test", senha: "senha-da-equipe", aparelho: s.aparelho() });
  const ver = (q) => s.chamar("GET", "/painel/api/ritmo" + q, undefined, acesso);
  const so = await ver("?jogo=" + a);
  assert.deepEqual(so.capitulos.map((c) => [c.capitulo, c.jogado, c.passou, c.missoes, c.partidas, c.estrelas, c.feito]), [
    [1, 100, 100, 1, 0, 0, { harvest: 2, "harvest:carrot": 2 }],
    [2, 150, 300, 0, 3, 4, { harvest: 5, "harvest:carrot": 3, "harvest:potato": 2 }],
  ]);
  assert.deepEqual(so.minijogos.map((m) => [m.minijogo, m.nivel, m.partidas, m.estrelas, m.segundos, m.tres]), [["bolinha", 1, 3, 2, 35, 2]]);
  const todos = await ver("?dias=30");
  assert.equal(todos.capitulos.find((c) => c.capitulo === 2).jogado, 160, "o do meio da fila entre dois jogos");
  const m = todos.missoes.find((l) => l.missao === "welcome");
  assert.deepEqual([m.jogos, m.jogando, m.aberta, m.quem, m.cap], [2, 60, 60, "lais", 1]);
  const d = await s.chamar("GET", "/painel/api/jogo?jogo=" + a, undefined, acesso);
  assert.equal(d.partidas.length, 3);
  assert.deepEqual(d.marcos.filter((l) => l.marco.startsWith("capitulo:")).map((l) => l.ativo_s), [100, 250], "o fim do capítulo guarda o tempo de jogo de verdade");
});

test("teto do dia: segura o histórico, nunca o jogo salvo", async () => {
  const t = await servidor({ TETO_LINHAS_DIA: "5" });
  try {
    const { acesso } = await t.chamar("POST", "/v1/visitante", { aparelho: t.aparelho() });
    const [jogo, sessao] = [novo(), novo()];
    const passo = (n) => [n, n, "feed", "", "", 0, 0, 0, 0];
    assert.equal((await t.chamar("POST", "/v1/sincronizar", pacote(cartaDe(jogo, sessao, { passos: [passo(1)] })), acesso)).ate_n, 1);
    const r = await t.chamar("POST", "/v1/sincronizar",
      pacote(cartaDe(jogo, sessao, { passos: [passo(2)], save: { rev_base: 0, versao_save: 47, marca: marca("oi") } }), "oi"), acesso);
    assert.deepEqual([r.ate_n, r.pausa_s, r.rev], [1, 3600, 1]);
  } finally {
    await t.fechar();
  }
});
