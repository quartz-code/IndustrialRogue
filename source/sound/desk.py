"""Stereo cue desk, adapted from the KV02 trailer source. Times in seconds."""
from pathlib import Path
from functools import lru_cache
import numpy as np
from scipy.io.wavfile import read, write
from scipy.signal import butter,sosfilt,resample_poly,oaconvolve,fftconvolve
from scipy.ndimage import maximum_filter1d, uniform_filter1d
RNG=np.random.default_rng(903)
S=48000
T=42
N=T*S
def sample(t): return round(t*S)
def amp(db): return 10**(db*.05)
def db(x): return 20*np.log10(1e-10+abs(x))
@lru_cache(None)
def source(name):
 p=Path('inputs')/(name+'.wav')
 s,y=read(p)
 x=y.astype(np.float32)/32768.
 if x.ndim==2: x=x.mean(axis=1)
 if s!=S:x=resample_poly(x,S,s)
 return x
def level(x=0): return np.max(np.abs(x))
def norm(x): return x/(level(x)+1e-9)
def wnd(n,t,shift=0):
 if isinstance(t,(float,int,np.float32,np.float64)):return t
 return np.interp(np.arange(n),np.array(t[::2])*S-shift,t[1::2]).astype(np.float32)
def fade(x,fi=.002,fo=.01):
 if fi:
  i=min(sample(fi),len(x)); x[:i]*=np.linspace(0,1,i).reshape([i]+[1]*(x.ndim-1))
 if fo:
  i=min(sample(fo),len(x)); x[-i:]*=np.linspace(1,0,i).reshape([i]+[1]*(x.ndim-1))
 return x
@lru_cache(1024)
def eq(fc,btype,order):
 return butter(order,fc,fs=S,btype=btype,output='sos').astype(np.float32)
def tone(x,h=0,l=0,k=2):
 if h:x=sosfilt(eq(h,'highpass',k),x,axis=0)
 if l:x=sosfilt(eq(l,'lowpass',k),x,axis=0)
 return x
def bus(): return np.zeros((N,2),np.float32)
ambient,fx,voice,score=bus(),bus(),bus(),bus()
walls,field,nave=[np.zeros(N,np.float32) for i in range(3)]
def patch(st,x,db,pan=0,w=0,f=0,r=0,to=fx):
 i=sample(st)
 off=max(0,-i)
 n=min(len(x),N-i)
 if off>=n: return
 y=x*amp(db)
 p=wnd(len(x),pan)
 sl=slice(i+off,i+n)
 to[sl,0]+=(y*np.sqrt(1.-p))[off:n]
 to[sl,1]+=(y*np.sqrt(1.+p))[off:n]
 if w:walls[sl]+=y[off:n]*w
 if f:field[sl]+=y[off:n]*f
 if r:nave[sl]+=y[off:n]*r
def clip(st,name,db,pan=0,rate=1,*,dur=None,src=0,rev=False,h=0,l=0,env=1,drive=0,fi=.001,fo=.018,w=0,f=0,r=0,to=fx):
 x=source(name) if isinstance(name,str) else name
 if rev:x=x[::-1]
 if not dur:
  if rate==1:x=x[sample(src):].copy()
  else:x=np.interp(np.arange(sample(src),len(x)-1,rate),np.arange(len(x)),x).astype(np.float32)
 else:
  n=sample(dur)
  rate=wnd(n,rate)
  idx=sample(src)+(np.cumsum(rate,dtype='float64') if isinstance(rate,np.ndarray) else np.arange(n)*rate)
  x=np.interp(idx%len(x), np.arange(len(x)),x).astype(np.float32)
 x=norm(tone(x,h,l))
 if drive: x=norm(np.tanh(x*drive))
 x*=wnd(len(x),env)
 patch(st,fade(x,fi,fo),db,pan,w,f,r,to)
def thud(t,db=0,p=0,pitch=1,f=.6,r=.5):
 clip(t,'detonate',db-7,p*.35,.7*pitch,h=29,l=190,drive=1.84,f=f*.45,r=r*.8)
 clip(t+.007,'hammer',db-11,p,.72*pitch,h=48,l=1400,f=f,r=r)
 clip(t+.04,'burst',db-11,p*.45,.67*pitch,h=24,l=105,drive=1.47,f=f*.12,r=r*.2)
def strike(t,db=0,p=0,pitch=1,w=.5,f=.25):
 clip(t,'latch',db-9,p,pitch*.58,drive=1.5,w=w,f=f)
 clip(t+.008,'damage',db-8,p*.62,pitch*.73,h=72,w=w,f=f)
 clip(t+.023,'seat',db-9,p*.45,pitch*.67,l=390,w=w*.5)
 clip(t+.067,'chip',db-11,p,pitch*.51,h=720,w=w,f=f)
