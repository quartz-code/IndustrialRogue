"""Шустрик «Молния» • stereo mix session, 24 fps / sample-accurate at 48 kHz.

Run python3 sound/mix.py from the package root. --effects writes a separate
effects preview and does not require the score. --stems exports all group buses.
"""
from pathlib import Path
import os, sys
os.chdir(Path(__file__).resolve().parent)
sys.dont_write_bytecode=True
from desk import *

def timebase(d):
 return np.arange(sample(d),dtype=np.float64)/S

def wave(hz):
 # Integrated motor phase for acceleration, wheel slip and unstable DC coils.
 return np.sin((2*np.pi/S)*np.cumsum(hz,dtype=np.float64)).astype(np.float32)

def drift(t,hz):
 return np.interp(t,np.linspace(0,t[-1],max(3,round(t[-1]*hz))),RNG.normal(size=max(3,round(t[-1]*hz))))

def crack(t,d,db,p=0,rate=118,bright=1):
 # Irregular sparks with very short burns and a wider, delayed return.
 n=sample(d)
 for side in (-1,1):
  x=np.zeros(n)
  idx=RNG.integers(0,n,int(rate*d))
  x[idx]=RNG.lognormal(0,.70,len(idx))
  env=oaconvolve(x,np.exp(-np.arange(1620)/RNG.uniform(28,220)))[:n]
  x=tone(RNG.normal(size=n),900*bright,min(16500,10950*bright))
  x*=np.sqrt(np.clip(env,0,9))
  clip(t+.005*side,x,db-2.,np.clip(p+side*.26,-.96,.96),fi=.002,fo=min(.046,d*.4),drive=1.5,f=.43)

def current(t,d,db,p=0,up=True,speed=1):
 # Two rail banks. The sub-bass ripple is shared, the coil whistle diverges.
 a=timebase(d); u=a/d
 if not up: u=1-u
 ripple=1+.022*drift(a,11)+.004*drift(a,89)
 env=(.08+.91*u**1.63)*np.clip((d-a)/.021,0,1)
 base=speed*(64+50*u)*ripple
 hum=np.tanh(1.47*wave(base)+.39*wave(base*2.013))
 clip(t,hum*env,db-3,p*.29,fi=.017,fo=.029,f=.13)
 for j in [-1,1]:
  k=(341+430*u+1280*u**4.1)*speed*(1+.013*j)*ripple
  buzz=.87*wave(k)+.19*wave(2.04*k)+.11*wave(3.21*k)
  buzz*=env*(.64+.24*wave(base*1.013)+.15*drift(a,38))
  clip(t,buzz,db-9,np.clip(p+j*.28,-1,1),h=430,fi=.018,fo=.017,f=.28)
 crack(t,d,db-8,p,82,1.16)

def electric(t,d,db,p=0,rpm=(45,79,160),to=ambient):
 a=timebase(d)
 omega=np.interp(a,np.linspace(0,d,len(rpm)),rpm)
 omega*=1.+.009*drift(a,16)+.003*drift(a,124)
 body=wave(omega)+.3*wave(omega*2.012)+.23*wave(omega*3.999)
 whine=.56*wave(omega*4.213)+.24*wave(omega*7.9)+.19*wave(omega*11.83)
 grain=tone(RNG.normal(size=len(a)),130,4260)
 body=np.tanh(1.7*body+.41*whine+.66*grain)
 clip(t,body,db,p,fi=min(.14,d*.24),fo=min(.23,d*.26),h=52,l=3600,f=.25,to=to)
 clip(t+.019,'engine',db-2,p,[v for i,r in enumerate(rpm) for v in [d*i/(len(rpm)-1),r/61.]],dur=d,
  h=95,fi=.063,fo=min(.25,d*.3),drive=1.75,to=to)
 clip(t+.041,'throttle',db-2,p,.9,h=77,l=950,f=.19,to=to)

