"""Relatório de desempenho: transforma o JSON do gravador (PerfRecorder, DEV → Desempenho) em Markdown.

Uso:
  py -X utf8 -I tools\\perf_report.py <arquivo.json> [--out build/perf/<nome>.md]

Só biblioteca padrão. Sem --out, grava em build/perf/<nome do arquivo>.md e também imprime o resumo.
"""
import argparse
import json
import os
import statistics
import sys

SLOW_MS = 50.0


# --- utilitários ----------------------------------------------------------------------------

def fmt(value, digits=1):
    if isinstance(value, float):
        return f"{value:.{digits}f}"
    return str(value)


def table(headers, rows):
    out = ["| " + " | ".join(headers) + " |", "|" + "|".join("---" for _ in headers) + "|"]
    for row in rows:
        out.append("| " + " | ".join(str(c) for c in row) + " |")
    return "\n".join(out)


def mb(value):
    return value / 1048576.0


def percentile(values, q):
    if not values:
        return 0.0
    ordered = sorted(values)
    index = min(len(ordered) - 1, max(0, int(round(q * (len(ordered) - 1)))))
    return ordered[index]


def slope_per_minute(points):
    """Inclinação (unidade/min) por mínimos quadrados de [(t_s, valor)]."""
    if len(points) < 3:
        return 0.0
    xs = [p[0] for p in points]
    ys = [p[1] for p in points]
    mx = statistics.fmean(xs)
    my = statistics.fmean(ys)
    den = sum((x - mx) ** 2 for x in xs)
    if den == 0:
        return 0.0
    return sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / den * 60.0


def context_label(item):
    parts = [item.get("tab") or "?", item.get("world") or "-"]
    if item.get("sheet"):
        parts.append("folha")
    if item.get("tray"):
        parts.append(item["tray"])
    if item.get("modal"):
        parts.append("cartão")
    return " / ".join(parts)


# --- seções do relatório -----------------------------------------------------------------------

def sec_header(data):
    h = data.get("header", {})
    state = h.get("state", {})
    web = data.get("web", {}) or {}
    dev = web.get("device", {}) or {}
    rows = [
        ("Versão", f"{h.get('version', '?')} ({h.get('channel', '?')}) {h.get('date', '')}"),
        ("Aparelho", f"{h.get('os', '?')} {h.get('model', '')}".strip()),
        ("Godot / renderer", f"{h.get('godot', '?')} / {h.get('renderer', '?')}"),
        ("GPU", f"{h.get('adapter', '?')} ({h.get('vendor', '?')})"),
        ("Janela / viewport", f"{h.get('window')} / {h.get('viewport')} (escala {h.get('content_scale')})"),
        ("CPU", f"{h.get('cpu_count', '?')} núcleos"),
        ("Gravação", f"{h.get('started_at', '?')} · {fmt(float(h.get('duration', 0.0)))} s · terminou por {h.get('stopped_by', '?')}"),
        ("Estado do jogo", f"{state.get('upgrades', 0)} melhorias, {state.get('plots', 0)} canteiros, {state.get('animals', 0)} tipos de animal, save {state.get('save_bytes', 0) / 1024:.0f} KB"),
    ]
    if dev:
        rows.append(("Navegador", str(dev.get("user_agent", ""))[:140]))
        rows.append(("Tela / DPR", f"{dev.get('screen')} · dpr {dev.get('dpr')} · app instalado: {dev.get('standalone')} · núcleos {dev.get('cores')} · memória {dev.get('device_memory') or '?'} GB"))
        if dev.get("js_heap"):
            rows.append(("Heap JS", " / ".join(f"{mb(v):.0f} MB" for v in dev["js_heap"])))
    dropped = h.get("dropped", {})
    if dropped and (dropped.get("events") or dropped.get("slow")):
        rows.append(("Descartados (limite)", f"{dropped.get('events', 0)} eventos, {dropped.get('slow', 0)} quadros lentos"))
    return "## Aparelho e versão\n\n" + table(["Item", "Valor"], rows)


