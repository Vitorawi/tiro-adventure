import type { Ambiente } from "./ambiente";
import { exigir, frear } from "./contas";
import { selo, guardarSenha, iguais } from "./cripto";
import nomes from "./nomes.json";
import { ritmo } from "./ritmo";
import { dia, inteiro, json, lerJson, Recusa, texto } from "./http";

/** Consultas do painel. Só leitura, só para contas com papel "equipe". */
export async function painel(amb: Ambiente, pedido: Request, url: URL): Promise<Response> {
  const quem = await exigir(amb, pedido);
  if (quem.papel !== "equipe") throw new Recusa(403, "so_equipe", "Esta conta não abre o painel.");
  const H = amb.HISTORICO;
  const q = url.searchParams;
  const dias = inteiro(Number(q.get("dias") ?? 30), 1, 365);
  const desde = dia(Date.now() - (dias - 1) * 86_400_000);
  const todos = async (sql: string, ...v: unknown[]) => (await H.prepare(sql).bind(...v).all()).results;
  const jogo = texto(q.get("jogo"), 32);

  switch (url.pathname.slice("/painel/api/".length)) {
    case "geral": {
      const [hoje, serie, capitulos, sessoes, diverge, uso] = await H.batch([
        H.prepare("SELECT count(*) AS jogos, sum(visto_em > ?) AS hoje, coalesce(avg(sessoes), 0) AS sessoes, coalesce(avg(ativo_s), 0) AS ativo_s FROM jogadores")
          .bind(Date.now() - 86_400_000),
        H.prepare("SELECT dia, count(*) AS jogos, sum(ativo_s) AS ativo_s, sum(passos) AS passos FROM jogadores_dia WHERE dia >= ? GROUP BY dia ORDER BY dia").bind(desde),
        H.prepare("SELECT coalesce(capitulo, 0) AS capitulo, count(*) AS jogos FROM jogadores GROUP BY 1 ORDER BY 1"),
        H.prepare("SELECT count(*) AS total, coalesce(avg(ativo_s), 0) AS ativo_s FROM sessoes WHERE comecou_em >= ?").bind(Date.now() - dias * 86_400_000),
        H.prepare("SELECT count(*) AS total FROM divergencias WHERE em >= ?").bind(Date.now() - dias * 86_400_000),
        H.prepare("SELECT dia, pedidos, linhas FROM uso ORDER BY dia DESC LIMIT 7"),
      ]);
      return json({ hoje: hoje.results[0], serie: serie.results, capitulos: capitulos.results, sessoes: sessoes.results[0],
        divergencias: diverge.results[0], uso: uso.results, teto: Number(amb.TETO_LINHAS_DIA) });
    }
    case "marcos": // quantos chegaram e em quantos minutos de jogo (a do meio, que não se engana com quem deixou aberto)
      return json(await todos(
        `SELECT marco, max(total) AS jogos, avg(ativo_s) AS ativo_s, min(em) AS primeiro FROM (
           SELECT marco, ativo_s, em, row_number() OVER (PARTITION BY marco ORDER BY ativo_s) AS i, count(*) OVER (PARTITION BY marco) AS total
           FROM marcos) WHERE i IN ((total + 1) / 2, (total + 2) / 2) GROUP BY marco ORDER BY jogos DESC, ativo_s`));
    case "nomes":
      return json(nomes);
    case "ritmo":
      return json(await ritmo(H, jogo, Date.now() - dias * 86_400_000));
    case "economia":
      return json({
        recursos: await todos("SELECT recurso, sum(entrou) AS entrou, sum(saiu) AS saiu, sum(vezes) AS vezes FROM economia_dia WHERE dia >= ? GROUP BY recurso ORDER BY sum(vezes) DESC LIMIT 200", desde),
        motivos: await todos("SELECT motivo, sum(entrou) AS entrou, sum(saiu) AS saiu, sum(vezes) AS vezes FROM economia_dia WHERE dia >= ? AND recurso = ? GROUP BY motivo ORDER BY sum(entrou) + sum(saiu) DESC", desde, texto(q.get("recurso"), 80) || "coins"),
      });
    case "jogos":
      return json(await todos("SELECT jogo, canal, plataforma, criado_em, visto_em, sessoes, passos, ativo_s, versao, capitulo, fase, moedas FROM jogadores ORDER BY visto_em DESC LIMIT 200"));
    case "jogo":
      return json({
        jogador: (await todos("SELECT * FROM jogadores WHERE jogo = ?", jogo))[0] ?? null,
        sessoes: await todos("SELECT id, comecou_em, visto_em, terminou_em, ativo_s, ultimo_n, versao, plataforma FROM sessoes WHERE jogo = ? ORDER BY comecou_em DESC LIMIT 200", jogo),
        estoque: await todos("SELECT recurso, tem, entrou, saiu, primeiro_em, ultimo_em FROM estoque WHERE jogo = ? ORDER BY ultimo_em DESC", jogo),
        marcos: await todos("SELECT marco, em, ativo_s, dados FROM marcos WHERE jogo = ? ORDER BY em", jogo),
        partidas: await todos("SELECT em, minijogo, alvo, capitulo, nivel, estrelas, pontos, segundos, desistiu FROM partidas WHERE jogo = ? ORDER BY em DESC LIMIT 300", jogo),
        divergencias: await todos("SELECT em, recurso, esperado, veio FROM divergencias WHERE jogo = ? ORDER BY em DESC LIMIT 100", jogo),
      });
    case "passos":
      return json(await todos(
        "SELECT n, em, tipo, alvo, onde, moedas, eco, conta, dados FROM passos WHERE sessao = ? AND n > ? ORDER BY n LIMIT 500",
        inteiro(Number(q.get("sessao"))), inteiro(Number(q.get("depois") ?? 0))));
    default:
      throw new Recusa(404, "nao_existe");
  }
}