def rush(t,d,db,direction=1,blue=True):
 p=direction
 pan=[0,-p*.79,.39*d,-p*.49,.54*d,p*.61,d,p*.95]
 rate=[0,1.5,.4*d,2.1,.48*d,1.93,.56*d,1.21,.86*d,.74,d,.56]
 env=[0,0,.24*d,.46,.41*d,.91,.49*d,1.,.51*d,.87,.61*d,.54,d,0.]
 clip(t-d*.47,'engine',db-3,pan,rate,dur=d,src=.61,env=env,drive=2.2,h=58,f=.35,to=ambient)
 clip(t-d*.46,'wind',db-2,pan,[0,3.8,.33*d,5.4,.51*d,4.2,.64*d,2.6,d,1.83],dur=d,h=218,l=4100,env=env,drive=1.47,f=.45)
 hiss(t-.078,d*.56,db+6,pan,1.25,fr=.023,tail=d*.39)
 if blue:
  a=timebase(d)
  tone_hz=wnd(len(a),rate)
  y=wave(tone_hz*334)+.52*wave(tone_hz*619)
  clip(t-d*.47,y,db-8,pan,h=310,env=env,f=.39)
 clip(t-.045,'burst',db-4,p*.3,.64,l=222,h=34,f=.15,fi=.019)

def skid(t,d,db,p=0,speed=1):
 # Rubber, dry friction across more than one wheel and grit flying off the tread.
 a=timebase(d); u=a/d
 env=np.minimum(1,np.minimum(a/.068,(d-a)/.24))*(.91+.14*drift(a,17))
 env=np.clip(env,0,1)
 for sign in (-1,1):
  hz=(880-282*u+41*np.sin(u*11)+37*drift(a,15)+12*drift(a,123))*speed*(1+.034*sign)
  hiss=tone(RNG.normal(size=len(a)),410,4900)
  friction=wave(hz)+.34*wave(hz*1.71)+.28*wave(hz*2.2)+1.55*hiss
  clip(t+sign*.012,friction*env,db-5,np.clip(p+sign*.24,-1,1),fi=.012,fo=.07,f=.38)
 clip(t,'brake',db,p,.82*speed,h=320,drive=1.62,f=.52)
 for i in range(round(1.7*d)):
  clip(t+i*.43,texture(0,.62,pops=53,h=660,l=5300),db-2,p,fi=.024,fo=.27,f=.29)

def lever(t,p,db=0,kind=1):
 clip(t-.15,'hinge',db-18,p,1.48*kind,h=184,fo=.063,w=.33)
 clip(t-.04,'servo',db-21,p,1.58*kind,h=688,w=.16)
 strike(t,db-4,p,1.13*kind,w=.48,f=.12)
 clang(t+.009,db-14,p,.93*kind,.67,.39)
 clip(t+.033,'selector',db-19,-p,1.3*kind,h=690,w=.51)

def rail(t,p=0,db=0,charge=.56):
 current(t-charge,charge,db-16,p,speed=.98)
 sweep(t-.004,charge*.45,db-6,p)
 thud(t,db+1,p,.88,.72,.4)
 clip(t,'hornet',db-8.5,p,.75,h=1370,f=.6)
 clip(t+.004,'blizzard',db-10,p*.62,1.25,h=232,drive=1.6,f=.65)
 # Abrupt pressure wave followed by hypersonic deionisation.
 a=timebase(.41)
 down=(160+3500*np.exp(-a*29)+45*drift(a,97))
 snap=(wave(down)+.25*wave(down*1.63))*np.exp(-a*11.)
 clip(t-.003,snap,db-12,p,h=189,fi=.0004,f=.64)
 crack(t+.017,.33,db-15,p,218)
 clip(t+.076,'wave',db-14,-p,.68,h=49,f=.27)
 clang(t+.025,db-18,p,1.17,.89,.54)