def sec_fps(data):
    buckets = data.get("buckets", [])
    if not buckets:
        return "## FPS\n\nSem dados."
    frames = sum(b["frames"] for b in buckets)
    seconds = len(buckets)
    fps_values = [b["frames"] for b in buckets]  # quadros no segundo = FPS daquele segundo
    over = {k: sum(b[k] for b in buckets) for k in ("o33", "o50", "o100", "o250")}
    janky_seconds = sum(1 for b in buckets if b["o50"] > 0)
    avg_ms = sum(b["avg"] * b["frames"] for b in buckets) / max(1, frames)
    worst = max(b["max"] for b in buckets)
    lines = [
        "## FPS e travadas",
        "",
        f"- Segundos gravados: **{seconds}** · quadros: **{frames}** · FPS médio: **{frames / max(1, seconds):.1f}** · quadro médio: **{avg_ms:.1f} ms** · pior quadro: **{worst:.0f} ms**",
        f"- FPS por segundo: pior 5% = {percentile(fps_values, 0.05):.0f} · mediana = {percentile(fps_values, 0.5):.0f} · melhor = {max(fps_values)}",
        f"- Segundos com ao menos um quadro > 50 ms: **{janky_seconds}/{seconds}** ({100.0 * janky_seconds / seconds:.0f}% do tempo \"travado\")",
        "",
        table(["Limite", "Quadros", "% dos quadros"], [
            (">33 ms (abaixo de 30 FPS)", over["o33"], f"{100.0 * over['o33'] / max(1, frames):.1f}%"),
            (">50 ms", over["o50"], f"{100.0 * over['o50'] / max(1, frames):.1f}%"),
            (">100 ms", over["o100"], f"{100.0 * over['o100'] / max(1, frames):.1f}%"),
            (">250 ms", over["o250"], f"{100.0 * over['o250'] / max(1, frames):.1f}%"),
        ]),
    ]
    raf = (data.get("web", {}) or {}).get("raf")
    if raf and raf.get("buckets"):
        jb = list(raf["buckets"].values())
        jn = sum(b["n"] for b in jb)
        lines += [
            "",
            f"Navegador (requestAnimationFrame): {jn} quadros, >50 ms: {sum(b['o50'] for b in jb)}, >100 ms: {sum(b['o100'] for b in jb)}, >250 ms: {sum(b['o250'] for b in jb)}; pior {max(b['max'] for b in jb):.0f} ms.",
        ]
    return "\n".join(lines)


def sec_contexts(data):
    buckets = data.get("buckets", [])
    slow = data.get("slow", [])
    by_bucket = {}
    for b in buckets:
        key = context_label(b)
        row = by_bucket.setdefault(key, {"s": 0, "frames": 0, "o50": 0, "o100": 0, "worst": 0.0})
        row["s"] += 1
        row["frames"] += b["frames"]
        row["o50"] += b["o50"]
        row["o100"] += b["o100"]
        row["worst"] = max(row["worst"], b["max"])
    rows = []
    for key, r in sorted(by_bucket.items(), key=lambda kv: -kv[1]["o50"]):
        rate = 100.0 * r["o50"] / max(1, r["frames"])
        rows.append((key, r["s"], r["frames"], r["o50"], f"{rate:.1f}%", r["o100"], fmt(r["worst"], 0)))
    by_slow = {}
    for s in slow:
        by_slow[context_label(s)] = by_slow.get(context_label(s), 0) + 1
    slow_rows = [(k, v) for k, v in sorted(by_slow.items(), key=lambda kv: -kv[1])]
    out = ["## Onde trava (aba / mundo / folha / bandeja / cartão)", "", "Por segundo gravado (o contexto é o do fim do segundo):", "",
           table(["Contexto", "Segundos", "Quadros", ">50 ms", "% >50 ms", ">100 ms", "Pior (ms)"], rows)]
    if slow_rows:
        out += ["", "Por quadro lento (contexto no instante do quadro):", "", table(["Contexto", "Quadros lentos"], slow_rows)]
    return "\n".join(out)


