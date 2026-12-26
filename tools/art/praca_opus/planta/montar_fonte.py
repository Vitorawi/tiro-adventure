#!/usr/bin/env python3
"""Leva a primeira prévia (previa/) para dentro da planta, sem refazer nada.

A cena é a mesma, linha por linha. Só mudam os nomes que brigariam com os da planta
(os ids e as duas variáveis globais), e entram três portinhas: continuar, noite e tamanho.
Grava pagina/fonte_perto.js e pagina/arte_perto.js. Rode de novo se a prévia mudar.
"""
from pathlib import Path

AQUI = Path(__file__).resolve().parent
PREVIA, PAGINA = AQUI.parent / "previa", AQUI / "pagina"

TROCAS = [
    ("getElementById('cena')", "getElementById('perto-cena')"),
    ("getElementById('dica')", "getElementById('perto-dica')"),
    ("getElementById('espera')", "getElementById('perto-espera')"),
    # parada, a cena não gasta nada; ao voltar, o relógio recomeça de agora
    ("parar() { manual = true; },",
     "parar() { manual = true; }, continuar() { if (!manual) return; manual = false; requestAnimationFrame((t) => { antes = t; requestAnimationFrame(roda); }); },\n"
     "  noite(v) { if (v !== undefined) noite = noiteAlvo = v ? 1 : 0; return !!noiteAlvo; }, passo, desenha, fonte: () => ({ x: (FONTE.x - cam) * S, y: fy(560) * S, u: S, W, meio: FONTE.x - VW / 2 }),\n "),
    # entrar sem engasgar: as imagens são abertas fora da linha do jogo e sobem uma por quadro
    ("const im = async (s) => { const i = new Image(); i.src = s; await i.decode(); return i; };",
     "const folga = () => new Promise((ok) => requestAnimationFrame(() => setTimeout(ok, 0)));\n"
     "  const im = async (s) => { try { const v = s.indexOf(','), l = atob(s.slice(v + 1)), n = l.length, u = new Uint8Array(n); for (let i = 0; i < n; i++) u[i] = l.charCodeAt(i); const b = await createImageBitmap(new Blob([u], { type: s.slice(5, s.indexOf(';')) }), { premultiplyAlpha: 'premultiply' }); return b; } catch (e) { const i = new Image(); i.src = s; await i.decode(); return i; } };"),
    ("const [fundo, chao, arvore, atlas, tiroI] = await Promise.all(['fundo', 'chao', 'arvore', 'atlas', 'tiro'].map(n => im(ARTE[n])));",
     "const abrindo = []; for (const n of ['fundo', 'chao', 'arvore', 'atlas', 'tiro']) { await folga(); abrindo.push(im(ARTE[n])); } const [fundo, chao, arvore, atlas, tiroI] = await Promise.all(abrindo);"),
    ("TX = { fundo: textura(fundo), chao: textura(chao), arvore: textura(arvore), atlas: textura(atlas), tiro: textura(tiroI), fx: textura(desenhoEfeitos()), jato: textura(desenhoJato(), true) };",
     "TX = {}; for (const [n, i] of Object.entries({ fundo, chao, arvore, atlas, tiro: tiroI })) { await folga(); TX[n] = textura(i); if (i !== arvore) i.close?.(); }\n"
     "  await folga(); TX.fx = textura(desenhoEfeitos()); TX.jato = textura(desenhoJato(), true); await folga();"),
    ("  medir(); cam = entre(88, 0, MUNDO - VW);", "  arvore.close?.(); await folga(); medir(); cam = entre(88, 0, MUNDO - VW);"),
    ("  desenha(); espera.classList.add('fim');", "  await folga(); desenha(); await folga(); espera.classList.add('fim');"),
]


def main() -> None:
    cena = (PREVIA / "cena.js").read_text(encoding="utf-8")
    for de, para in TROCAS:
        if cena.count(de) != 1:
            raise SystemExit(f"a prévia mudou: não achei uma vez só {de!r}")
        cena = cena.replace(de, para)
    cena = cena.replace("window.PRACA", "window.FONTINHA").replace("ARTE", "ARTE_PERTO")
    (PAGINA / "fonte_perto.js").write_text("// Gerado por montar_fonte.py a partir de previa/cena.js. Não edite aqui.\n" + cena, encoding="utf-8")
    arte = (PREVIA / "arte.js").read_text(encoding="utf-8")
    (PAGINA / "arte_perto.js").write_text(arte.replace("window.ARTE", "window.ARTE_PERTO", 1), encoding="utf-8")


if __name__ == "__main__":
    main()
