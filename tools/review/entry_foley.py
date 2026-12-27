"""Build original short, non-vocal stage accents into a review directory.
Usage: python entry_foley.py path/to/ffmpeg output_dir
No battle hits, voice recordings or samples are used by the synthesis.
"""
import pathlib
import subprocess
import sys
import numpy as np
from scipy import signal
from scipy.io import wavfile

RATE = 44100
TIME = np.arange(RATE) / RATE
rng = np.random.default_rng(8821)


def noise(low, high):
    bp = signal.butter(3, [low, high], fs=RATE, btype="bandpass", output="sos")
    x = signal.sosfilt(bp, rng.standard_normal(RATE))
    return x / x.std()


def hit(start, rise, decay):
    dt = np.maximum(0., TIME - start)
    return (1 - np.exp(-dt / rise)) * np.exp(-dt / decay)


def puff(center, width):
    return np.exp(-((TIME - center) / width)**2)


def ring(freq):
    return np.sin(np.cumsum(np.broadcast_to(freq, TIME.shape)) * 2 * np.pi / RATE)


def sleeve():
    # Folds skim one another at different speeds. Two quiet cuff flutters.
    grains = np.abs(noise(25, 83))
    cloth = .48 * noise(275, 820) + noise(1050, 4100) * (.34 + .16 * grains)
    cloth += .08 * noise(5300, 12000)
    return cloth * (puff(.048, .028) + .64*puff(.141, .047) + .31*puff(.214, .046))


def bow():
    # Tension in linen wraps followed by the soft palm over the closed fist.
    leather = .29 * sleeve()
    at = .073
    dt = np.maximum(TIME-at, 0)
    cup = (ring(186 + 171*np.exp(-dt/.007)) + .33*ring(289)) * hit(at, .0017, .025)
    pat = .64 * noise(350, 2350) * hit(at, .0003, .013)
    pat += .34 * noise(1720, 5100) * hit(at+.006, .001, .017)
    return leather + cup + pat


def moth():
    # Tiny wing beats in a very short air reflection. No pitched sparkle.
    pulse = np.zeros_like(TIME)
    for t, w in [(.025, .32), (.089, .66), (.149, .98), (.23, .45), (.337, .16)]:
        pulse += puff(t, .018) * w
    return pulse * (noise(520, 1460)*.66 + noise(2050, 7100)*.29)


def sheath():
    # Small incidental rattle at the throat, low resonating wood underneath.
    out = .12 * sleeve()
    for t, g in [(.04, .7), (.062, .31), (.137, .12)]:
        out += .31*g*noise(920, 6200)*hit(t, .00033, .012)
        for hz, d, amp in [(353, .04, .58), (1178, .127, .35), (2020, .09, .29), (4379, .07, .19)]:
            out += g*amp*ring(hz) * hit(t, .0008, d)
    return out


def actuator():
    # The weight is already on the knee. Air release, then two latch clicks.
    out = .08 * noise(1230, 5720) * puff(.122, .097)
    out += .1 * ring(215 + 188 * puff(.091, .065)) * puff(.09, .056)
    for at, g in [(.14, .85), (.196, .63), (.241, .24)]:
        out += g*noise(66, 380)*hit(at, .003, .053)
        out += g*.61*noise(2160, 10900)*hit(at, .00023, .011)
        for hz, w in [(117, .8), (417, .39), (763, .24), (2490, .26)]:
            out += g*w*hit(at, .0008, .053)*ring(hz)
    return out + .28*hit(.2, .004, .091)*ring(63)


def main():
    tool, folder = sys.argv[1:]
    root = pathlib.Path(folder)
    for target, sculpt, end in [
        ("audio/duel/sleeve", sleeve, .34),
        ("characters/boxer/entry/salute", bow, .34),
        ("characters/shenbaiye/entry/wings", moth, .45),
        ("characters/qingya/entry/sheath", sheath, .56),
        ("characters/zj/entry/lock", actuator, .67),
    ]:
        x = sculpt()
        x *= np.clip(TIME/.004, 0, 1) * np.clip((end-TIME)/.069, 0, 1)
        x = np.tanh(.83*x[:round(RATE*end)])
        x = (.78/np.max(np.abs(x))) * x
        wav = root/(pathlib.Path(target).name+".wav")
        dest = root/"assets"/(target+".ogg")
        dest.parent.mkdir(exist_ok=True, parents=True)
        wavfile.write(wav, RATE, np.rint(x * 32767).astype(np.int16))
        subprocess.run([tool, "-loglevel", "error", "-y", "-i", str(wav),
                        "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-c:a", "libvorbis", "-q:a", "5", str(dest)], check=True)
        print(target, end, dest.stat().st_size, "dBFS", round(10*np.log10(np.mean(x*x)), 1))


if __name__ == "__main__":
    main()
