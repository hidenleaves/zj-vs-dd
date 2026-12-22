"""霓虹天台 · 越过灯海. Original stereo instrumental, no sampled recordings.
Python 3 + NumPy + SciPy. One turn is 32 bars at 128 bpm (60 seconds).
Generate the music WAV only. All ambience, announcers and combat sounds are separate.
"""
from functools import lru_cache
from pathlib import Path
import argparse
import wave
import numpy as np
from scipy.signal import butter, sosfilt, sosfiltfilt, fftconvolve

FS = 48000
BEAT = 60 / 128
N = 32 * 4 * round(FS * BEAT)
TAU = np.pi * 2
rng = np.random.default_rng(1222)
DEST = Path(__file__).resolve().parents[2] / "assets/audio/music/battle_bgm_128.wav"


def time(length):
    return np.arange(round(length*FS)) / FS


def pitch(note):
    return 440 * 2**((note-69)/12)


def attack(t, seconds):
    return -np.expm1(-t/seconds)


def fade(y, release):
    n = min(len(y), round(release*FS))
    y[-n:] *= .5 + .5*np.cos(np.linspace(0, np.pi, n))
    return y


def band(y, low, high):
    return sosfilt(butter(2, [low, high], fs=FS, btype="band", output="sos"), y)


def dust(t, low, high):
    z = band(rng.normal(size=len(t)), low, high)
    return z/z.std()


def gate(t, duration, rise, release):
    return fade(attack(t,rise),release) * (.8 + .2*np.exp(-t/duration*4))


@lru_cache(None)
def bass(note, steps, glide=False):
    t = time(BEAT * steps / 4 + .012)
    f = pitch(note)
    curve = t + .00055 * attack(t, .018)
    if glide:
        curve -= .007 * attack(t,.026)
    phase = TAU*f*curve
    edge = np.exp(-t*13)
    core = np.sin(phase) + .42*np.sin(phase*2+.25)
    core += (.24+.22*edge)*np.sin(phase*3+.45) + .10*np.sin(phase*4)
    core += (.09+.18*edge)*np.sin(phase*5 + .2)
    for partial in (6, 8, 9, 11, 13):
        core += 1.31/partial*(.52+.76*edge)*np.sin(phase*partial+.24*partial)
    core += .12 * np.sin(phase*2.007 - .2 + .45 * np.sin(.998*phase))
    core = np.tanh(core*1.21)
    return fade(core*attack(t,.004)*(.72+.28*np.exp(-t*5)), .047)


@lru_cache(None)
def harp(note, bend=False):
    # Two unison courses, stiff-string overtones, bridge noise, finger bend.
    t = time(1.95)
    f = pitch(note)
    raise_pitch = .1225*(t-.079-.043*attack(t-.079,.043))*(t>.079) if bend else 0.
    phase = TAU*f*(t + .00036*attack(t,.013) + raise_pitch)
    y = np.zeros_like(t)
    for n, w in enumerate([1.,.63,.47,.31,.12,.186,.12,.103,.053],1):
        ph = n*np.sqrt(1+.00012*n*n)*phase
        y += w*(.64*np.sin(ph) + .36*np.sin(ph*1.0024+.22*n))*np.exp(-t*(2.65+.5*n+.13*n*n))
    y += .126*dust(t,1300,7400)*np.exp(-t*79)
    return fade(np.tanh(.90*y)*attack(t,.0012), .20)


@lru_cache(None)
def saw(note, side, sustain):
    # Short stereo string stabs behind the chorus. Leave the attacks to the harp.
    t = time(sustain*BEAT/4+.065)
    ph = TAU*pitch(note)*(1+.0043*side)*(t-.0008*attack(t,.016))
    y = np.zeros_like(t)
    for k in range(1,19):
        y += np.sin(ph*k)*np.exp(-k*t*.9)/k**.89
    return gate(t,t[-1],.019,.082)*y


@lru_cache(None)
def pulse(note):
    t = time(.51)
    p = TAU*pitch(note)*t
    y = np.sin(p+.71*np.exp(-t*16)*np.sin(p*2)) + .39*np.sin(1.996*p) + .12*np.sin(3.01*p)
    return fade(y * attack(t,.004) * np.exp(-t*14), .08)


@lru_cache(None)
def pad(note, side):
    # Chorus oscillators open gradually over the syncopated bass.
    t = time(4*BEAT+.56)
    y = np.zeros_like(t)
    for detune in [-.0027, .0039]:
        p = (TAU*pitch(note)*(1+detune+side*.0014)*t
             + .186*np.sin(TAU*(.51+.09*side)*t) + rng.uniform(0,TAU))
        for n, w in enumerate([.91,.42,.31,.19,.12,.10,.07,.055],1):
            y += np.sin(p*n)*w
    return fade(y*.41*attack(t,.095), .65)


