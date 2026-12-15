"""Generate the original small repeatable microfinish, not photographic material."""
from pathlib import Path
import numpy as np
from PIL import Image

root = Path(__file__).resolve().parents[1]
rng = np.random.default_rng(19871211)
n = 128
spectral = np.fft.fftfreq(n)
rr = np.hypot(spectral[:, None], spectral)
fields = []
for low, high in ((.08,.48),(.015,.20),(.035,.40)):
    freq = np.fft.fft2(rng.uniform(-1., 1., (n, n)))
    gain = np.exp(-2.* (rr / high)**2) * (1. - np.exp(-2. * (rr / low)**2))
    field = np.fft.ifft2(freq * gain).real
    field = np.clip(.5 + field / (field.std() * 6.1), 0., 1.)
    fields.append(np.rint(255 * field).astype("uint8"))
Image.fromarray(np.stack(fields, 2), "RGB").save(root / "game/art/grain.png", optimize=True)