def sec_sections(data):
    buckets = data.get("buckets", [])
    total_frame_ms = sum(b["avg"] * b["frames"] for b in buckets)
    agg = {}
    for b in buckets:
        for name, (count, total, peak) in b.get("sections", {}).items():
            row = agg.setdefault(name, [0, 0.0, 0.0])
            row[0] += count
            row[1] += total
            row[2] = max(row[2], peak)
    rows = []
    for name, (count, total, peak) in sorted(agg.items(), key=lambda kv: -kv[1][1]):
        rows.append((name, count, fmt(total), fmt(total / max(1, count), 2), fmt(peak, 1), f"{100.0 * total / max(1.0, total_frame_ms):.1f}%"))
    out = ["## Trechos medidos (código do jogo)", "",
           "Soma de todos os segundos. \"% do tempo\" = total do trecho dividido pelo tempo total dos quadros. Trechos aninhados (ex.: `save` contém `save.write`) se sobrepõem.", ""]
    out.append(table(["Trecho", "Chamadas", "Total (ms)", "Média (ms)", "Pior (ms)", "% do tempo"], rows) if rows else "Nenhum trecho medido.")
    return "\n".join(out)


def events_near(events, t, before, after):
    return [e for e in events if t - before <= e["t"] <= t + after]


def event_text(e):
    d = e.get("d")
    bits = [f"{e['t']:.2f}s", e["k"]]
    if e.get("n"):
        bits.append(str(e["n"]))
    if d is not None:
        bits.append(json.dumps(d, ensure_ascii=False)[:60])
    return " ".join(bits)


def raf_near(data, t):
    raf = (data.get("web", {}) or {}).get("raf")
    if not raf:
        return "n/d"
    for ts, dur in raf.get("long", []):
        if abs(ts / 1000.0 - t) <= 0.25:
            return f"sim ({dur} ms)"
    return "não"


def sec_worst(data):
    slow = sorted(data.get("slow", []), key=lambda s: -s["ms"])[:20]
    events = [e for e in data.get("events", []) if e["k"] not in ("app",) or e["n"] != "start"]
    out = ["## 20 piores quadros", ""]
    if not slow:
        return "\n".join(out + ["Nenhum quadro acima de 50 ms."])
    rows = []
    for s in slow:
        secs = ", ".join(f"{n} {ms:g} ms" for n, ms in sorted(s.get("secs", []), key=lambda x: -x[1])[:5]) or "—"
        rows.append((f"{s['t']:.2f}s", fmt(s["ms"], 0), fmt(s.get("proc", 0.0), 0), context_label(s), secs, raf_near(data, s["t"])))
    out.append(table(["Quando", "Quadro (ms)", "Processo Godot (ms)", "Contexto", "Trechos no quadro", "Navegador viu?"], rows))
    out += ["", "Eventos a ±1 s de cada um:", ""]
    for s in slow[:10]:
        near = events_near(events, s["t"], 1.0, 1.0)
        out.append(f"- **{s['t']:.2f}s ({s['ms']:.0f} ms)**: " + ("; ".join(event_text(e) for e in near[:12]) if near else "sem eventos"))
    out += ["", "Leitura: quando \"Processo Godot\" é bem menor que o quadro, o tempo foi gasto fora do jogo (compositor do navegador, coleta de lixo, sistema); se o navegador também viu, é do aparelho/página."]
    return "\n".join(out)


