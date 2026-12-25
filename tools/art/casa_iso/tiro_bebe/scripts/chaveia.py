"""Recorta do verde todos os quadros de um clipe: chaveia.py <clipes/nome> -> <clipes>/k_<nome>/NNN.png (RGBA, mesma tela)."""
import sys, os, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
from lib import recorta, maior, img, fundo

def um(t):
    f, out, k = t
    im = Image.open(f)
    r = maior(recorta(im, k=np.array(k, dtype=np.float32)), keep=1)
    img(r).save(out)
    return out

if __name__ == '__main__':
    src = sys.argv[1].rstrip('/\\'); base, nome = os.path.split(src)
    out = os.path.join(base, 'k_' + nome); os.makedirs(out, exist_ok=True)
    fs = sorted(glob.glob(src + '/*.png'))
    k = fundo(np.asarray(Image.open(fs[0]).convert('RGB')).astype(np.float32)).tolist()
    with ProcessPoolExecutor(6) as ex:
        list(ex.map(um, [(f, os.path.join(out, os.path.basename(f)), k) for f in fs], chunksize=4))
    print(nome, len(fs), 'quadros recortados; fundo', [round(v) for v in k])
