#!/usr/bin/env python3
"""Films the scenes of record.gd and cuts them into the trailer.

    tools/trailer/make_trailer.py <godot> <out.mp4> [--lang en] [--small] [--keep DIR] [--only a,b]

Needs xvfb-run, ffmpeg and Pillow. The cuts follow the boss theme of the
Himmelsriss (160 BPM): one bar is 1.5 s, every scene is a whole number of
bars or half bars long. --only films just these scenes again and takes the
others from --keep.

    tools/trailer/make_trailer.py <godot> <folder> --shots [--lang en]

takes the eight screenshots for the store instead (1920x1080 PNG).
"""
import argparse, os, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
FPS = 60

# scene of record.gd, seconds in the trailer
CUTS = [
    ("open", 3.0), ("roofs", 4.5),
    ("beam", 3.0), ("whirl", 1.5), ("clones", 3.0), ("will", 1.5),
    ("tree", 1.5), ("fuse", 1.5), ("core", 3.0),
    ("ember", 3.0), ("sun", 3.0), ("root", 1.5), ("tide", 1.5),
    ("vael", 1.5), ("korrag", 3.0), ("sarukh", 1.5), ("ren", 1.5), ("nihil", 1.5),
    ("crowd", 3.0), ("final", 1.5), ("title", 3.0),
]
# from, to (seconds), text per language
TEXTS = [
    (3.3, 7.2, {"en": "The sky has broken.", "de": "Der Himmel ist zerbrochen."}),
    (7.8, 11.5, {"en": "Master five paths.", "de": "Meistere fünf Pfade."}),
    (19.6, 22.3, {"en": "Fuse them all.", "de": "Verschmilz sie alle."}),
    (22.8, 27.0, {"en": "Become the storm.", "de": "Werde zum Sturm."}),
    (31.8, 36.0, {"en": "Face the fallen masters.", "de": "Stell dich den gefallenen Meistern."}),
]
# Screenshots: scene of record.gd, which picture of the row, file name
SHOTS = [
    ("shot_1", 8, "1-korrag"), ("shot_2", 2, "2-sun-lance"), ("shot_3", 6, "3-sun-form-nihil"),
    ("shot_4", 2, "4-maelstrom"), ("shot_5", 0, "5-skill-tree"), ("shot_6", 4, "6-sky-tower"),
    ("shot_7", 1, "7-black-ember"), ("shot_8", 7, "8-tide-colossus"),
]
TITLE = ("AUREM", "WATCH OF THE FIVE PATHS")
TITLE_AT = 45.0
LENGTH = 48.0


def run(cmd, **kw):
    subprocess.run(cmd, check=True, **kw)


def play(scene, a, work, project, movie=True):
    """Lets the game play one scene of record.gd, returns its output."""
    env = dict(os.environ, TRAILER_SCENE=scene, TRAILER_LANG=a.lang, TRAILER_SHOTS=work, LIBGL_ALWAYS_SOFTWARE="1",
               LP_NUM_THREADS="1", XDG_DATA_HOME=os.path.join(work, "data_" + scene))
    os.makedirs(env["XDG_DATA_HOME"], exist_ok=True)
    cmd = ["xvfb-run", "-a", "-s", "-screen 0 2560x1440x24", a.godot, "--path", project,
           "--rendering-driver", "opengl3", "--fixed-fps", str(FPS), "--script", "res://tools/trailer/record.gd"]
    if movie:
        cmd += ["--write-movie", os.path.join(work, scene + ".avi")]
    out = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=900).stdout
    if "SCRIPT ERROR" in out:
        sys.exit("%s failed:\n%s" % (scene, out[-3000:]))
    return out


def film(scene, a, work, project):
    out = play(scene, a, work, project)
    mark = re.search(r"TRAILER MARK (\d+)", out)
    if not mark:
        sys.exit("%s failed:\n%s" % (scene, out[-3000:]))
    with open(os.path.join(work, scene + ".mark"), "w") as f:
        f.write(mark.group(1))
    print("filmed", scene, flush=True)


def shoot(shot, a, work, project):
    scene, pick, name = shot
    play(scene, a, work, project, movie=False)
    img = Image.open(os.path.join(work, "%s_%02d.png" % (scene, pick))).convert("RGB")
    img.save(os.path.join(a.out, "%s-%s.png" % (name, a.lang)))
    print("shot", name, img.size, flush=True)


