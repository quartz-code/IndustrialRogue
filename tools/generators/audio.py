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

def save(name, y, loop=False, gain=1.):
    if not loop:
        y[:72] *= np.linspace(0,1,72)
        y[-240:] *= np.linspace(1,0,240)
    y = np.tanh(y / max(.05, np.max(np.abs(y))) * 1.15)
    with wave.open(str(OUT / (name+'.wav')), 'wb') as f:
        f.setparams((1,2,RATE,0,'NONE','NONE'))
        f.writeframes((y*28000*gain).astype('<i2').tobytes())

t = time(2)
for name,base in [('engine',37),('shop',50),('wind',24)]:
    if name=='engine':
        y = sum(tone(t,base*k+(k%2)*.5)*a for k,a in enumerate([0,.27,.68,.33,.32,.11,.08,.07]))
        y += .22*hiss(t,36)*(.57+.41*tone(t,base))
    elif name=='shop':
        y = .4*hiss(t,112)+.3*tone(t,base*2)+.18*tone(t,base*2+.5)+.08*tone(t,base*6)
    else:
        y = (.5+.09*tone(t,.5))*hiss(t,160)+.065*hiss(t,17)
    y[-160:] += np.linspace(0,1,160)*(y[0]-y[-1])
    save(name,y,True)

def ring(name, sequence, interval=.086, tail=.29):
    y = np.zeros(len(time(len(sequence)*interval+tail)))
    for i,f in enumerate(sequence):
        t = time(tail)
        p = round(i*interval*RATE)
        y[p:p+len(t)] += (tone(t,f)+.29*tone(t,f*2.01)+.18*tone(t,f*3.94))*np.exp(-5*t/tail)
    save(name,y)

ring('xp',[660,990],.039,.13)
ring('level',[330,494,660,831],.078,.44)
ring('choose',[740,988,1479],.049,.2)
ring('menu',[440,554],.042,.149)
ring('buy',[659,880,1109],.091,.27)
ring('success',[220,330,440,554,659,880],.132,.65)
ring('evac',[370,311,247,185],.15,.75)
for name,f,decay,noise in [('step',85,23,.64),('pickup',404,22,.29),('lock',194,16,.47),
                            ('crash',59,8,.95),('damage',109,11,.85),('burst',65,6,1.35)]:
    t = time(6/decay)
    y = (tone(t,f)+.45*tone(t,1.56*f)+.32*tone(t,2.32*f)+hiss(t,34)*noise)*np.exp(-decay*t)
    y += .75*hiss(t,6)*np.exp(-6*decay*t)
    if name in ('lock','step','crash'):
        y += .65*np.roll(y,round(RATE*.069))
    save(name,y)
t = time(.88)
save('ignition',(tone(t,42+68*t)+.47*hiss(t,65))*(.64+.32*tone(t,9))*np.sin(t*3.56))
save('brake',(.37*tone(t,802-338*t)+hiss(t,14))*np.exp(-6*t))
save('throttle',(tone(t,100+112*t)+.77*hiss(t,55))*np.sin(t*3.56)*np.exp(-2*t))
save('shield',(tone(t,156+175*t)+tone(t,233+175*t)+.19*hiss(t,28))*np.sin(t*3.56))
save('wave',(tone(t,160-86*t)+hiss(t,61))*np.exp(-4*t))
save('pulse',(tone(t,141+525*np.exp(-25*t))+.37*hiss(t,9))*np.exp(-21*t))

# A damped tyre impact followed by the shorter click of the seat.
t = time(.34)
rubber = (.76*tone(t,93-68*t)+.64*hiss(t,70))*np.exp(-22*t)
save("seat",rubber + .31*np.roll((tone(t,380)+hiss(t,11))*np.exp(-56*t),2300))

# Short hydraulic stroke with a pressure release at the end.
for name, duration, direction in [('lift_up',.53,1),('lift_down',.44,-1),('hinge',.39,1)]:
    t=time(duration)
    x=t/duration
    env=np.sin(np.pi*x)**.55
    motor=120 if name!='hinge' else 203
    hum=tone(t,motor+direction*29*x)+.3*tone(t,motor*2+direction*58*x)
    save(name,env*(.51*hum+.24*hiss(t,36))+.34*hiss(t,9)*np.exp(-220*(x-.87)**2))
