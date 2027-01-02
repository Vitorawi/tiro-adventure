// Fotografa o painel com um jogo do robô, sem tocar em nada na internet:
//   godot --headless --path ../game -s res://tests/cloud_coverage.gd -- --profile=regular --out=/tmp/a.json
//   node test/fotos.mjs /tmp/fotos /tmp/a.json [/tmp/b.json ...]
import { createRequire } from "node:module";
import { mkdirSync, readFileSync } from "node:fs";
import { novo, pacote, servidor } from "./ajuda.mjs";
import { selo } from "./selo.mjs";

const { chromium } = createRequire(import.meta.url)("playwright");
const [pasta, ...arquivos] = process.argv.slice(2);
mkdirSync(pasta, { recursive: true });
const s = await servidor();
const fim = Date.now() - 3_600_000;
let jogo = "";
for (const arq of arquivos) {
  const d = JSON.parse(readFileSync(arq, "utf8"));
  const volta = fim - d.passos.at(-1)[1];
  const { acesso } = await s.chamar("POST", "/v1/visitante", { aparelho: s.aparelho() });
  jogo = novo();
  // O robô anda sem relógio de tela: aqui o tempo jogado é o das pausas curtas, e uma pausa de 10 min abre outra sessão.
  const sessoes = [];
  let [antes, jogado] = [0, 0];
  const desde = {};
  for (const p of d.passos) {
    const em = Math.max(antes, p[1] + volta);
    if (!sessoes.length || em - antes > 600_000) sessoes.push({ uid: novo(), comecou_em: em, ativo_s: 0, passos: [] });
    else { const g = Math.min(em - antes, 90_000) / 1000; jogado += g; sessoes.at(-1).ativo_s += Math.round(g); }
    antes = em;
    const dados = p[8] ? { ...p[8] } : 0;
    if (dados && p[2] === "marco" && "t" in dados) { dados.t = Math.round(jogado); dados.jogo = Math.round(jogado - (desde.ultima ?? 0)); if (dados.tipo === "main") desde.ultima = jogado; }
    sessoes.at(-1).passos.push([sessoes.at(-1).passos.length + 1, em - sessoes.at(-1).comecou_em, ...p.slice(2, 8), dados]);
  }
  const criado_em = sessoes[0].comecou_em;
  for (const [i, x] of sessoes.entries()) {
    const ult = x.passos.at(-1);
    const r = await s.chamar("POST", "/v1/sincronizar", pacote({
      jogo: { uid: jogo, lugar: 1, canal: "dev", criado_em },
      sessao: { uid: x.uid, comecou_em: x.comecou_em, ativo_s: x.ativo_s, versao: "0.1.9", plataforma: "ios", inicio: i ? undefined : d.inicio, fim: x.comecou_em + ult[1] },
      passos: x.passos, resumo: { capitulo: d.capitulo, fase: d.fase, moedas: d.moedas },
    }), acesso);
    if (r.ate_n !== ult[0]) console.log("recusado", r);
  }
}
const agora = Date.now();
await s.contas.prepare("INSERT INTO codigos (tipo, resumo, criado_em, expira_em) VALUES ('equipe', ?, ?, ?)").bind(selo("tempero-de-teste", "equipe:foto"), agora, agora + 60_000).run();
await s.chamar("POST", "/painel/convite", { convite: "foto", email: "equipe@exemplo.test", senha: "senha-da-equipe" });
const { acesso } = await s.chamar("POST", "/v1/conta/entrar", { email: "equipe@exemplo.test", senha: "senha-da-equipe", aparelho: s.aparelho() });

const nav = await chromium.launch();
const aba = await nav.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, timezoneId: "America/Sao_Paulo" });
aba.on("pageerror", (e) => console.log("ERRO", e.message));
aba.on("console", (m) => m.type() === "error" && console.log("console", m.text()));
await aba.addInitScript((a) => sessionStorage.setItem("acesso", a), acesso);
await aba.goto(s.url + "/painel");
await aba.waitForSelector("nav");
const foto = async (nome) => {
  await aba.waitForTimeout(500);
  const sobra = await aba.evaluate(() => document.documentElement.scrollWidth - innerWidth);
  if (sobra > 0) console.log(nome, "passa da tela em", sobra);
  await aba.screenshot({ path: `${pasta}/${nome}.png`, fullPage: true });
};
for (const b of await aba.locator("nav button").allTextContents()) { await aba.click(`nav button:text-is("${b}")`); await foto(b.toLowerCase().normalize("NFD").replace(/[^a-z]/g, "")); }
await aba.evaluate((j) => abrir("jogo", j), jogo); await foto("um_jogo");
await aba.evaluate((j) => abrir("ritmo", j), jogo); await foto("ritmo_de_um_jogo");
await aba.evaluate((j) => abrir("jogo", j), jogo); await aba.waitForTimeout(400);
await aba.locator("table button.link").first().click(); await foto("uma_sessao");
await nav.close(); await s.fechar(); process.exit();
