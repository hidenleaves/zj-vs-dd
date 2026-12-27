"""Original, non-musical Foley for two stills. No imported samples."""
import numpy as np, pathlib, subprocess, sys
from scipy import signal
from scipy.io import wavfile
# Build into a review directory. Never overwrite the checked-in mix.
if len(sys.argv)!=3:
    raise SystemExit('Usage: python v2_foley.py <ffmpeg executable> <review folder>')
root=pathlib.Path(sys.argv[2]).resolve()
dest=root/'assets'/'characters'
(root/'evidence').mkdir(parents=True,exist_ok=True)
rate=44100
n=rate*3
t=np.arange(n)/rate
rng=np.random.default_rng(712497)

def air(a,b):
    sos=signal.butter(3,[a,b],fs=rate,btype='bandpass',output='sos')
    x=signal.sosfilt(sos,rng.standard_normal(n))
    return x/x.std()

def env(a,up,decay,fall=0.):
    u=np.maximum(0.,t-a)
    return (1-np.exp(-u/up))*np.exp(-np.maximum(0.,u-fall)/decay)
def pitch(freq):
    return np.sin(np.cumsum(np.broadcast_to(freq,t.shape))*2*np.pi/rate)
def layer(x,p=0.):
    m[:,0]+=x*np.sqrt(.5-.5*p)
    m[:,1]+=x*np.sqrt(.5+.5*p)
def brass(at,f,amp,decay,pan):
    for k,w in zip([1.,1.59,2.32,3.66,4.54,6.18,7.26],[.83,.74,.53,.25,.18,.12,.064]):
        layer(w*amp*env(at,.00055,decay/(.54+.17*k))*pitch(f*k*(1+.014*np.exp(-np.maximum(0.,t-at)/.033))),pan)
def tick(at,amp,pan):
    layer(air(2800,12200)*amp*env(at,.00028,.0044),pan)
    layer(air(550,2580)*amp*.72*env(at+.003,.001,.009),pan)
def export(char,name,body):
    global m
    m=np.zeros((n,2))
    body()
    # Very short stereo room response and restrained low-frequency protection.
    for i in range(2):
        h=rng.standard_normal(int(rate*.74))*np.exp(-np.arange(int(rate*.74))/(rate*.14))
        h=signal.sosfilt(signal.butter(2,[160,4400],btype='bandpass',fs=rate,output='sos'),h)
        h=h/np.linalg.norm(h)
        h[:1320]=0
        m[:,i]+=signal.fftconvolve(m[:,i],h,mode="full")[:n]*.24
        m[:,i]=signal.sosfilt(signal.butter(2,41,fs=rate,btype="highpass",output="sos"),m[:,i])
    m*=np.clip((2.89-t)/.29,0,1)[:,None]
    m=np.tanh(.81*m)
    m*=.68/np.max(np.abs(m))
    f=root/'evidence'/(char+'-foley.wav')
    wavfile.write(f,rate,(m*32766).astype(np.int16))
    p=dest/char/'finish'/(name+'.ogg')
    p.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run([sys.argv[1],'-y','-loglevel','error','-i',str(f),'-codec:a','libvorbis','-q:a','5',str(p)],check=True)
    print(char, p.stat().st_size, 'dBFS rms',round(20*np.log10(np.sqrt(np.mean(m*m))),2))

def steel():
    # Pressurise, asymmetric hydraulic lock and heavy resonating impact.
    layer(air(200,1280)*env(.008,.066,.09)*.23,-.25)
    at=.135
    u=np.maximum(0,t-at)
    layer(env(at,.0012,.196)*pitch(58+123*np.exp(-u/.043))*.96)
    layer(air(78,330)*env(at,.0022,.135)*.34)
    brass(at,258,.24,.109,.22)
    tick(at,.73,.06)
    tick(at+.038,.37,.32)
    brass(.208,507,.083,.165,.49)
    # Relay falling out of drive, exposed arcs, fine streaks of drizzle.
    for k in range(37):
        s=rng.uniform(.23,1.35)
        tick(s,.066*rng.uniform(.42,1.5)*np.exp(-s*.96),rng.uniform(-.38,.84))
    for k in range(2):
        layer(air(3100,10600)*env(.13,.24,1.45)*.02,(-1)**k*.66)
    layer((air(420,1350)*.046+air(3120,6900)*.043)*env(.32,.052,.54),.4)
    layer(pitch(94+75*np.exp(-np.maximum(0.,t-.35)/.4))*env(.18,.12,.53)*.18)
    for at,w in [(.76,.23),(.813,.13),(1.17,.06)]:
        tick(at,w,-.32)
        brass(at,421,w*.39,.086,-.32)
    for k in range(25):
        s=rng.uniform(1.02,2.69)
        layer(pitch(rng.uniform(711,1690)+520*np.clip((t-s)/.012,0,1))*.023*env(s,.0005,.009),rng.uniform(-1,1))

def bird():
    layer(air(92,460)*env(.001,.043,.33)*.18,.19)
    layer(air(980,4500)*env(.001,.055,.18)*.054,.51)
    # Two plates seat together, the escapement winds down.
    for at,f,w in [(.126,528,.36),(.155,372,.22),(.256,821,.16),(.348,653,.105),(.47,753,.11),(.604,732,.074)]:
        brass(at,f,w,.057,-.28)
        tick(at,w*1.25,-.21)
    for k in range(6):
        layer(air(1170,6100)*env(.51+k*.038,.005,.016)*.05,-.42+k*.05)
    # A small clockwork chirp (inharmonic, breathy, accelerating) and reply.
    for at,span,f0,f1,gain in [(.822,.088,1521,2720,1.),(.935,.099,2015,1639,.72),(1.39,.143,1687,2336,.52)]:
        x=np.clip((t-at)/span,0,1)
        f=f0+(f1-f0)*x+np.sin(np.pi*x)*231+np.sin(36*x)*16+air(24,68)*18
        throat=pitch(f)+.21*pitch(f*2.033)+air(2200,6300)*.14
        layer(throat*np.sin(x*np.pi)**1.8*(.149*gain),-.31)
    brass(.82,1326,.048,.36,-.48)
    for s in [1.65,1.743,2.029]:
        tick(s,.12,-.06)
        brass(s,495,.055,.085,-.06)
    for sign in [-1,1]:
        layer(air(216,834)*env(.22,.41,1.46)*.036,sign*.61)
    layer(air(250,1500)*env(1.28,.164,.29)*.053,.43)

export('zj','lock',steel)
export('moqianji','songbird',bird)
