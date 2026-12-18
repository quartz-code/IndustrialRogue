"""Original 24 kHz mono Foley and interface cues for ZN-07. Run with Python 3 and NumPy."""
from pathlib import Path
import wave
try:
    import numpy as np
except ImportError:
    raise SystemExit("Для пересборки звука нужен NumPy. Готовые записи уже в assets/audio.")

RATE = 24000
OUT = Path(__file__).resolve().parents[2] / "assets/audio"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(907)

def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE

def tone(t, freq):
    return np.sin(2*np.pi*freq*t)

def hiss(t, width):
    kernel = np.hanning(width)
    return np.convolve(rng.normal(size=len(t)),kernel / np.linalg.norm(kernel),mode='same')

def save(name, y, loop=False):
    if not loop:
        y[:72] *= np.linspace(0,1,72)
        y[-240:] *= np.linspace(1,0,240)
    y = np.tanh(y / max(.05, np.max(np.abs(y))) * 1.15)
    with wave.open(str(OUT / (name+'.wav')), 'wb') as f:
        f.setparams((1,2,RATE,0,'NONE','NONE'))
        f.writeframes((y*28000).astype('<i2').tobytes())

for name,base,span,width in [
    ('hornet',157,.14,9),('hammer',70,.65,25),('blizzard',110,.46,7),
    ('hail',289,.72,18),('detonate',49,1.1,37),('mount',113,.36,11),
    ('chip',704,.22,14),('selector',997,.12,16),('servo',310,.23,40),('cutoff',214,.39,19)]:
    t=time(span)
    u=t/span
    noise=hiss(t,width)
    wavelet=tone(t,base*(1.31-.53*u))
    y=(noise*(.23 if base>300 else .9)+wavelet)*np.exp(-7*u)
    if name in ('hammer','mount','blizzard'):
        y+=.7*noise*np.exp(-56*abs(u-.42))
    if name=='hail':
        y+=noise*np.sin(np.pi*u)**3
    save(name,y)