t=time(.26)
pulse=(tone(t,275)+.55*tone(t,661)+.68*hiss(t,14))*np.exp(-38*t)
save("latch",pulse*.65+np.roll(pulse,1750)+.7*tone(t,91)*np.exp(-19*t))

# Turret Foley and four short, non-looping optical status signals.
# Keep the stream independent of the order of the older cues.
rng = np.random.default_rng(907)

def drop(t, base, span, decay):
    return np.sin(2*np.pi*(base*t + span*(-np.expm1(-decay*t))/decay))

def catch(t, delay, pitch):
    age = np.maximum(0, t-delay)
    envelope = (1-np.exp(-1700*age))*np.exp(-94*age)
    return (tone(age,pitch)+.48*hiss(t,6))*envelope

# Compact metallic attack and a short return, leaving room between shots.
t = time(.19)
save('auto30', (1.55*drop(t,105,360,87)+.85*hiss(t,6))*np.exp(-36*t)
     + .42*hiss(t,30)*np.exp(-20*t) + .64*catch(t,.052,841))

# Heavier pressure wave with a long, low reflection.
t = time(.82)
save('shell100', 1.8*drop(t,50,154,56)*np.exp(-8*t) + hiss(t,7)*np.exp(-63*t)
     + .68*hiss(t,58)*np.exp(-6*t) + .52*catch(t,.173,366)
     + .41*hiss(t,85)*np.exp(-16*np.abs(t-.106)))

t = time(.28)
save('ags', (1.65*drop(t,118,212,83)+.67*hiss(t,23))*np.exp(-23*t)
     + .37*catch(t,.095,528))

# Initial pop, then a short airy exhaust sweep.
t = time(.72)
save('atgm', (1.3*drop(t,78,282,35)+.87*hiss(t,11))*np.exp(-24*t)
     + (1.-np.exp(-15*t))*np.exp(-4.3*t)*(.95*hiss(t,15)+.48*hiss(t,58)
     + .33*drop(t,1080,-792,4)))

# Searching servo, rangefinder tick, sustained confirmation and falling buzz.
t = time(.16)
save('seek', (.62*drop(t,765,-479,13)+.29*hiss(t,19))*np.sin(np.pi*t/.16)**2, gain=.72)
t = time(.14)
save('tracking', catch(t,.002,1254)+.76*catch(t,.059,1254))
t = time(.24)
save('locked', (tone(t,1190)+.16*tone(t,2380))*(1.-np.exp(-160*t))*np.exp(-13*t), gain=.64)
t = time(.25)
save('lost', (drop(t,242,506,17)+.25*hiss(t,22))*(.78+.22*tone(t,34))*np.exp(-9*t), gain=.86)

# Roof mortars. Separate seed keeps the four new effects independent of old cues.
rng = np.random.default_rng(907)
for name, duration, pitch, fall in [('dragonfire', .92, 54, 6), ('vasilek', .43, 107, 12)]:
    t = time(duration)
    body = np.sin(2*np.pi*(pitch*t + 1.68*(1-np.exp(-66*t))))
    shot = (1.14*body+.69*hiss(t,63)+.25*hiss(t,11))*np.exp(-fall*t)
    shot += .75*hiss(t,4)*np.exp(-90*t)
    save(name, shot)
t = time(3.92)
y = np.zeros_like(t)
for delay in [.04, 2.45]:
    u = np.maximum(0, t-delay)
    y += (hiss(t,9)*.18 + .27*tone(u,126+42*u))*np.sin(np.pi*np.minimum(1,u/1.26))**2
    for hit in [0.,1.24]:
        v = np.maximum(0,t-delay-hit)
        y += (v>0)*(.54*hiss(t,23)+tone(v,311))*np.exp(-34*v)
save('hydraulic', y)
t = time(.97)
y = np.zeros_like(t)
for delay, freq in [(0.,493),(.077,937),(.66,685),(.742,772)]:
    u = np.maximum(0,t-delay)
    y += (u>0)*(.49*hiss(t,6)+tone(u,freq)+.53*tone(u,2.38*freq))*np.exp(-29*u)
save('cassette',y)