def peg(t,land,p,db=0):
 # Separation of pin launch, flight and the metal foot opening on contact.
 current(t-.24,.233,db-19,-p,speed=1.26)
 clip(t,'hammer',db-8,-p*.64,1.37,h=63,l=2200,f=.51)
 clip(t+.002,'hornet',db-10,-p*.73,1.12,h=688,f=.57)
 a=timebase(land-t)
 omega=(537+1440*np.exp(-a*12))*(1+.012*drift(a,29))
 whizz=wave(omega)+.28*wave(1.47*omega)
 pan=[0,-p,land-t,p]
 clip(t,whizz,db-21,pan,fi=.024,fo=.032,f=.16)
 clip(t,'blizzard',db-13,pan,1.63,h=840,l=10400,fi=.004,fo=.07,f=.28)
 clip(t,'burst',db-9,-.41*p,.92,h=40,l=220,fi=.002,fo=.34,f=.09)
 strike(land,db-2,p,.94,w=.17,f=.39)
 clang(land+.002,db-9.5,p,1.3,.96,.46)
 clip(land,'crash',db-13,p,1.13,l=758,f=.26)
 crack(land,.23,db-17,p,114)

def magnet(t,d,db,p):
 # Short attach impulse, strain under load, then the tether parts.
 strike(t,db-6,p,.87,w=.11,f=.28)
 current(t,d,db-19,p,speed=.73)
 clip(t+.043,'lift_up',db-16,p,.51,l=1640,h=103,f=.48)
 clip(t+d-.24,'cutoff',db-14,-p,1.37,h=136,f=.45)
 clang(t+d-.062,db-16,-p,1.24,.39,.39)

def pulse(t,db=0):
 thud(t,db,.0,.83,.44,.47)
 for p in [-.79,.79]:
  clip(t,'blizzard',db-14,p,.98,h=710,l=9900,drive=2,f=.49)
  clip(t+.055,'hammer',db-17,-p,.76,h=128,f=.62)
  crack(t+.026,.29,db-16,p,213)
 current(t,.51,db-17,0,False,1.14)
 hiss(t+.043,.65,db-4,pitch=1.21,fr=.009,tail=.48)

# The only two cat calls are retimed excerpts of the game's RadioCat.
# Stereo wind and a distant shed between cuts. Let the title hit clear air.
air=[0,.14,.82,1,2.77,.64,3.54,.19,4.87,.34,6.53,.61,7.44,.36,30,.41,32.2,.96,34.4,.15,35.9,.05,36.1,0]
for p in [-.85,.85]:
 clip(0,'wind',-27,p,.74+.21*p,dur=T,h=142,l=4470,src=.21*(1+p),fi=.37,env=air,to=ambient)
 clip(0,'shop',-26,-p,.68+.051*p,dur=T,h=41,l=458,fi=.17,env=air,to=ambient)

# The oncoming Zenit. The headlight reflection carries a tiny piece of
# rail whine, the first warning before we see the driver.
approach=[0,-.8,1.9,-.35,2.74,.07,3.42,.96]
clip(0,'engine',-14,approach,[0,.64,1,.91,2.77,1.35,3.52,.62],dur=3.63,
     env=[0,.15,1.22,.44,2.68,1,3.52,.04],h=48,l=1340,drive=2.2,fi=.13,to=ambient)
clip(.41,'throttle',-20,-.41,.84,l=482,f=.27)
rush(2.78,1.43,-9,1,False)
clang(2.795,-22,.29,1.52,1.51,.64)
hiss(2.76,.37,-10,.16,1.52,.014,.3)
clip(3.805,'RadioCat',-12,.035,1.18,dur=.64,src=.24,h=163,l=9800,fo=.085,w=.13,to=voice)

