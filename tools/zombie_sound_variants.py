#!/usr/bin/env python3
"""Dec 8: more variety for fights.

1. Extra zombie death groans cut and blended from the ZOMBIE VOICES Free Starter Pack (the clean "Cinematic" takes).
   The pack has only two death takes; this adds six more made from its death and hurt takes:
     zvoice_dead_31  the first groan of dead_23 on its own (it holds two groans with a gap at 2.8 s)
     zvoice_dead_32  the second groan of dead_23 on its own
     zvoice_dead_33  hurt_04 running straight into dead_05
     zvoice_dead_34  hurt_20 into the second groan of dead_23, a little slower and deeper
     zvoice_dead_35  dead_05 slowed down (deeper, longer)
     zvoice_dead_36  the snarl from attack_16 cut off by a quicker dead_05
2. Impact sounds from Kenney's "Impact Sounds" pack (CC0, kenney.nl; the Godot port at
   github.com/Boyquotes/kenney-impact-sounds-for-godot) for hits on the infected, in place of the old synth beep:
     hitfx_light_01-10  punch_medium + soft_medium (an ordinary hit)
     hitfx_kill_01-10   punch_heavy + soft_heavy (the blow that kills)

Usage: python3 tools/zombie_sound_variants.py <ZOMBIE VOICES pack folder> <Kenney impact sounds folder>
Writes into audio/sfx. Needs ffmpeg.
"""
import glob, os, re, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "audio", "sfx")


def run(args):
    subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y"] + args, check=True)


def peak(path):
    r = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-i", path, "-af", "volumedetect", "-f", "null", "-"],
                       capture_output=True, text=True)
    return float(re.findall(r"max_volume: (-?[\d.]+) dB", r.stderr)[0])


def finish(wav, dst, top=-3.0):
    """Peak to `top` dB, mono 44.1 kHz Vorbis, like the import tool does for voices."""
    gain = top - peak(wav)
    run(["-i", wav, "-af", "volume=%.2fdB,alimiter=limit=0.95:level=false" % gain,
         "-c:a", "libvorbis", "-q:a", "3", "-ac", "1", "-ar", "44100", dst])


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    zv, kenney = sys.argv[1], sys.argv[2]
    src = {}
    for f in glob.glob(os.path.join(zv, "**", "Cinematic*", "*", "zombie_*_dry.wav"), recursive=True):
        m = re.search(r"zombie_([a-z]+_\d+)_dry\.wav$", os.path.basename(f))
        if m:
            src[m.group(1)] = f
    need = ["dead_05", "dead_23", "hurt_04", "hurt_20", "attack_16"]
    missing = [k for k in need if k not in src]
    if missing:
        sys.exit("missing from the zombie pack: %s" % ", ".join(missing))
    tmp = tempfile.mkdtemp()
    os.makedirs(OUT, exist_ok=True)

    def w(name):
        return os.path.join(tmp, name + ".wav")

    def piece(key, start, end, name, rate=1.0, fade_in=0.01, fade_out=0.12):
        # a slice of one take; rate < 1 plays it slower and deeper (like slowing a tape)
        dur = end - start
        af = "atrim=%.3f:%.3f,asetpts=PTS-STARTPTS,afade=t=in:d=%.3f,afade=t=out:st=%.3f:d=%.3f" % (
            start, end, fade_in, max(0.0, dur - fade_out), fade_out)
        if rate != 1.0:
            af += ",asetrate=48000*%.3f,aresample=48000" % rate
        run(["-i", src[key], "-af", "aresample=48000," + af, "-ac", "1", w(name)])
        return w(name)

    def join(a, b, name, overlap=0.08):
        run(["-i", a, "-i", b, "-filter_complex", "[0][1]acrossfade=d=%.3f:c1=tri:c2=tri" % overlap, w(name)])
        return w(name)

    made = 0
    finish(piece("dead_23", 0.0, 2.78, "d31", fade_out=0.25), os.path.join(OUT, "zvoice_dead_31.ogg")); made += 1
    finish(piece("dead_23", 2.86, 4.66, "d32", fade_in=0.02, fade_out=0.3), os.path.join(OUT, "zvoice_dead_32.ogg")); made += 1
    h4 = piece("hurt_04", 0.0, 0.5, "h4", fade_out=0.08)
    d5 = piece("dead_05", 0.0, 1.43, "d5", fade_out=0.2)
    finish(join(h4, d5, "d33"), os.path.join(OUT, "zvoice_dead_33.ogg")); made += 1
    h20 = piece("hurt_20", 0.0, 0.45, "h20", fade_out=0.06)
    d23b = piece("dead_23", 2.86, 4.66, "d23b", rate=0.9, fade_in=0.02, fade_out=0.3)
    finish(join(h20, d23b, "d34"), os.path.join(OUT, "zvoice_dead_34.ogg")); made += 1
    finish(piece("dead_05", 0.0, 1.43, "d35", rate=0.8, fade_out=0.25), os.path.join(OUT, "zvoice_dead_35.ogg")); made += 1
    a16 = piece("attack_16", 0.0, 0.42, "a16", fade_out=0.05)
    d5f = piece("dead_05", 0.0, 1.43, "d5f", rate=1.12, fade_out=0.2)
    finish(join(a16, d5f, "d36", overlap=0.05), os.path.join(OUT, "zvoice_dead_36.ogg")); made += 1
    print("death groans made:", made)

    sets = {"light": ["impact_punch_medium", "impact_soft_medium"], "kill": ["impact_punch_heavy", "impact_soft_heavy"]}
    for kind, stems in sets.items():
        n = 0
        for stem in stems:
            for f in sorted(glob.glob(os.path.join(kenney, stem + "_0*.ogg"))):
                n += 1
                finish(f, os.path.join(OUT, "hitfx_%s_%02d.ogg" % (kind, n)), top=-1.0)
        print("hitfx_%s:" % kind, n)


if __name__ == "__main__":
    main()