def sec_marks(data):
    marks = [e for e in data.get("events", []) if e["k"] == "user_mark"]
    out = ["## Marcações do jogador (\"travou aqui\")", ""]
    if not marks:
        return "\n".join(out + ["Nenhuma marcação."])
    slow = data.get("slow", [])
    events = data.get("events", [])
    buckets = {b["t"]: b for b in data.get("buckets", [])}
    for m in marks:
        t = m["t"]
        ctx = m.get("d") or {}
        near_slow = [s for s in slow if t - 3.0 <= s["t"] <= t + 1.0]
        window = [b for sec, b in buckets.items() if t - 3.0 <= sec <= t + 0.5]
        out.append(f"### {t:.1f} s — {context_label(ctx)}")
        out.append("")
        if window:
            out.append(f"- FPS nos 3 s antes: {', '.join(str(b['frames']) for b in window)} · pior quadro {max(b['max'] for b in window):.0f} ms")
        if near_slow:
            worst = max(near_slow, key=lambda s: s["ms"])
            secs = ", ".join(f"{n} {ms:g} ms" for n, ms in worst.get("secs", [])[:5]) or "sem trechos"
            out.append(f"- Quadros lentos entre -3 s e +1 s: {len(near_slow)}; o pior: {worst['ms']:.0f} ms em {worst['t']:.2f}s ({secs})")
        else:
            out.append("- Nenhum quadro > 50 ms por perto (pode ser lentidão sem quadro perdido, ou o toque demorou a responder).")
        around = [e for e in events_near(events, t, 3.0, 0.5) if e["k"] != "user_mark"]
        out.append("- Antes da marcação: " + ("; ".join(event_text(e) for e in around[-10:]) if around else "sem eventos"))
        out.append("")
    return "\n".join(out)