def copy_project(a, work):
    """A copy of the project, so the window size and the import cache of the
    real one stay as they are."""
    project = os.path.join(work, "project")
    shutil.rmtree(project, ignore_errors=True)
    shutil.copytree(REPO, project, ignore=shutil.ignore_patterns(".git", ".godot"))
    with open(os.path.join(project, "override.cfg"), "w") as f:
        f.write("[display]\nwindow/size/window_width_override=%d\nwindow/size/window_height_override=%d\n" % ((960, 540) if a.small else (1920, 1080)))
    if not os.path.exists(os.path.join(project, "build_info.gd")):
        with open(os.path.join(project, "build_info.gd"), "w") as f:
            f.write('extends RefCounted\nconst SHA := "trailer"\nconst BUILD := 0\nconst VERSION := "trailer"\n')
    subprocess.run([a.godot, "--headless", "--path", project, "--import"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return project


def font(size, weight):
    f = ImageFont.truetype(os.path.join(HERE, "Cinzel.ttf"), size)
    f.set_variation_by_axes([weight])
    return f


def gold(size, mask):
    """Vertical gold gradient, cut out with the text mask."""
    w, h = size
    box = mask.getbbox()
    grad = Image.new("RGB", (1, h))
    for y in range(h):
        k = min(max((y - box[1]) / max(1, box[3] - box[1]), 0), 1)
        grad.putpixel((0, y), tuple(int(p + (q - p) * k) for p, q in zip((255, 246, 214), (226, 160, 62))))
    out = grad.resize((w, h)).convert("RGBA")
    out.putalpha(mask)
    return out


def text_image(path, size, lines, px, y, shade):
    w, h = size
    mask = Image.new("L", size, 0)
    d = ImageDraw.Draw(mask)
    for i, line in enumerate(lines):
        p = px[i] if isinstance(px, (list, tuple)) else px
        f = font(int(p * h / 1080), 800)
        d.text((w // 2, int(y[i] * h)), line, font=f, fill=255, anchor="mm")
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    if shade == "band":
        # A soft dark band behind the text keeps it readable over any scene.
        band = Image.new("L", (1, h), 0)
        for yy in range(h):
            band.putpixel((0, yy), int(175 * max(0.0, 1 - abs(yy / h - y[0]) / 0.11) ** 0.7))
        img.paste((6, 3, 14, 255), (0, 0), band.resize(size))
    else:
        img.paste((6, 3, 14, 255), (0, 0), Image.new("L", size, 110))
    glow = mask.resize((w // 4, h // 4)).filter(ImageFilter.GaussianBlur(h / 200)).resize(size)
    img = Image.alpha_composite(img, Image.merge("RGBA", [Image.new("L", size, c) for c in (150, 80, 255)] + [glow.point(lambda v: int(v * 0.8))]))
    img = Image.alpha_composite(img, gold(size, mask))
    img.save(path)


def cut(a, work):
    size = (960, 540) if a.small else (1920, 1080)
    cmd, graph, pads = ["ffmpeg", "-v", "error", "-y"], [], ""
    for i, (scene, sec) in enumerate(CUTS):
        mark = int(open(os.path.join(work, scene + ".mark")).read()) / FPS
        cmd += ["-ss", "%.4f" % mark, "-t", str(sec), "-i", os.path.join(work, scene + ".avi")]
        frames = round(sec * FPS)
        graph.append("[%d:v]tpad=stop_mode=clone:stop_duration=1,trim=end_frame=%d,setpts=PTS-STARTPTS,scale=%d:%d,setsar=1,fps=%d[v%d]" % (i, frames, *size, FPS, i))
        graph.append("[%d:a]aresample=48000,apad,atrim=0:%s,asetpts=PTS-STARTPTS,afade=t=in:d=0.02,afade=t=out:st=%s:d=0.05[a%d]" % (i, sec, sec - 0.05, i))
        pads += "[v%d][a%d]" % (i, i)
    n = len(CUTS)
    graph.append("%sconcat=n=%d:v=1:a=1[v][sfx]" % (pads, n))
    # Texts and the title, faded in and out.
    last = "v"
    stills = [(s, e, [t[a.lang]], 76, [0.875], "band") for s, e, t in TEXTS]
    stills.append((TITLE_AT + 0.25, LENGTH, TITLE, [230, 78], [0.42, 0.60], "full"))
    for k, (s, e, lines, px, y, shade) in enumerate(stills):
        png = os.path.join(work, "text%d.png" % k)
        text_image(png, size, lines, px, y, shade)
        cmd += ["-loop", "1", "-framerate", str(FPS), "-t", "%.3f" % (e - s), "-i", png]
        out = "" if shade == "full" else ",fade=t=out:st=%.3f:d=0.25:alpha=1" % (e - s - 0.25)
        graph.append("[%d:v]format=rgba,fade=t=in:d=%s:alpha=1%s,setpts=PTS+%.3f/TB[t%d]" % (n + k, 0.5 if shade == "full" else 0.2, out, s, k))
        graph.append("[%s][t%d]overlay=eof_action=pass[x%d]" % (last, k, k))
        last = "x%d" % k
    # White flash on the last hit, then the title; fade to black at the end.
    graph.append("[%s]split[fa][fb];[fa]trim=0:%s,fade=t=out:st=%s:d=0.35:color=white[f1];[fb]trim=start=%s,setpts=PTS-STARTPTS,fade=t=in:d=0.6:color=white,fade=t=out:st=2.6:d=0.4[f2];[f1][f2]concat=n=2:v=1,format=yuv420p[vout]"
                 % (last, TITLE_AT, TITLE_AT - 0.35, TITLE_AT))
    m = n + len(stills)
    music = os.path.join(REPO, "assets", "music", "rift_boss.ogg")
    cmd += ["-stream_loop", "2", "-i", music]
    # The music stops on the flash; its last beat and the hit ring on.
    graph.append("[%d:a]aresample=48000,aformat=channel_layouts=stereo,atrim=0:%s,afade=t=out:st=%s:d=0.12,apad,atrim=0:%s,volume=-7dB,asplit[mu][mb]" % (m, TITLE_AT + 0.05, TITLE_AT - 0.07, LENGTH))
    graph.append("[mb]atrim=%s:%s,asetpts=PTS-STARTPTS,apad=pad_dur=3,aecho=0.8:0.8:190|375|750|1125|1500|1900:0.6|0.5|0.4|0.3|0.22|0.15,volume=-2dB,adelay=%d:all=1[ring]" % (TITLE_AT - 0.4, TITLE_AT, int(TITLE_AT * 1000) - 380))
    # A deep boom under the title.
    graph.append("aevalsrc='0.4*sin(2*PI*(44*t+7*(1-exp(-7*t))))*exp(-1.5*t)':s=48000:d=3,aformat=channel_layouts=stereo,adelay=%d:all=1[boom]" % int((TITLE_AT - 0.05) * 1000))
    graph.append("[sfx]aformat=channel_layouts=stereo,volume=-4dB[fx];[mu][ring][boom][fx]amix=inputs=4:normalize=0:duration=first,loudnorm=I=-14:TP=-1.5:LRA=11,aresample=48000,atrim=0:%s,afade=t=out:st=%s:d=0.6[aout]" % (LENGTH, LENGTH - 0.6))
    cmd += ["-filter_complex", ";".join(graph), "-map", "[vout]", "-map", "[aout]", "-t", str(LENGTH),
            "-c:v", "libx264", "-preset", "medium", "-crf", "17", "-maxrate", "25M", "-bufsize", "50M", "-r", str(FPS),
            "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", a.out]
    run(cmd)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("godot"); ap.add_argument("out")
    ap.add_argument("--lang", default="en", choices=["en", "de"])
    ap.add_argument("--shots", action="store_true", help="take the screenshots, out is a folder")
    ap.add_argument("--small", action="store_true", help="960x540, for a quick look")
    ap.add_argument("--keep", default="", help="folder for the filmed scenes")
    ap.add_argument("--only", default="", help="scenes to film again; 'none' only cuts")
    a = ap.parse_args()
    a.godot = os.path.abspath(a.godot)
    work = os.path.abspath(a.keep) if a.keep else tempfile.mkdtemp(prefix="trailer_")
    os.makedirs(work, exist_ok=True)
    todo = a.only.split(",") if a.only else None
    if a.shots:
        os.makedirs(a.out, exist_ok=True)
        project = copy_project(a, work)
        with ThreadPoolExecutor(os.cpu_count()) as ex:
            list(ex.map(lambda s: shoot(s, a, work, project), [s for s in SHOTS if not todo or s[0] in todo]))
        return
    assert abs(sum(s for _, s in CUTS) - LENGTH) < 0.01
    scenes = [s for s, _ in CUTS if not todo or s in todo]
    if scenes:
        project = copy_project(a, work)
        with ThreadPoolExecutor(os.cpu_count()) as ex:
            list(ex.map(lambda s: film(s, a, work, project), scenes))
    cut(a, work)
    print("done:", a.out)


main()