/** O convite de equipe abre uma conta que entra no painel. Vale uma vez; o código é criado direto no banco. */
export async function aceitarConvite(amb: Ambiente, pedido: Request): Promise<Response> {
  await frear(amb, `convite:${(await selo(amb.TEMPERO, pedido.headers.get("CF-Connecting-IP") ?? "local")).slice(0, 24)}`, 20, 3_600_000);
  const corpo = await lerJson(pedido);
  const convite = await selo(amb.TEMPERO, `equipe:${texto(corpo.convite, 100)}`);
  const email = texto(corpo.email, 200).trim();
  const senha = texto(corpo.senha, 200);
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email)) throw new Recusa(400, "email_invalido", "Confira o e-mail.");
  if (senha.length < 10) throw new Recusa(400, "senha_curta", "A senha do painel precisa de 10 letras ou mais.");
  const agora = Date.now();
  const l = await amb.CONTAS.prepare("SELECT id, resumo FROM codigos WHERE tipo = 'equipe' AND usado_em IS NULL AND expira_em > ? AND resumo = ?")
    .bind(agora, convite).first<{ id: number; resumo: string }>();
  if (!l || !iguais(l.resumo, convite)) throw new Recusa(401, "convite_vencido", "Este convite já foi usado ou venceu.");
  if (await amb.CONTAS.prepare("SELECT 1 FROM contas WHERE email_chave = ?").bind(email.toLowerCase()).first())
    throw new Recusa(409, "email_ja_usado", "Este e-mail já tem conta.");
  const segredo = await guardarSenha(amb.TEMPERO, senha);
  const usou = await amb.CONTAS.prepare("UPDATE codigos SET usado_em = ? WHERE id = ? AND usado_em IS NULL").bind(agora, l.id).run();
  if (usou.meta.changes !== 1) throw new Recusa(401, "convite_vencido", "Este convite já foi usado ou venceu.");
  const c = await amb.CONTAS.prepare(
    "INSERT INTO contas (uid, tipo, papel, email, email_chave, criada_em, vista_em) VALUES (lower(hex(randomblob(16))), 'jogador', 'equipe', ?, ?, ?, ?) RETURNING id",
  ).bind(email, email.toLowerCase(), agora, agora).first<{ id: number }>();
  await amb.CONTAS.prepare("INSERT INTO credenciais (conta_id, tipo, segredo, criada_em, trocada_em) VALUES (?, 'senha', ?, ?, ?)")
    .bind(c!.id, segredo, agora, agora).run();
  return json({ ok: true });
}