# Paw, contactor, two banks powering up, mechanical transfer to the axle.
clip(4.79,'seat',-21,.16,1.21,h=69,l=868,w=.43)
lever(5.08,.14,-1)
lever(5.52,-.25,-2,1.31)
current(5.54,1.2,-16,.13,speed=.76)
clip(5.83,'ignition',-19,-.25,.84,h=42,l=1930,w=.37)
clang(6.036,-19,.3,.78,1.42,.58)
clip(6.74,'brake',-17,-.17,1.17,l=4200,f=.29)
electric(6.73,2.57,-18,[0,-.36,1.16,.22,2.57,.14],(43,72,137,102,168))
clip(7.43,'cutoff',-14,.03,1.1,f=.27)
clip(7.49,'throttle',-12,.14,.95,h=60,drive=2.4,f=.35)
thud(7.505,-6,.12,1.08,.34,.15)

# Telegraph two reversals under throttle. The second pulls all the way
# through the pass with a descending pitch as the buggy leaves frame.
electric(9.03,2.88,-19,[0,-.1,.56,.66,1.2,-.63,2.2,-.38,2.68,.64],(103,161,96,177,142,201,138,69))
skid(9.49,.42,-17,.5,1.14)
skid(10.16,.58,-15,-.48,.91)
clip(10.32,'crash',-20,-.17,1.14,h=201,l=1430,f=.21)
rush(11.6,1.39,-7)
skid(12.32,1.19,-14,.2,1.06)
electric(12.29,1.54,-21,[0,.5,.75,.19,1.54,-.54],(148,117,82,61))
clip(13.41,'cutoff',-17,-.34,.83,h=97,f=.31)
rail(13.95,-.31,-2)
clip(14.11,'crash',-9,.38,.8,h=71,l=2750,drive=1.5,f=.43)
shatter(14.11,-13,.48,1.57)
clip(14.21,texture(0,.71,h=398,l=7400,pops=53),-18,[0,.54,.71,-.5],fi=.015,fo=.43,f=.35)

# Fence. Two separate pin launches, a live wire from left to right, then
# a phase-locked, centered detonation as the charge jumps the gap.
peg(15.38,15.63,-.52,-2)
peg(16.25,16.50,.49,-2)
electric(14.83,2.43,-21,.22,(70,134,91,157))
current(16.56,1.43,-17,.09,speed=1.14)
crack(16.59,.48,-19,-.68,116,.7)
crack(17.02,.52,-18,.13,203,.88)
crack(17.51,.47,-16,.62,280,1.26)
pulse(18.0,-1)
skid(18.37,.5,-18,.43,.82)
rush(19.2,1.18,-8,-1,False)

# Second signature. Repeated click spacing tells the viewer the capacitor
# is live, then offset the two muzzles by just 12 ms for a single wallop.
skid(19.63,.67,-14,-.12,.96)
clip(19.79,'brake',-17,.05,.79,h=205,l=1257,w=.46)
lever(20.43,.14,-.5)
lever(20.88,-.25,-1,1.31)
rail(21.444,-.5,-5,.56)
rail(21.456,.5,-5,.54)
clip(21.516,'crash',-10,.15,.65,h=67,l=3900,drive=1.36,w=.63,f=.43)
shatter(21.524,-14,.38,1.71)
shatter(21.59,-17,-.49,1.21)
skid(21.77,.83,-18,-.21,.86)
electric(21.96,1.93,-20,[0,-.07,1.12,-.55,1.93,.74],(162,110,97,195,66))
rush(23.45,1.13,-7)
clang(23.49,-19,.48,.61,.62,.47)

# Tether. Tires chirp once on attachment and the motor stays under tension.
peg(24.14,24.4,.46,-2)
magnet(24.94,1.98,-.5,.51)
skid(24.97,.44,-18,.24,1.16)
electric(24.9,2.41,-18,[0,.56,.81,.41,1.41,-.36,2.41,-.78],(63,120,164,203,187,78))
rush(26.87,1.36,-7.2,-1)
crack(26.94,.27,-17,-.73,74)