@lru_cache(None)
def lead(note, steps, scoop=False):
    # A quiet breath edge and delayed vibrato to answer the plucked theme.
    t = time(BEAT*steps/4+.084)
    f = pitch(note)
    shape = t - (.0032 if scoop else .00037)*attack(t,.035)
    p=TAU*f*(shape+.00016*np.sin(TAU*5.28*t)*attack(t,.29)**2)
    y = np.sin(p)+.17*np.sin(1.995*p)+.12*np.sin(3*p)+.05*np.sin(4.006*p)
    y += dust(t,1200,4400)*(.017+.071*np.exp(-t*29))
    return y*gate(t,t[-1],.020,.115)*(.91+.056*np.sin(5.28*TAU*t))


@lru_cache(None)
def drums(name, take):
    if name=="kick":
        t = time(.41)
        p = TAU * (49*t+1.90*attack(t,.028)+.54*attack(t,.0036))
        body = np.sin(p)*np.exp(-8*t) + .22*np.sin(2*p)*np.exp(-21*t)
        body += .061*dust(t,400,3100)*np.exp(-155*t)
        return fade(np.tanh(body*1.72)*attack(t,.00094),.078)
    if name=="snap":
        t = time(.385)
        tone = np.sin(TAU*(186*t+.5*attack(t,.009))) + .26*np.sin(TAU*334*t)
        y = .63*tone*np.exp(-23*t)
        shells = dust(t,900,6800)
        for ms,v in [(0,1.),(.009,.62),(.019,.50),(.029,.58)]:
            y += .33*v*shells*np.exp(-49*np.maximum(t-ms,0))*(t>=ms)
        y += dust(t,1700,10000)*.11*np.exp(-14*t)
        return fade(np.tanh(y*1.26)*attack(t,.0008),.079)
    if name=="tom":
        t=time(.44)
        p=TAU*((113-take*14)*t+1.08*attack(t,.021))
        y=np.sin(p)+.43*np.sin(p*1.517)+.28*np.sin(p*2.142)
        y+=.17*dust(t,240,1940)*np.exp(-35*t)
        return fade(y*np.exp(-t*11)*attack(t,.0014),.072)
    if name=="rim":
        t=time(.14)
        return fade((np.sin(TAU*791*t)+.56*np.sin(TAU*1227*t)+.44*dust(t,925,5300))
                    *np.exp(-t*51)*attack(t,.0009),.048)
    t=time(.61 if name=="open" else .17)
    y=dust(t,6400,14100)+.21*dust(t,3600,7500)
    return fade(y*attack(t,.0014)*np.exp(-(11 if name=="open" else 46)*t),.047)


def add(track, beat, mono, gain, pan=0.):
    start = round(beat*BEAT*FS) % N
    split = min(len(mono),N-start)
    for c, position in enumerate([-1,1]):
        y = mono * (gain*np.sqrt(.5+.5*pan*position))
        track[start:start+split,c] += y[:split]
        if split < len(y):
            track[:len(y)-split,c] += y[split:]


def field():
    return np.zeros((N,2),dtype=np.float32)


# Bass note, open voicing, two-octave arpeggio and fifth.
HARMONY = {
    "F#": (30, [49,52,57,61,68], [54,61,68,69,73,68,64,61], 37),
    "D":  (26, [50,57,61,64,66], [54,57,64,66,73,69,64,61], 33),
    "A":  (33, [45,52,59,61,64], [52,57,64,71,73,66,64,61], 40),
    "E":  (28, [47,52,56,61,66], [52,59,64,68,71,68,66,59], 35),
    "B":  (35, [47,54,57,61,62], [54,59,62,66,73,69,66,62], 42),
    "C#": (37, [49,56,59,64,68], [52,56,61,68,71,68,64,61], 44),
}
PROGRESSION = (
    "F# D A E F# D A E "
    "D E F# C# D B C# E "
    "B D A E B D C# E "
    "F# D A E F# D B E"
).split()

# Positions in sixteenths. A negative note is a two-semitone finger bend.
THEME = [
    [(0,73), (3,71), (6,-69), (10,66), (12,64), (14,66)],
    [(2,69), (5,71), (6,73), (11,69), (14,66)],
    [(0,64), (2,66), (3,69), (7,73), (10,76), (14,73)],
    [(2,71), (6,68), (9,64), (13,66), (15,68)],
    [(0,69), (2,73), (5,76), (6,78), (11,76), (14,73)],
    [(2,69), (6,66), (9,64), (10,66), (15,69)],
    [(0,73), (4,71), (6,69), (9,71), (11,73), (14,69)],
    [(0,68), (3,64), (6,66), (10,64), (12,59), (14,61)],
]
ANSWER = [
    [(0,69,5), (6,71,2), (8,73,7)],
    [(0,71,6), (7,68,2), (10,64,5)],
    [(0,66,3), (3,69,2), (6,73,8)],
    [(2,71,3), (6,68,6)],
    [(0,69,6), (6,73,3), (10,76,5)],
    [(0,78,7), (7,76,2), (10,73,5)],
    [(0,71,3), (3,73,5), (9,68,5)],
    [(0,66,5), (6,64,7)],
]

