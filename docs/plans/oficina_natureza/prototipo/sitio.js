// O Sítio: só o bastante para entrar na bancada e no Bosque.
"use strict";

const kS = () => Math.max(LARG / 760, ALT / 1651);
const xS = () => (LARG - 760 * kS()) / 2;
cenas.sitio = {
  passa() {},
  janela() { const k = kS(); return { x: xS() + 298 * k, y: 474 * k, w: 150 * k, h: 118 * k, r: 6 }; },
  morro() { const k = kS(); return { x: xS() + 560 * k, y: 150 * k, w: 120 * k, h: 90 * k, r: 40 * k }; },
  pinta(ui) {
    const k = kS();
    g.drawImage(IMG.sitio, xS(), 0, 760 * k, 1651 * k);
    if (!calmo) for (let i = 0; i < 4; i++) {
      const c = (T * 0.22 + i / 4) % 1, x = xS() + (207 + Math.sin(i * 9 + T) * 6 + c * 26) * k, y = (642 - c * 90) * k;
      g.globalAlpha = Math.sin(c * Math.PI) * 0.55; g.fillStyle = "#fff"; g.beginPath(); g.arc(x, y, (9 + c * 17) * k, 0, 7); g.fill(); g.globalAlpha = 1;
    }
    const pronto = pedidos.some(p => p.feito >= p.quer), feita = Object.values(trabalhos).flat().some(t => t.pronta), p = pedidos.find(q => q.feito < q.quer) || pedidos[0];
    // o balãozinho da bancada mostra o que ela está esperando
    const x = xS() + 372 * k, y = 640 * k + (calmo ? 0 : Math.abs(Math.sin(T * 2.6)) * 6);
    if (ui > 0.02) {
      balao(x, y, 58, 50, x, { embaixo: true, s: ui * afunda("bancada"), dentro: (bx, by, w, h) => { const t = Object.values(trabalhos).flat().find(q => q.pronta); if (t) cabe("i_" + t.id, bx + w / 2, by + h / 2, 38); else pintado(p.peca, bx + w / 2, by + h / 2, 38, cor[p.peca]); } });
      zona("bancada", xS() + 262 * k, 390 * k, 230 * k, 260 * k + 58, entraNaOficina);
      cabecalho(ui);
      const d = { r_feirante: "Feirante", r_nina: "Nina", r_tiro: "Tiro", r_vovo: "Vovó" };
      if (pronto || feita) faixa({ ui, rosto: "r_vovo", nome: "Vovó", frase: "Ficou pronto!", botao: "Ver", ouro: true, toca: entraNaOficina });
      else faixa({ ui, rosto: p.rosto, nome: d[p.rosto], frase: { crate: "Preciso de um caixote!", chew: "Au! Um mordedor!", flower_crown: "Quero uma coroa!", birdhouse: "Uma casinha!", stool: "Quero banquinhos!", garden_fence: "Falta a cerquinha!" }[p.peca] || "Me ajuda?", botao: "Ir", toca: () => { trocaProjeto(p.peca); entraNaOficina(); } });
      const m = this.morro(), mx = m.x + m.w / 2, my = Math.max(m.y + m.h / 2, 200);
      disco(LARG - 40, my, 23, "tronco", { s: ui * afunda("morro"), cheio: 1.4 });
      texto("Bosque", LARG - 40, my + 33, 13, { cor: "#fff", contorno: "#4a5a1e", grosso: 3.6 });
      zona("morro", LARG - 74, my - 30, 74, 74, () => vaiAoBosque());
      g.save(); g.translate(0, (1 - ui) * 100); abas("mapa"); g.restore();
    }
  },
  guia() { return { x: 300, y: topoFaixa + 28 }; },
};