def sec_trends(data):
    buckets = data.get("buckets", [])
    out = ["## Tendências (vazamentos e crescimento)", ""]
    if len(buckets) < 6:
        return "\n".join(out + ["Gravação curta demais (menos de 6 s)."])
    edge = max(3, min(30, len(buckets) // 4))
    rows = []
    flags = []
    metrics = [("nodes", "Nós", 1), ("orphans", "Nós órfãos", 1), ("objects", "Objetos", 1),
               ("draw_calls", "Desenhos (draw calls)", 1), ("render_objects", "Objetos desenhados", 1),
               ("texture_mem", "Memória de texturas (MB)", 1048576.0), ("video_mem", "Memória de vídeo (MB)", 1048576.0),
               ("buffer_mem", "Buffers (MB)", 1048576.0), ("mem_static", "Memória estática (MB)", 1048576.0)]
    for key, label, div in metrics:
        series = [(b["t"], b.get(key, 0) / div) for b in buckets]
        first = statistics.fmean(v for _, v in series[:edge])
        last = statistics.fmean(v for _, v in series[-edge:])
        slope = slope_per_minute(series)
        change = (last - first) / first * 100.0 if first else 0.0
        digits = 2 if div != 1 else 0
        rows.append((label, fmt(first, digits), fmt(last, digits), f"{change:+.0f}%", fmt(slope, 2 if div != 1 else 1)))
        if key in ("nodes", "orphans", "objects", "texture_mem", "video_mem", "mem_static") and first > 0 and change > 15 and last - first > (50 if div == 1 else 5):
            flags.append(f"**{label}** cresceu {change:+.0f}% ({fmt(first, digits)} → {fmt(last, digits)}): possível vazamento.")
        if key == "orphans" and last > 20:
            flags.append(f"Há {last:.0f} nós órfãos no fim: nós criados e nunca colocados na árvore nem liberados.")
    out.append(table(["Medida", f"Início (média dos {edge} primeiros s)", f"Fim ({edge} últimos s)", "Variação", "Inclinação por minuto"], rows))
    out += ["", *(f"- {f}" for f in flags)] if flags else ["", "Sem crescimento preocupante nesta gravação."]
    return "\n".join(out)


def sec_saves(data):
    buckets = data.get("buckets", [])
    seconds = max(1, len(buckets))
    saves = sum(b["saves"] for b in buckets)
    out = ["## Saves e mudanças de estado", ""]
    if not buckets:
        return "\n".join(out + ["Sem dados."])
    changed = [b["state_changed"] for b in buckets]
    out.append(f"- `state_changed`: média {statistics.fmean(changed):.1f}/s, máximo {max(changed)}/s.")
    if not saves:
        return "\n".join(out + ["- Nenhum save registrado na gravação."])
    total_ms = sum(b["save_ms"] for b in buckets)
    total_bytes = sum(b["save_bytes"] for b in buckets)
    avg_ms = total_ms / saves
    peaks = [b["sections"].get("save", [0, 0, 0])[2] for b in buckets]
    out += [
        f"- Saves: **{saves}** em {seconds} s ({saves / seconds:.2f}/s) · média **{avg_ms:.1f} ms** · maior **{max(peaks):.1f} ms** · tamanho médio {total_bytes / saves / 1024:.0f} KB · total gravado {total_bytes / 1048576.0:.1f} MB.",
        f"- Tempo gasto em save: {total_ms:.0f} ms no total = {100.0 * total_ms / max(1.0, seconds * 1000.0):.1f}% do tempo de relógio.",
    ]
    parts = []
    for key in ("save.to_dict", "save.stringify", "save.write"):
        total = sum(b["sections"].get(key, [0, 0, 0])[1] for b in buckets)
        parts.append(f"{key} {total:.0f} ms")
    out.append("- Onde o save gasta: " + " · ".join(parts) + ".")
    with_save = [b for b in buckets if b["saves"] > 0]
    without = [b for b in buckets if b["saves"] == 0]
    if with_save and without:
        r1 = sum(b["o50"] for b in with_save) / len(with_save)
        r0 = sum(b["o50"] for b in without) / len(without)
        out.append(f"- Quadros > 50 ms por segundo: {r1:.2f} nos segundos com save × {r0:.2f} nos sem save.")
    return "\n".join(out)


def sec_web(data):
    raf = (data.get("web", {}) or {}).get("raf")
    if not raf:
        return ""
    slow_t = [s["t"] for s in data.get("slow", [])]
    only_browser = []
    for ts, dur in raf.get("long", []):
        t = ts / 1000.0
        if not any(abs(t - s) <= 0.25 for s in slow_t):
            only_browser.append((f"{t:.2f}s", dur))
    out = ["## Navegador x jogo", "",
           f"- Quadros longos (>50 ms) vistos só pelo navegador: **{len(only_browser)}** de {len(raf.get('long', []))}. Esses não aparecem como lentos no Godot: costumam ser compositor/coleta de lixo/sistema."]
    if only_browser:
        out += ["", table(["Quando", "Duração (ms)"], only_browser[:20])]
    hidden = [e for e in raf.get("events", []) if e[1] == "hidden"]
    if hidden:
        out.append(f"- A página ficou escondida {len(hidden)} vez(es) (troca de app): tempo fora não conta como travada.")
    return "\n".join(out)


def build_report(data, title):
    parts = [f"# Relatório de desempenho — {title}", ""]
    for section in (sec_header, sec_fps, sec_contexts, sec_worst, sec_sections, sec_marks, sec_trends, sec_saves, sec_web):
        text = section(data)
        if text:
            parts += [text, ""]
    return "\n".join(parts)


def main(argv=None):
    parser = argparse.ArgumentParser(description="Relatório do gravador de desempenho")
    parser.add_argument("arquivo")
    parser.add_argument("--out", default="")
    args = parser.parse_args(argv)
    with open(args.arquivo, encoding="utf-8") as f:
        data = json.load(f)
    if data.get("schema") != 1:
        print(f"Aviso: schema {data.get('schema')} desconhecido (esperado 1).", file=sys.stderr)
    name = os.path.splitext(os.path.basename(args.arquivo))[0]
    out = args.out or os.path.join("build", "perf", name + ".md")
    report = build_report(data, name)
    os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        f.write(report)
    print(report)
    print(f"\nRelatório gravado em {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