def compose():
    kit, low, air, harp_bus, reed, arp = (field() for _ in range(6))
    sidechain = np.ones(N, dtype=np.float32)
    for bar,key in enumerate(PROGRESSION):
        root, chord, figure, fifth = HARMONY[key]
        down = bar*4
        at = lambda step: down + step/4
        empty = 16 <= bar < 20
        wide = 8 <= bar < 16 or bar >= 24
        raising = 20 <= bar < 24
        end = bar % 8 == 7
        # Accents are placed in a ring so every note rings into the next turn.
        for pos, note in enumerate(chord):
            for side in [-1,1]:
                gain = .056 if pos<4 else .037
                add(air,down + .008*pos, pad(note,side),gain*(1.15 if empty else 1.),.8*side)
                if (wide or bar in (4,5,6)) and pos in (1,2,3):
                    for st in ([2,6,10] if end else [2,6,9,12,14]):
                        add(air,at(st),saw(note,side,1.4 if st>7 else 2),.052,.91*side)
        kicks = ([0,10] if empty else [0,4,8,12] if wide else
                 [0,3,8,11] if bar % 2 else [0,6,8,11])
        if end: kicks = [0,6,8,10] + ([14] if bar!=31 else [])
        if bar in (6,12,27): kicks += [15]
        if bar == 23: kicks = [0,4,8]
        for step in kicks:
            add(kit,at(step),drums("kick",0), .68 if empty else .89 if step%4==0 else .74)
            ii=np.arange(round(.29*FS))
            at_kick = (ii+round(at(step)*BEAT*FS))%N
            sidechain[at_kick] = np.minimum(sidechain[at_kick],1-.52*np.exp(-ii/(FS*.085)))
        for s in ([8] if empty else [4,12]):
            add(kit,at(s)+.011,drums("snap",bar%4),.40 if empty else .53)
            add(kit,at(s)-.003,drums("rim",0),.108,.16)
        if bar%4==2 and not empty:
            add(kit,at(10.97),drums("snap",1),.137,-.14)
        for i in range(0,16,4 if empty else 2):
            if bar==23 and i>=12: continue
            loud = .073 if i%4 else .047
            pan = [-.33,.24,.34,-.22][(i//2)%4]
            add(kit,at(i)+rng.uniform(-.003,.012),drums("hat",i%7),loud,pan)
            if wide and i in [2,6,14]:
                add(kit,at(i)+.005,drums("open",bar%4),.052,-pan)
            if not empty and i%8==6 and bar%4 in (1,3):
                add(kit,at(i+1)+.016,drums("hat",1),.037,-.38)
        if bar%4==3:
            for n, step in enumerate([9,12,14,15] if end else [13,15]):
                add(kit,at(step),drums("tom",n),.14+.051*n,.4-.25*n)
        if raising:
            for i in range(8,16,2 if bar<22 else 1):
                if bar==23 and i>=14:break
                add(kit,at(i)-.005,drums("snap",i%3),.03+.014*(i-7),.22*np.sin(i))
        if empty:
            bassline=[(0,root,7),(8,fifth,2),(11,root,4)]
        elif wide:
            bassline=[(0,root,1.9),(2,root,1.55),(5,root+12,.8),(6,root,1.8),
                      (8,root,1.6),(10,fifth,1.68),(12,root,1.8),(14,root+12,1.25)]
        else:
            bassline=[(0,root,2.6),(3,root,2.4),(6,root+12,1.55),(8,root,2.45),
                      (11,fifth,1.64),(13,root,1.6),(15,root+12,.84)]
        for step,note,duration in bassline:
            if (bar in (7,15,23,31) and step>11): continue
            add(low,at(step),bass(note,duration,step==0 and bar%4==0),.49 if note==root else .35)
        if bar in (7,15,31):
            for i, n in enumerate(([28,32,33,37] if bar!=15 else [28,30,32,33])):
                add(low,at(12+i),bass(n,.94),.35)
        # Antiphonal sequencer, gradually double time.
        if not empty:
            for index in range(16 if wide or raising else 8):
                s = index if wide or raising else index*2
                if end and s>11:continue
                note=figure[index%8]
                if bar%4==2 and index%4==3: note+=12
                amp = .067 if wide or raising else .084
                add(arp,at(s)+.008,pulse(note),amp*(.74 if s%2 else 1.),(-1)**index*.56)
        if bar<8 or bar>=24:
            for step,note in THEME[bar%8]:
                t=at(step)+.005
                add(harp_bus,t,harp(abs(note),note<0),.309 if step in [0,2,6,10] else .250,-.12)
                if step==0 and bar%4==0:
                    add(harp_bus,t-.107,harp(abs(note)-5),.091,-.31)
                    add(harp_bus,t-.054,harp(abs(note)-2),.128,.18)
                if bar>=24 and step in (0,2,6):
                    add(harp_bus,t+.013,harp(abs(note)+12,note<0),.076,.43)
                if step in [0,6,10] and bar not in (7,31):
                    add(harp_bus,t+.014,harp(abs(note)-12,note<0),.097,.37)
            if bar>=24:
                for step,note,length in ANSWER[bar%8]:
                    if bar%4<2 and step not in [0,6]: continue
                    if bar==31 and step>4:continue
                    # A second, sustained answer stays below the bright attack.
                    add(reed,at(step)+.012,lead(note-12,length,step==0),.086,.17)
        elif bar<16:
            for step,note,length in ANSWER[bar-8]:
                add(reed,at(step)+.01,lead(note,length,step==0),.180,.12)
                add(harp_bus,at(step),harp(note),.100,-.19)
            for i,s in enumerate([2,7,11,14] if bar%2 else [3,6,11,14]):
                add(harp_bus,at(s)+.013,harp(figure[[0,1,3,5][i]]),.136,-.29)
        else:
            for i,s in enumerate([0,3,6,11,14] if empty else [0,2,3,6,9,10,14]):
                m = figure[([1,3,4,6,1] if empty else [1,2,3,4,6,4,5])[i]]
                add(harp_bus,at(s),harp(m),.229 if empty else .185,.27*(-1)**i)
            if bar in (17,19,21,23):
                add(reed,at(2),lead(78 if bar==17 else 76,8,True),.107,.25)
        if bar in (0,8,16,24):
            swell_t = time(1.42)
            swell = dust(swell_t,2400,12800)*np.exp(-swell_t*3.6)*attack(swell_t,.004)
            add(kit,down,swell,.061,.11)
            if bar!=16:
                add(kit,down-2.1,swell[::-1],.039,-.2)
    return kit,low,air,harp_bus,reed,arp,sidechain


def wrap_filter(x, low, high):
    # Filter the steady state, not an isolated tail with a zero boundary.
    edges = np.concatenate((x[-FS:],x,x[:FS]),axis=0)
    return sosfiltfilt(butter(2,[low,high],fs=FS,btype="band",output="sos"),edges,axis=0)[FS:-FS]


def reverb(x):
    t=time(1.85)
    out=field()
    for i in range(2):
        ir=dust(t,620,7350)*np.exp(-t*5.25)*attack(t,.015)
        ir+=.48*dust(t,340,2040)*np.exp(-t*3.81)
        ir[:int(FS*.027)] = 0
        ir/=np.linalg.norm(ir)
        tail=fftconvolve(x[:,i],ir)
        out[:,i]=tail[:N]
        out[:len(tail)-N,i]+=tail[N:]
    return out


def master():
    kit,low,air,harp_bus,reed,arp,sc=compose()
    echo=field()
    for ticks,level in [(3,.24),(6,.108),(9,.054)]:
        echo+=np.roll(harp_bus[:,::-1]+.39*reed[:,::-1],round(BEAT*FS*ticks/4),axis=0)*level
    wide=wrap_filter(air,145,5600)
    room=reverb(.40*harp_bus+.46*reed+.094*kit+.24*arp+.18*air)
    dry=harp_bus+reed+arp
    melodic=wide+dry+room+wrap_filter(echo,400,4200)
    mix=kit+sc[:,None]*low+(.44+.56*sc[:,None])*melodic
    mix=wrap_filter(mix,31,16200)
    mix=np.tanh(mix*.96)
    mix-=np.mean(mix,axis=0)
    return mix


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out",type=Path,default=DEST)
    args=parser.parse_args()
    x=master()
    x*=10**(-11/20)/np.abs(x).max()
    print("Peak",np.round(20*np.log10(np.abs(x).max()),2),"RMS",np.round(20*np.log10(x.std()),2),
          "Side",round(20*np.log10((x[:,1]-x[:,0]).std()/2),2),"seam",x[0]-x[-1])
    with wave.open(str(args.out),"wb") as f:
        f.setparams((2,2,FS,N,"NONE","not compressed"))
        f.writeframes(np.rint(x*32767).astype("<i2").tobytes())


if __name__=="__main__":
    main()
