"""Extrai todos os quadros de um MP4 (ffmpeg do imageio): quadros.py <video.mp4> <pasta> ; imprime fps e total."""
import sys, os, subprocess, re, glob
import imageio_ffmpeg
ff = imageio_ffmpeg.get_ffmpeg_exe()
video, out = sys.argv[1:3]
os.makedirs(out, exist_ok=True)
for f in glob.glob(out + '/*.png'): os.remove(f)
p = subprocess.run([ff, '-hide_banner', '-i', video], capture_output=True, text=True)
m = re.search(r'Stream.*Video.*?, (\d{3,4})x(\d{3,4}).*?([\d.]+) fps', p.stderr)
d = re.search(r'Duration: ([\d:.]+)', p.stderr)
print('video', m.groups() if m else '?', 'dur', d.group(1) if d else '?')
r = subprocess.run([ff, '-hide_banner', '-loglevel', 'error', '-i', video, '-fps_mode', 'passthrough', '-start_number', '0', out + '/%03d.png'], capture_output=True, text=True)
print(r.stderr[:300], len(glob.glob(out + '/*.png')), 'quadros')
