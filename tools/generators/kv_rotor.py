"""Periodic blade slap and gearbox sound for KV-02. Run with an output path."""
import sys
import wave
import numpy as np

rate = 24000
n = 2*rate
phase = 2*np.pi*np.arange(n)/rate
rng = np.random.default_rng(907)


def air(cutoff):
    noise = np.fft.rfft(rng.standard_normal(n))
    noise[0] = 0
    signal = np.fft.irfft(noise/(1+(np.fft.rfftfreq(n,1/rate)/cutoff)**4))
    return signal/np.std(signal)


# Four blades at four revolutions per second. Every component wraps at 2 s.
blade = 16*phase+.21*np.sin(4*phase)
envelope = (.5+.5*np.cos(blade))**5*(.86+.14*np.sin(4*phase))
signal = (.09+.28*envelope)*air(163)+(.018+.078*envelope)*air(1340)
signal += .29*np.sin(64*phase+.54*np.sin(blade))+.12*np.sin(96*phase)
signal += .042*np.sin(462*phase+.54*np.cos(8*phase))+.018*np.sin(936*phase)
with wave.open(sys.argv[1],"wb") as out:
    out.setparams((1,2,rate,0,"NONE","not compressed"))
    out.writeframes(np.int16(np.tanh(signal)*26500).tobytes())