# Bolt. The score drops out over the second approach, exposing the PT-7,
# the broken anchor, a runaway axle and gravel striking the lower body.
peg(27.65,27.83,-.4,-1.7)
peg(28.53,28.71,.56,-1.7)
magnet(29.,1.26,-1,-.38)
electric(29.,2.15,-17,[0,-.56,.75,-.24,1.48,.61,2.15,.85],(81,104,197,162,210,90))
skid(29.15,.72,-17,-.26,1.09)
clip(29.66,'throttle',-16,.14,1.24,h=89,l=2400,f=.27)
rush(30.36,1.49,-8.5)
current(30.77,1.23,-21,.44,speed=.87)
clip(31.3,'selector',-18,-.35,.96,w=.27)
for i,t in enumerate((31.72,31.848,31.98)):
 p=-.35+.065*i
 clip(t,'hornet',-10,p,[.89,.94,.91][i],h=186,l=8560,drive=1.55,fo=.062,f=.32)
 clip(t+.006,'hammer',-13,p,1.3+i*.06,h=95,l=1170,fo=.28,f=.29)
 clip(t,'blizzard',-14+i*.55,p,1.46+i*.061,h=1330,l=11200,fi=.0003,fo=.18,f=.32)
 clip(t-.001,'latch',-11,p,.95+i*.053,h=850,fi=.0002,fo=.075,f=.13)
 clang(t+.061,-17,.45,1.13+.14*i,.44,.28)
pulse(32.03,-2)
shatter(32.05,-14,.36,1.28)
clip(32.11,'crash',-13,.18,.84,l=2010,f=.57)
electric(32.18,1.92,-20,[0,.44,1,-.36,1.92,-.54],(148,171,103,63,52))
skid(32.35,1.97,-16,-.18,.86)
clip(33.03,'crash',-17,-.42,.61,h=134,l=850,f=.42)
for i in range(13):
 clip(32.64+RNG.uniform(0,1.52),'chip',RNG.uniform(-31,-22),RNG.uniform(-.7,.7),RNG.uniform(.49,1.63),h=595,f=.32)
clip(34.15,'cutoff',-19,-.15,.84,h=148,w=.32)
clip(34.965,'RadioCat',-11,.018,1.49,src=3.905,dur=.793,h=174,l=10130,fo=.097,w=.12,to=voice)

# Button, title and two logo beats. A piece of the first rail shot rings
# out into the last card without replaying the full discharge.
lever(35.84,.12,-1)
thud(36.,-1,.04,.74,.46,.54)
crack(36.03,.47,-18,.1,161,.83)
current(36.065,.97,-20,.14,False,.68)
sweep(39.49,.51,-8,-.25,.89)
thud(39.5,-2,0,.81,.39,.45)
clang(39.52,-17,0,.61,1.3,.52)
strike(40.50,-2,0,.79,.41,.42)
clip(40.522,'hammer',-12,.05,.75,h=42,l=752,f=.24,r=.27)
crack(40.57,.21,-23,.03,89,.63)

# Spatial returns are printed with effects, dry character in its own stem.
reverb(walls,fx,1.2,.015,[((.017,.020),.52),((.036,.032),.42),((.041,.051),.33),((.064,.075),.23)],6240,193,.63)
reverb(field,fx,1.62,.043,[((.046,.058),.52),((.094,.082),.48),((.136,.129),.28),((.215,.186),.19)],4370,111,.54)
reverb(nave,fx,2.58,.036,[((.047,.062),.73),((.107,.097),.28),((.182,.173),.23)],2410,78,.63)
for bus in (fx,ambient):
 bus[:]*=wnd(N,[0,1,3.22,1,3.59,.21,4.36,.21,4.7,1,34.38,1,34.74,.08,35.65,.08,35.78,1])[:,None]
 bus[:]=fade(tone(bus,29),.032,.22)

