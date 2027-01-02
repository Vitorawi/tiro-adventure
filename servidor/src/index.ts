import type { Ambiente } from "./ambiente";
import * as contas from "./contas";
import { json, preflight, Recusa } from "./http";
import { limpar } from "./limpeza";
import { aceitarConvite, painel } from "./painel";
import paginaPainel from "./painel.html";
import { sincronizar } from "./sincronizar";

async function atender(pedido: Request, amb: Ambiente, ctx: ExecutionContext): Promise<Response> {
  const url = new URL(pedido.url);
  const rota = `${pedido.method} ${url.pathname}`;
  switch (rota) {
    case "POST /v1/sincronizar": return sincronizar(amb, pedido);
    case "POST /v1/visitante": return contas.visitante(amb, pedido);
    case "POST /v1/conta/criar": return contas.criar(amb, pedido);
    case "POST /v1/conta/entrar": return contas.entrar(amb, pedido);
    case "POST /v1/conta/sair": return contas.sair(amb, pedido);
    case "GET /v1/conta": return contas.minhaConta(amb, pedido);
    case "DELETE /v1/conta": return contas.apagarConta(amb, pedido);
    case "POST /v1/senha/pedir": return contas.pedirSenha(amb, pedido, ctx);
    case "POST /v1/senha/trocar": return contas.trocarSenha(amb, pedido);
    case "GET /v1/saude": return json({ ok: true, canal: amb.CANAL });
    case "POST /painel/convite": return aceitarConvite(amb, pedido);
    case "GET /painel":
      return new Response(paginaPainel, {
        headers: {
          "Content-Type": "text/html; charset=utf-8",
          "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; img-src data:; frame-ancestors 'none'; base-uri 'none'; form-action 'none'",
          "X-Content-Type-Options": "nosniff",
          "Referrer-Policy": "no-referrer",
          "X-Robots-Tag": "noindex",
        },
      });
  }
  const jogo = /^\/v1\/jogos\/([0-9a-f]{32})(\/copia)?$/.exec(url.pathname);
  if (jogo && pedido.method === "GET" && jogo[2]) return contas.baixarCopia(amb, pedido, jogo[1]);
  if (jogo && pedido.method === "DELETE" && !jogo[2]) return contas.apagarJogo(amb, pedido, jogo[1]);
  if (pedido.method === "GET" && url.pathname.startsWith("/painel/api/")) return painel(amb, pedido, url);
  throw new Recusa(404, "nao_existe");
}

export default {
  async fetch(pedido, amb, ctx): Promise<Response> {
    if (pedido.method === "OPTIONS") return preflight();
    try {
      return await atender(pedido, amb, ctx);
    } catch (e) {
      if (e instanceof Recusa) return json({ erro: e.erro, fala: e.fala }, e.status);
      console.error(JSON.stringify({ o: "erro", rota: new URL(pedido.url).pathname, erro: String(e), pilha: e instanceof Error ? e.stack : "" }));
      return json({ erro: "servidor", fala: "Algo deu errado. Tente de novo." }, 500);
    }
  },
  async scheduled(_evento, amb): Promise<void> {
    console.log(JSON.stringify({ o: "limpeza", ...(await limpar(amb)) }));
  },
} satisfies ExportedHandler<Ambiente>;
