"""Seamless, unmetered exploration beds with softly articulated trail motifs."""
import numpy as np
import pyloudnorm
from scipy.signal import butter, sosfilt
import soundfile as sf

from render_feature_music import RATE


# Each station is a slow change of voicing, not a chord struck on a downbeat.
# duration, warm-in, upper partials, air band, colour cutoff, target LUFS, stations
BEDS = {
    "snow_entrance": (86, 4.4, (.32,.14,.045), (260,960), 1350, -25.5, [
        (0,(50,57,64)), (12,(50,59,64)), (27,(47,57,62)), (40,(43,55,62)),
        (53,(47,54,62)), (65,(45,57,64)), (77,(50,57,62))]),
    "blizzard": (94, 6.0, (.18,.16,.05), (190,840), 1150, -26.0, [
        (0,(45,52,59)), (17,(45,55,59)), (32,(43,55,62)), (49,(43,53,60)),
        (63,(41,53,60)), (78,(45,52,60))]),
    "ice_cave": (98, 6.8, (.10,.24,.025), (150,580), 980, -26.5, [
        (0,(41,48,55)), (19,(41,51,58)), (33,(39,51,58)), (52,(39,46,56)),
        (69,(42,49,56)), (85,(41,48,56))]),
}

# (onset, semitones above tonic, length), then (phrase entrance, tonic).
# Rest between statements; do not retrigger the melody when the player stops.
MOTIFS = {
    "snow_entrance": (
        [(0,0,.92),(1.05,4,.83),(2.12,7,1.48),(4.13,2,1.63)],
        [(1,62),(10,57),(21,62),(30,59),(41,55),(50,62),(60,59),(71,57),(80,62)],
        (.14,.46,.57,(.21,.07,.035))),
    "blizzard": (
        [(0,0,2.18),(2.90,-5,.93),(4.02,-2,1.27)],
        [(1.3,64),(12,62),(23,64),(34,62),(45,67),(56,60),(66,65),(76,60),(86,64)],
        (.37,.58,.68,(.27,.15,.03))),
    "ice_cave": (
        [(0,0,1.18),(1.53,1,.87),(3.25,-4,1.46),(5.34,-4,1.05)],
        [(1,60),(12,60),(23,58),(35,58),(47,63),(59,58),(71,61),(83,58),(92,60)],
        (.21,.53,.60,(.055,.21,.018))),
}


def add_motif(mix, name):
    notes, entrances, (attack, release, gain, partials) = MOTIFS[name]
    for at,tonic in entrances:
        for j,(offset,interval,duration) in enumerate(notes):
            t = np.arange(round(duration*RATE))/RATE
            echo = name=="ice_cave" and j==len(notes)-1
            phase = 2*np.pi*440*2**((tonic+interval-69)/12)*t
            env = np.sin(np.pi/2*np.minimum(t/attack,1))**2
            env *= np.sin(np.pi/2*np.clip((duration-t)/release,0,1))**2
            tone = np.sin(phase)
            for k,amount in enumerate(partials,2):
                tone += amount*np.sin(k*phase)*np.exp(-t*.65)
            tone *= gain*env*(.46 if echo else 1.0)
            pan = .69 if echo else .47
            start = round((at+offset)*RATE)%len(mix)
            count = min(len(t),len(mix)-start)
            stereo = tone[:,None]*np.sqrt([1-pan,pan])
            mix[start:start+count] += stereo[:count]
            mix[:len(t)-count] += stereo[count:]


def circular_filter(audio, sos):
    # Warm up on the end of the loop so the filter state is continuous at frame 0.
    return sosfilt(sos, np.concatenate((audio[-RATE:],audio)), axis=0)[RATE:]


def render_bed(name, path):
    seconds, swell, partials, air_band, cutoff, target, stations = BEDS[name]
    rng = np.random.default_rng({"snow_entrance":217,"blizzard":331,"ice_cave":419}[name])
    frames = seconds*RATE
    mix = np.zeros((frames,2))
    for i,(start,pitches) in enumerate(stations):
        end = stations[i+1][0] if i+1<len(stations) else seconds
        for voice,key in enumerate(pitches):
            # Stagger individual strands across the seam, including the end -> start turn.
            offset = voice*.59
            span = end-start+swell
            t = np.arange(round(span*RATE))/RATE
            fade_in = np.sin(.5*np.pi*np.clip(t/swell,0,1))**2
            fade_out = np.sin(.5*np.pi*np.clip((span-t)/swell,0,1))**2
            env = fade_in*fade_out*(.97+.03*np.cos(2*np.pi*t/19+voice))
            hz = 440*2**((key-69)/12)
            begin = round((start+offset)*RATE)%frames
            count = min(len(t),frames-begin)
            for take in range(2):
                # Narrow detuning and uneven bow breath, without an audible vibrato pulse.
                detune = (-1 if take==0 else 1)*rng.uniform(.4,1.9)
                phase = 2*np.pi*hz*2**(detune/1200)*t + rng.uniform(0,2*np.pi)
                phase += .12*np.sin(2*np.pi*t/8.7+voice)
                tone = np.sin(phase)
                for harmonic,level in enumerate(partials,2):
                    tone += level*np.sin(harmonic*phase+.15*voice)
                tone *= env*(.83,.70,.46)[voice]
                pan = (.28,.52,.67)[voice]+(-.07 if take==0 else .07)
                for channel,gain in enumerate((np.sqrt(1-pan),np.sqrt(pan))):
                    mix[begin:begin+count,channel] += gain*tone[:count]
                    mix[:len(t)-count,channel] += gain*tone[count:]

    air = circular_filter(rng.standard_normal((frames,2)),
                          butter(2,air_band,btype="bandpass",fs=RATE,output="sos"))
    air /= np.sqrt(np.mean(air**2))
    drift = .75+.25*np.cos(2*np.pi*3*np.arange(frames)/frames)
    mix += air*drift[:,None]*(.055 if name=="blizzard" else .018)
    add_motif(mix,name)
    dry = mix.copy()
    space = ((.26,.13),(.59,.10),(1.18,.07)) if name=="ice_cave" else ((.12,.09),(.29,.055))
    for delay,level in space:
        mix += np.roll(dry[:,::-1], round(delay*RATE), axis=0)*level
    mix = circular_filter(mix,butter(2, (72,cutoff),btype="bandpass",fs=RATE,output="sos"))
    loudness = pyloudnorm.Meter(RATE).integrated_loudness(mix)
    mix *= min(10**((target-loudness)/20),.5/np.abs(mix).max())
    # Stream long beds to the encoder; publish only after writing the final page.
    pending = path.with_suffix(".part")
    try:
        with sf.SoundFile(pending, "w", RATE, 2, format="OGG", subtype="VORBIS") as out:
            for start in range(0,frames,65536):
                out.write(mix[start:start+65536])
        pending.replace(path)
    finally:
        pending.unlink(missing_ok=True)