import subprocess,re
def meter(x):
 proc=subprocess.run(['ffmpeg','-hide_banner','-nostats','-f','f32le','-ar',str(S),'-ac','2','-i','pipe:0',
  '-af','ebur128=peak=true:framelog=verbose','-f','null','-'],input=x.astype('<f4').tobytes(),capture_output=True,check=True)
 report=proc.stderr.decode()
 return tuple(float(re.findall(key+r':\s*([-0-9.]+)',report)[-1]) for key in ('I','Peak'))

def limit(x,ceiling=-1.98):
 # Stereo linked lookahead. Both the attack and the release sit under the
 # peak envelope, keeping transients clean at all sample positions.
 peak=maximum_filter1d(np.max(np.abs(x),axis=1),sample(.040))
 gain=np.minimum(1.,amp(ceiling)/np.maximum(peak,1.e-7))
 gain=uniform_filter1d(gain,sample(.022))
 return x*gain[:,None]

def export(name,y):
 print(name,'I, TP',meter(y),'peak',round(float(db(level(y))),2))
 write(name,S,np.rint(np.clip(y,-1,1)*32767.).astype('<i2'))

sfx=fx+ambient+voice
if '--effects' in sys.argv:
 export('sfx.wav',limit(sfx))
 sys.exit(0)

# Volt has its own breaks at both kitten calls, the counterattack and the
# stamp. Preserve these, carving space only on the short, critical hits.
rate,music=read('Volt.wav')
if rate!=S or music.shape!=(N,2) or music.dtype!=np.int16:
 raise ValueError('Volt.wav must be the 42 second stereo PCM16 print at 48 kHz')
score[:]=music.astype(np.float32)/32768.
moves=[0,2.4,2.64,.8,3.54,.8,3.79,-3.,4.47,-3.,4.92,1.,5.81,1.,5.99,0.,
  13.76,0,13.93,-1.7,14.18,-1.7,14.53,0.,17.78,0,17.98,-1.8,18.19,-1.8,18.64,0.,
  20.25,0,20.42,-1.6,20.96,-1.3,21.22,-.48,21.42,-2.5,21.69,-2.5,22.14,0.,
  23.8,-.4,24.09,-1.2,24.4,-1.2,25.,-.4,27.47,-.4,27.64,-1.3,28.93,-1.3,29.52,0.,
  34.54,0.,35.03,-4.5,35.67,-4.5,35.975,-.65,37.14,-.3,39.18,-.4,39.51,-1.]
score[:]*=amp(wnd(N,moves))[:,None]
# Level rides are written for this score. Avoid compressing the quieter
# 30–36 s passage back up to full level.
for group in [ambient,fx]:
 group[:]*=amp(wnd(N,[0,-.8,5.91,-.8,7.53,-1.2,12.,-.8,21.,-.8,24.,.25,29.8,.25,
    30.15,-1.,32.85,-1.,34.32,-.35,36.,-1.,39.41,-1.,40.48,-1.7]))[:,None]
voice[:]*=amp(1.7)
program=ambient+fx+voice+score
# Mild corrective EQ, then ganged peak control with an ITU-R BS.1770 meter
# on the print. Adjust input until the master hits its requested LUF value.
program=peq(tone(program,24),3220,1.3,-.48)
gain=-2.7
ceiling=-1.98
for _ in range(5):
 final=limit(program*amp(gain),ceiling)
 loudness,true_peak=meter(final)
 if abs(loudness+13.6)<=.1 and true_peak<=-1.6:
  break
 gain+=-13.6-loudness
 if true_peak>-1.6:
  ceiling-=true_peak+1.69
if abs(loudness+13.6)>.2 or true_peak>-1.6:
 raise RuntimeError(f'Print out of range {loudness} LUFS, {true_peak} dBTP')
export('mix.wav',final)
if '--stems' in sys.argv:
 # Float32 pre-master buses sum to the clean input of the mastering chain.
 for name,group in [('motors',ambient),('effects',fx),('cat',voice),('score',score)]:
  write(name+'.wav',S,group.astype('<f4'))
