import type { Ambiente } from "./ambiente";
import { dia } from "./http";

/** Uma vez por dia (e em pedaços, para caber no limite): tira o que venceu e atende quem apagou a conta. */
export async function limpar(amb: Ambiente, agora = Date.now()): Promise<Record<string, number>> {
  const C = amb.CONTAS;
  const H = amb.HISTORICO;
  const corte = agora - Number(amb.GUARDAR_DIAS) * 86_400_000;
  const r = await C.batch([
    C.prepare("DELETE FROM acessos WHERE expira_em < ?").bind(agora),
    C.prepare("DELETE FROM codigos WHERE expira_em < ?").bind(agora - 86_400_000),
    C.prepare("DELETE FROM freios WHERE ate < ?").bind(agora),
    C.prepare("DELETE FROM copias WHERE motivo = 'normal' AND dia < ? AND rev <> (SELECT rev FROM jogos WHERE id = jogo_id)")
      .bind(dia(agora - 14 * 86_400_000)),
  ]);

  const { results: apagados } = await H.prepare("SELECT jogo FROM apagar LIMIT 20").all<{ jogo: string }>();
  for (const { jogo } of apagados) {
    await H.batch([
      H.prepare("DELETE FROM passos WHERE sessao IN (SELECT id FROM sessoes WHERE jogo = ?)").bind(jogo),
      ...["sessoes", "jogadores", "estoque", "jogadores_dia", "marcos", "partidas", "divergencias", "apagar"]
        .map((t) => H.prepare(`DELETE FROM ${t} WHERE jogo = ?`).bind(jogo)),
    ]);
  }
  // O passo a passo antigo sai; a sessão, o estoque e os resumos por dia ficam.
  const { results: velhas } = await H.prepare("SELECT id FROM sessoes WHERE visto_em < ? AND limpa = 0 LIMIT 200").bind(corte).all<{ id: number }>();
  const ids = JSON.stringify(velhas.map((v) => v.id));
  if (velhas.length > 0)
    await H.batch([
      H.prepare("DELETE FROM passos WHERE sessao IN (SELECT value FROM json_each(?))").bind(ids),
      H.prepare("UPDATE sessoes SET limpa = 1 WHERE id IN (SELECT value FROM json_each(?))").bind(ids),
    ]);
  return { acessos: r[0].meta.changes, copias: r[3].meta.changes, jogos_apagados: apagados.length, sessoes_limpas: velhas.length };
}