def sweep(t,d,db=0,p=0,pitch=1):
 clip(t-d,'detonate',db-10,p,pitch*.6,dur=d,rev=True,src=max(.0,1.10-d*.6*pitch),fi=d*.45,fo=.018,l=1900,h=36)
 clip(t-d*.92,'burst',db-17,p,pitch*.94,dur=d*.92,rev=True,src=max(.0,1.-d*.92*.94*pitch),fi=d*.54,fo=.012,h=190)
def hiss(t,d,db=0,p=0,pitch=1,fr=.03,tail=.22):
 clip(t,'wind',db-12,p,3.8*pitch,dur=d,src=.79,h=1630,l=8400,fi=fr,fo=tail,drive=1.3,f=.67)
 clip(t+.016,'wind',db-13,p,1.77*pitch,dur=d*.91,h=450,l=3700,fi=fr*.72,fo=tail*.86,f=.4)
def texture(t,d,db=0,p=0,src=0,pitch=1,h=800,l=9200,pops=200):
 # granular contact impacts cut from the broadband component of the game's wind
 n=sample(d)
 z=source('wind')
 idx=(sample(src)+np.arange(n)*pitch)%len(z)
 y=np.interp(idx,np.arange(len(z)),z).astype(np.float32)
 env=np.zeros(n,np.float32)
 starts=np.int32(RNG.uniform(0,n,int(d*pops)))
 env[starts]=RNG.lognormal(0,.84,len(starts))
 decay=np.exp(-np.arange(1440)/RNG.integers(120,390)).astype(np.float32)
 e=oaconvolve(env,decay)[:n]
 y=tone(y,h,l)
 y*=.14+np.sqrt(np.clip(e,0.,15.))
 return norm(y)
def reverb(mono,kind,d,pre,delays,treble,hp,mix):
 # real scale discrete reflections followed by a diffuse tail
 n=sample(d)
 noise=source('wind')
 t=np.arange(n,dtype='float32')/S
 for k in range(2):
  taps=np.zeros(n,np.float32)
  for time,gain in delays:
   taps[sample(time[k])]=gain*(-1 if k and gain<.25 else 1)
  o=RNG.integers(0,len(noise)-1)
  bed=np.take(noise,np.arange(n)+o,mode='wrap')
  bed=norm(tone(bed,240,treble))
  bed2=norm(tone(np.roll(bed,13028),140,940))
  rv=(bed*np.exp(-t*11/d)+bed2*.91*np.exp(-t*6.28/d))*np.clip((t-pre)/.043,0.,1.)
  ir=norm(tone(taps,hp,treble))
  ir*=.26
  ir+=rv/(np.sqrt(np.sum(rv*rv))+1e-9)*.54
  ir=tone(ir,hp,treble)
  kind[:,k]+=oaconvolve(mono,ir)[:N]*mix
def clang(t,db,p=0,kind=1,size=.75,echo=.35):
 # Hard alloy shell resonances from short impacts, decaying irregularly
 # at each frequency band. Use no external samples.
 z=tone(source('mount')[:sample(.018)],1100)
 a=np.arange(sample(.326))/S
 y=np.zeros_like(a)
 # Damp high modes faster with small offsets between paired partials.
 for i in range(10):
  f=(420.+i*396.+i**1.76*53.3)*kind
  y+=np.cos(2*np.pi*a*f+RNG.uniform(0,6.28))*np.exp(-a*(14.+.0043*f)/size)*RNG.uniform(.44,1.28)
 x=norm(fftconvolve(z,y)[:len(y)])
 x[:sample(.014)]+=norm(z)[:sample(.014)]*.94
 clip(t,x,db,p,h=680,fi=.00044,f=echo)
def shatter(t,db=.0,p=0,sz=1.):
 clip(t,'blizzard',db,p,2.4,h=2530,fi=.00055,f=.43)
 clang(t+.014,db-.86,p,1.16/np.sqrt(sz),sz,.71)
 for j in range(5):
  clang(t+.048+RNG.exponential(.103),db-RNG.uniform(3.2,8.1),np.clip(p+RNG.normal(0,.35),-.87,.87),RNG.uniform(.83,1.96)/np.sqrt(sz),sz*RNG.uniform(.33,.56),.43)
def peq(x,f,q,g):
 from scipy.signal import iirpeak, lfilter
 b,a=iirpeak(f,q,fs=S)
 return x+(amp(g)-1)*lfilter(b.astype('float32'),a.astype('float32'),x,axis=0)
