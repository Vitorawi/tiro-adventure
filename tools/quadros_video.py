"""Junta quadros gravados do jogo num MP4 de celular, com o tempo exato (um quadro = 1/fps, mesmo com o computador lento).

    py -X utf8 tools/quadros_video.py <pasta com q_00000.jpg...> <saida.mp4> [fps=30] [largura]

Grave os quadros com o Godot em `--fixed-fps 30` (ex.: tests/bag_shots.gd -- --movie). Codifica no Chrome (WebCodecs), pelo
Playwright; baixa o empacotador `mp4-muxer` do jsDelivr.
"""
import base64
import functools
import http.server
import sys
import threading
from pathlib import Path

from playwright.sync_api import sync_playwright

PAGE = """<!doctype html><script src="https://cdn.jsdelivr.net/npm/mp4-muxer@5.1.3/build/mp4-muxer.min.js"></script><script>
window.go = async (names, fps, want) => {
  const first = await createImageBitmap(await (await fetch(names[0])).blob());
  const w = (want || first.width) & ~1, h = Math.round(first.height * w / first.width) & ~1;
  const muxer = new Mp4Muxer.Muxer({target: new Mp4Muxer.ArrayBufferTarget(), video: {codec: 'avc', width: w, height: h}, fastStart: 'in-memory'});
  let bad = null;
  const enc = new VideoEncoder({output: (c, m) => muxer.addVideoChunk(c, m), error: e => bad = e});
  enc.configure({codec: 'avc1.640028', width: w, height: h, bitrate: 5_000_000, framerate: fps, hardwareAcceleration: 'prefer-software'});
  const cv = new OffscreenCanvas(w, h), cx = cv.getContext('2d'); cx.imageSmoothingQuality = 'high';
  for (let i = 0; i < names.length; i++) {
    const im = await createImageBitmap(await (await fetch(names[i])).blob());
    cx.drawImage(im, 0, 0, w, h); im.close();
    const f = new VideoFrame(cv, {timestamp: Math.round(i * 1e6 / fps), duration: Math.round(1e6 / fps)});
    enc.encode(f, {keyFrame: i % 60 === 0}); f.close();
    while (enc.encodeQueueSize > 2) await new Promise(o => setTimeout(o, 4));
    if (bad) throw bad;
  }
  await enc.flush(); muxer.finalize();
  const bytes = new Uint8Array(muxer.target.buffer); let s = '';
  for (let i = 0; i < bytes.length; i += 32768) s += String.fromCharCode(...bytes.subarray(i, i + 32768));
  return btoa(s);
};
</script>"""


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *_args):
        pass

    def do_GET(self):
        if self.path == "/":
            self.send_response(200)
            self.send_header("Content-Type", "text/html")
            self.end_headers()
            self.wfile.write(PAGE.encode())
        else:
            super().do_GET()


def main() -> None:
    folder, out = Path(sys.argv[1]), Path(sys.argv[2])
    fps = int(sys.argv[3]) if len(sys.argv) > 3 else 30
    width = int(sys.argv[4]) if len(sys.argv) > 4 else 0
    names = sorted(path.name for path in folder.glob("q_*.jpg"))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=str(folder)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    with sync_playwright() as play:
        browser = play.chromium.launch(channel="chrome", headless=True, args=["--disable-gpu"])
        page = browser.new_page()
        page.set_default_timeout(0)
        page.goto(f"http://127.0.0.1:{server.server_port}/")
        out.write_bytes(base64.b64decode(page.evaluate("([n, f, w]) => go(n, f, w)", [names, fps, width])))
        browser.close()
    server.shutdown()
    print(f"{out} {len(names)} quadros, {len(names) / fps:.1f} s, {out.stat().st_size // 1024} KB")


main()
