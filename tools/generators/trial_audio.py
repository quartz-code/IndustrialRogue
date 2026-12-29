"""Resynthesise only the proving-ground mechanical one-shots. Requires NumPy."""
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets/audio/trial"
RATE = 24000
rng = np.random.default_rng(907)
TAU = np.pi * 2


class Take:
    def __init__(self, length):
        self.samples = np.zeros(round(length * RATE))

    def layer(self, at, length, volume, start, end, decay, rise=.003, flutter=0, grit=0):
        """Exponential pitch glide, or a changing band of turbulent noise."""
        frame = round(at * RATE)
        mix = self.samples[frame:frame + round(length * RATE)]
        t = np.arange(len(mix)) / RATE
        x = t / length
        f = start * (end / start) ** x
        phase = np.cumsum(f) * TAU / RATE
        if grit:
            # Heterodyne smoothed random quadratures around the swept centre.
            width = max(1, round(RATE / grit))
            noise = rng.normal(size=(2, 2 + len(t) // width))
            re, im = [np.interp(t * RATE / width, np.arange(len(q)), q) for q in noise]
            y = re * np.cos(phase) + im * np.sin(phase)
        else:
            y = np.sin(phase + .34 * np.sin(phase * 2.013))
        env = np.minimum(1, t / rise) * np.minimum(1, (length - t) / .025)
        if flutter:
            env *= .44 + .56 * np.sin(TAU * flutter * t + x ** 2 * 18) ** 4
        mix += volume * y * env * np.exp(-x * decay)

    def steel(self, at, pitch, volume=1):
        for k, ratio in enumerate((1, 1.72, 2.83, 4.12)):
            self.layer(at, .49, volume * .33 / (1 + k * .5), pitch * ratio,
                       pitch * ratio * .98, 3.8 + k, .001)
        self.layer(at, .08, .55 * volume, 3900, 1100, 4, grit=4000)

    def punch(self, at, size, volume=1):
        self.layer(at, .14, .91 * volume, 250 / size, 47 / size, 2.1)
        self.layer(at, .45 * size, .77 * volume, 88 / size, 33 / size, 2.8)
        self.layer(at, .49 * size, .71 * volume, 680, 56, 4, grit=1060)
        self.layer(at, .09, .54 * volume, 5300, 770, 3, grit=6000)

    def write(self, name):
        s = self.samples
        s = np.tanh((s - np.mean(s)) * 1.14)
        # One short reflection and a deeper return from the opposite wall.
        for delay, gain in ((.043, .15), (.091, .083)):
            n = round(delay * RATE)
            s[n:] += s[:-n] * gain
        s[:24] *= np.linspace(0, 1, 24)
        s[-960:] *= np.linspace(1, 0, 960)
        pcm = np.rint(s * (24800 / np.max(np.abs(s)))).astype('<i2')
        with wave.open(str(OUT / (name + '.wav')), 'wb') as out:
            out.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
            out.writeframes(pcm.tobytes())


def director():
    a = Take(.96)
    a.punch(0, 1.28)
    for lag in (0, .027):
        a.layer(lag, .72, .51, 1780, 68, 3, flutter=32)
    a.layer(.08, .77, .35, 2050, 141, 2, grit=340)
    a.write('quartz')

    a = Take(.48)
    a.layer(0, .29, .75, 4200, 210, 2.2, .019)
    a.layer(.02, .38, .82, 2400, 450, 3, grit=1450)
    a.steel(.08, 804, .5)
    a.write('claw')

    a = Take(.33)
    a.layer(0, .18, .57, 310, 2020, 2)
    a.layer(.01, .3, .81, 770, 175, 3, grit=1950)
    a.layer(0, .19, .8, 217, 75, 2)
    a.write('orb')

    a = Take(.77)
    a.layer(0, .54, .83, 178, 1200, 1.2, .18, grit=530)
    for i in range(7):
        a.steel(.038 * i, 396 + i * 41, .32)
    a.punch(.18, .91)
    a.write('tail')

    for name, length, low, high, rate in (
            ('ram', 1.11, 48, 177, 14), ('dash', .54, 135, 720, 42),
            ('pounce', .84, 90, 468, 8), ('wall', .65, 533, 79, 19)):
        a = Take(length)
        a.punch(0, .87, .78)
        a.layer(0, length, .93, low, high, .86, .062, rate)
        a.layer(.025, length * .92, .46, 2.71 * low, high * 4, 1.4, .061, grit=760)
        a.layer(.04, length * .9, .38, high * 3, low, 1.3, .047, grit=2100)
        a.write(name)

    a = Take(.46)
    a.layer(0, .32, .56, 97, 513, .4, .07, 16)
    a.layer(.21, .22, .58, 2210, 340, 2.8, grit=1520)
    a.steel(.295, 308, .7)
    a.write('feint')

    a = Take(.49)
    for i in range(2):
        a.layer(.15 * i, .17, .46, 516, 1000, .7, .015, 36)
        a.layer(.15 * i, .21, .33, 263, 388, 1)
    a.write('relay')

    a = Take(.84)
    a.punch(0, 1.55)
    for i in range(5):
        a.layer(.04 * i, .62, .39, 210, 39, 3.5, grit=306)
    a.write('land')

    a = Take(.94)
    a.layer(0, .69, .65, 921, 300, 1.5, .08, 5)
    a.layer(.02, .81, .38, 148, 143, 1.3, .048, 5)
    a.write('press_lock')
    a = Take(1.13)
    a.punch(0, 1.7)
    a.punch(.057, 1.2, .81)
    a.steel(.02, 238)
    a.layer(.1, .95, .53, 1420, 181, 3, .09, grit=2250)
    a.write('press')


def regent():
    a = Take(.76)
    for i in range(2):
        a.punch(.069 * i, .86)
        a.steel(.06 + .069 * i, 584 - i * 105, .62)
    a.write('salvo')
    a = Take(1.87)
    for hz in (320, 392):
        a.layer(0, 1.8, .39, hz, 968, .29, .11, 18)
        a.layer(0, 1.78, .23, hz * 2, 1530, .53, .08, grit=580)
    a.write('corridor')
    for name, length, rate in (('plough', 1., 9), ('march', 1.18, 15)):
        a = Take(length)
        for i in range(int(rate * length)):
            a.steel(i / rate, 184 + 22 * (i % 3), .61)
        a.layer(0, length, .87, 59, 104, .8, .08, rate)
        if name == 'march':
            a.layer(0, length, .95, 220, 660, .84, .19, 8, 800)
            a.layer(.025, 1., .48, 3100, 1600, 1.5, .12, grit=4200)
        a.write(name)

    a = Take(.68)
    for i in range(3):
        a.steel(.071 * i, 612 + i * 121)
        a.layer(.071 * i, .22, .56, 580, 128, 2, grit=446)
    a.write('mines')
    a = Take(.64)
    a.punch(0, .97)
    a.layer(.023, .49, .6, 2500, 174, 2.5, grit=2000)
    a.write('mine_blast')

    a = Take(.79)
    a.layer(0, .49, .53, 117, 266, .3, .08, 22)
    a.layer(.04, .52, .31, 1160, 1830, 1.3, grit=1170)
    a.steel(.47, 336)
    a.steel(.5, 422)
    a.write('shield')
    a = Take(.62)
    a.punch(0, 1.16)
    a.layer(.03, .52, .58, 1220, 544, 1.48, .08, grit=86)
    a.write('howitzer')

    a = Take(.83)
    a.punch(0, .82)
    a.layer(.012, .37, .82, 720, 3070, 2.3, .04, 25, 1150)
    for i in range(7):
        a.steel(.019 * i, rng.uniform(292, 930), .59)
    a.write('shear')
    a = Take(.52)
    a.steel(0, 281)
    a.steel(.069, 641, .6)
    a.layer(0, .21, .82, 213, 80, 3.6)
    a.write('scrap')


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    director()
    regent()
