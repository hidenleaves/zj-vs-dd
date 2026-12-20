"""Original cue library for 六境连战. 16 bars in D, 96 bpm, no audio samples.
Run python tools/review/six_music.py --ffmpeg <binary>. Needs numpy and scipy.
All long tails wrap across the music loop, one-shots decay to silence.
"""
from pathlib import Path
import argparse, math, subprocess, wave
import numpy as np
from scipy.signal import butter, sosfilt

FS=44100
OUT=Path(__file__).resolve().parents[2]/"assets/audio/duel"
BEAT=60/96
PI=np.pi
rand=np.random.default_rng(2482)

def hz(m):return 440.*2**((m-69)/12.)
def timeline(length):return np.arange(round(length*FS))/FS
def osc(freq,t,phase=0):return np.sin(2*PI*freq*t+phase)
def noise(n,a,b):
    z=rand.normal(size=n)
    y=sosfilt(butter(2,(a,b),"band",fs=FS,output="sos"),z)
    return y/(y.std()+1e-6)
def tail(x,secs=.08):
    n=min(len(x)//2,round(secs*FS))
    x[-n:]*=np.sin(np.linspace(PI/2,0,n))**2
    return x
def attack(t,s):return 1.-np.exp(-t/s)

def zither(m,length=2.8,slide=0):
    f=hz(m)
    t=timeline(length)
    # Two lightly mismatched strings, a plucked transient, and an after-bend.
    wave=2*PI*f*(t+.00006*(1-np.exp(-65*t))+slide*.0028*attack(t,.10)**3)
    y=0.
    for k,w in enumerate([1.,.56,.28,.09,.14,.09,.04,.03],1):
        phase=k*wave*np.sqrt(1.+.00016*k*k)
        y+=w*(.65*np.sin(phase)+.35*np.sin(phase*1.0021))*np.exp(-t*(1.6+.44*k+.040*k*k))
    y+=.11*noise(len(t),900,4100)*np.exp(-t*57)
    return tail(y*attack(t,.0015))

def flute(m,length,bend=1):
    f=hz(m)
    t=timeline(length+.07)
    onset=.016*attack(t,.21)
    # A short scooped attack, delayed vibrato, then air at note release.
    phase=2*PI*f*(t-bend*.00131*attack(t,.06)+.00014*attack(t,.21)*osc(4.76,t))
    air=noise(len(t),1450,3600)
    env=attack(t,.044)*(.86+.085*osc(4.7,t))*(1.-.12*t/length)
    y=np.sin(phase)+.18*np.sin(phase*2)+.085*np.sin(phase*3+.18)+.029*air
    return tail((y*env+.08*air*attack(t,.012)*np.exp(-24*t)),.155)

def gong(m,length=3.7):
    f=hz(m)
    t=timeline(length)
    y=0.
    for ratio,damping,gain in [(1,1.73,1),(.995,1.9,.30),(2.012,2.0,.36),(2.75,2.8,.135),(4.17,5,.08),(5.8,5,.052)]:
        y+=gain*osc(f*ratio,t)*np.exp(-t*damping)
    return tail(y*attack(t,.006))

def strings(m,length=3.9):
    t=timeline(length)
    y=np.zeros_like(t)
    f=hz(m)
    for ratio,gain in [(1.,1.),(.997,.35),(1.005,.34),(2.,.36),(3.,.116),(4.,.06),(5.,.04)]:
        y+=gain*osc(f*ratio,t,rand.uniform(0,PI)+.03*osc(3.85,t))
    return y*np.sin(PI*t/length)**1.62

def taiko(weight=1.):
    t=timeline(.92)
    phase=2*PI*(59*weight*t+1.46*attack(t,.029))
    y=(np.sin(phase)+.32*np.sin(phase*1.482)*np.exp(-8*t))*np.exp(-7*t)
    y+=.16*noise(len(t),390,1830)*np.exp(-48*t)
    return tail(y*attack(t,.0017))

def bamboo(f=892.):
    t=timeline(.22)
    y=(osc(f,t)+.65*osc(f*1.59,t)+.23*noise(len(t),540,4200))*attack(t,.0009)*np.exp(-34*t)
    return tail(y,.035)

class Cue:
    def __init__(self,duration,loop=False):
        self.pcm=np.zeros((round(FS*duration),2))
        self.loop=loop
    def add(self,sec,src,gain=1.,pan=0.,echo=.0):
        for delay,level,side in [(0,1.,pan),(.079,echo*.55,-pan*.86),(.206,echo*.48,pan*.3),(.314,echo*.33,-pan*.5),(.622,echo*.21,pan*.88)]:
            if level<=0:continue
            pos=round((sec+delay)*FS)
            N=len(self.pcm)
            if self.loop:pos%=N
            if pos>=N:continue
            Y=src[:,None]*np.sqrt([.5-.5*side,.5+.5*side])*(gain*level)
            use=min(N-pos,len(Y))
            self.pcm[pos:pos+use]+=Y[:use]
            if self.loop and use<len(Y):self.pcm[:len(Y)-use]+=Y[use:]
    def save(self,name,peak=-3.6):
        x=self.pcm.copy()
        if not self.loop:tail(x[:,0],.12);tail(x[:,1],.12)
        x-=x.mean(axis=0)
        x=np.tanh(.93*x)
        x*=10**(peak/20)/np.abs(x).max()
        print(name,len(x)/FS,"rms",round(10*np.log10(np.mean(x*x)),2),"peak",peak)
        data=np.rint(np.clip(x,-.999,.999)*32767).astype('<i2').tobytes()
        if self.loop:
            subprocess.run([encoder,"-nostdin","-y","-loglevel","error","-f","s16le","-ar",str(FS),"-ac","2","-i","pipe:0","-map_metadata","-1","-c:a","libvorbis","-q:a","5",str(OUT/(name+".ogg"))],input=data,check=True)
        else:
            with wave.open(str(OUT/(name+".wav")),"wb") as fp:
                fp.setparams((2,2,FS,0,"NONE","NONE"));fp.writeframes(data)

def ascent():
    # 16-bar question and reply. Bars 9-16 hand the opening cell to the flute.
    a=Cue(64*BEAT,True)
    pattern=[
        (38,45,50,57),(36,43,48,55),(34,41,50,57),(33,40,45,52),
        (38,45,50,57),(41,48,53,60),(36,43,48,55),(38,45,50,57),
        (43,50,55,62),(38,45,50,57),(34,41,50,57),(36,43,48,55),
        (38,45,50,57),(41,48,53,60),(36,43,48,55),(33,40,45,52)]
    for bar,chord in enumerate(pattern):
        at=bar*4.
        def put(beat,x,gain,pan=0.,echo=.19):a.add((at+beat)*BEAT,x,gain,pan,echo)
        put(-.59,strings(chord[0]),.199,-.1)
        put(-.43,strings(chord[1]),.118,.37)
        put(-.19,strings(chord[2]),.089,-.33)
        put(0.,zither(chord[0]),.41,-.12)
        for offset,key,g in [(0.51,1,.212),(1,2,.14),(1.756,3,.102),(2.495,2,.171),(3.01,1,.12)]:
            put(offset,zither(chord[key],1.45),g,-.44 if key==2 else .41,.39)
        put(.0,taiko(),.63 if bar%4==0 else .52)
        put(2.515 if bar%2 else 2.,taiko(1.26),.30)
        put(1.,bamboo(810.),.096,-.41)
        put(3.015,bamboo(917.),.124,.33)
        if bar%4==3:
            put(3.51,taiko(1.37),.23)
            put(3.755,bamboo(1072.),.093,.25)
        for beat in [.496,1.49,2.493,3.48]:
            t=timeline(.12)
            put(beat,noise(len(t),4100,9200)*np.exp(-34*t)*attack(t,.002),.023,.46)
        if bar in [0,4,8,12]:
            put(.016,gong(74 if bar%8==0 else 69),.17,.62,.6)
    lead=[
        [(0,62,1.35),(1.5,65,.45),(2,67,.88),(3,69,.5),(3.5,72,.47)],
        [(0,67,1.72),(2,65,.65),(2.75,62,.95)],
        [(.5,62,.53),(1,65,.71),(2,69,1.51),(3.5,67,.42)],
        [(0,64,1.5),(2,62,.92),(3.25,57,.4),(3.5,60,.45)],
        [(0,62,.93),(1,69,1.42),(2.5,72,.4),(3,74,.9)],
        [(0,77,1.62),(2,74,.95),(3,72,.65)],
        [(0,67,1.44),(1.5,69,.51),(2,72,.95),(3,67,.89)],
        [(0,62,2.65),(3.5,65,.38)],
        [(0,67,1.74),(2,69,.41),(2.5,72,.42),(3,74,1.)],
        [(0,69,2.25),(2.5,67,.48),(3.,65,.98)],
        [(.5,62,.91),(1.5,65,.4),(2,67,.91),(3,69,.97)],
        [(0,72,1.15),(1.5,69,.45),(2,67,1.75)],
        [(0,65,.9),(1,69,.91),(2,74,1.68)],
        [(0,77,1.48),(1.5,74,.37),(2,72,.91),(3,69,.73)],
        [(0,67,1.41),(1.5,65,.35),(2,62,1.02),(3.5,60,.43)],
        [(0,57,2.3),(3,57,.43),(3.5,60,.41)]]
    for j,bar in enumerate(lead):
        for k,(beat,m,duration) in enumerate(bar):
            at=(j*4+beat)*BEAT
            if j>=8 and not (j==15 and beat>=3):
                a.add(at,flute(m,duration*BEAT,1 if k==0 else .26),.30,.095,.42)
                if k==0:a.add(at-.018,zither(m-12),.21,-.37,.4)
            else:
                a.add(at+rand.uniform(-.007,.007),zither(m,2.4,.31 if duration>.8 else 0),.419 if duration>.7 else .303,.086,.47)
                if duration>1.3:a.add(at+.013,gong(m+12),.068,-.53,.63)
    a.save("ascent",-3.7)

def fanfares():
    for name,series in {
        "seal":[(0,62),(.11,69),(.23,74),(.39,79)],
        "retreat":[(0,57),(.22,53),(.49,50)],
        "summit":[(0,50),(.095,57),(.19,62),(.33,65),(.46,69),(.76,72),(1.01,74),(1.35,81)],
        "stance":[(0,74),(.094,79)]}.items():
        a=Cue(series[-1][0]+(.34 if name=="stance" else 1.91))
        if name!="stance":a.add(0.,taiko(),.65)
        else:a.add(0.,bamboo(780),.49)
        for k,(at,m) in enumerate(series):
            a.add(at,zither(m,2.),.53*(-.19*(k%2)+1),.24 if k%2==1 else -.25,.32)
        t,m=series[-1]
        a.add(t,gong(m if name!="summit" else m-12),.44,0,.25)
        if name=="summit":
            a.add(t,taiko(),.72)
            for m in [50,57,62]:a.add(t-.33,strings(m,2.32),.24)
        a.save(name,-4.6 if name!="stance" else -8)

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--ffmpeg",required=True)
    encoder=parser.parse_args().ffmpeg
    OUT.mkdir(parents=True,exist_ok=True)
    ascent();fanfares()
