#!/usr/bin/env python3
"""Checks locale/*.po against the German texts in the code.

Fails when
  - a text on the screen has no translation (or only an empty one),
  - a translation is left over from a text that no longer exists,
  - the placeholders (%d, %s, ...) differ,
  - a translation is itself the key of another text (it would be translated
    twice, see scripts/core/lang.gd).

Which strings are texts is guessed: every literal in data/ and scripts/ with a
capital letter, a space or an umlaut in it. Literals that are something else,
or the same in every language, are listed in NOT_TEXT below.

  tests/check_translations.py            check
  tests/check_translations.py --missing  print the missing ones as .po entries
"""
import glob
import os
import re
import sys

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"')
## Whole lines that never hold a text for the player.
SKIP_LINE = re.compile(r"push_warning|push_error|_steam\.|print\(|preload\(|get_environment|has_feature|get_node|\.name = |eval\(|^\s*(const \w+ := )?\"(res|user|https?|wss?)://")
## Placeholders with nothing around them, ids, symbols, single letters.
NO_WORDS = re.compile(r"%[-+.\d]*[a-z%]|\\.|[^A-Za-zÄÖÜäöüß]")
NOT_TEXT = set("""
ABCDEFGHIJ
KLMNOPQRST
UVWXYZ
Jupiter
Galileo
x-box 360 pad
SAVE1.
LB
RB
LS
iceServers
maxRetransmits
%d ms
VERSUS
LT
RT
RS
ZL
ZR
View
Menu
Share
Options
steam deck
wireless controller
Bleach
Dragon Ball
Naruto
One Piece
Slash
Back Slash
Finisher
Jab
Cross
Hook
Uppercut
Shift
Tab
Esc
Enter
Deutsch
English
Español
Português
简体中文
pt_BR
zh_CN
Origin: 
Music
SFX
Master
VERSION
Build %d
Version %s (%s) · %s
+%d %% HP
+HP
+%d XP
  (Esc)
%s · LV %d
%s  ·  LV %d
Lv %d
HP %d
%d HITS
  [Tab]
SSJ
SSJ2
SSJ3
BLUE
  (Esc)
© 2014 Godot Engine contributors
© 2007–2014 Juan Linietsky, Ariel Manzur
WelvynZPorterSamples, freesound.org (CC0)
MakeHuman (CC0)
Poly Haven (CC0)
ambientCG (CC0)
CMU Graphics Lab Motion Capture Database, mocap.cs.cmu.edu
DejaVu Fonts
Noto Sans SC, SIL Open Font License 1.1
Meldung: 
GenericDevice
Stage %d
Level %d
Menü 
%d Gruppen besiegt
Boss 
Evolution 
Steam
""".strip("\n").split("\n"))


def unescape(s):
    return s.replace('\\"', '"').replace("\\n", "\n").replace("\\t", "\t").replace("\\\\", "\\")


## Achievement ids (STAGE_1).
ID = re.compile(r"[A-Z]+(_[A-Z0-9]+)+")


def is_text(s):
    if s in NOT_TEXT or "://" in s or ID.fullmatch(s):
        return False
    words = NO_WORDS.sub(" ", s).split()
    if not any(len(w) > 1 for w in words):
        return False
    return bool(re.search(r"[A-ZÄÖÜäöüß ]", s))


def texts():
    """German text -> where it is."""
    out = {}
    for path in sorted(glob.glob("data/*.gd") + glob.glob("scripts/**/*.gd", recursive=True)):
        source = open(path, encoding="utf-8").read()
        # JavaScript and other multi-line strings.
        source = re.sub(r'""".*?"""', lambda m: "\n" * m.group(0).count("\n"), source, flags=re.S)
        for number, line in enumerate(source.split("\n"), 1):
            if line.lstrip().startswith("#") or SKIP_LINE.search(line):
                continue
            pos = 0
            while True:
                m = LITERAL.search(line, pos)
                if not m or "#" in line[pos:m.start()]:
                    break
                pos = m.end()
                text = unescape(m.group(1))
                if is_text(text) or line[:m.start()].endswith("Lang.t("):
                    out.setdefault(text, "%s:%d" % (path, number))
    return out


def read_po(path):
    entries, key, value, field = {}, None, None, None
    for line in open(path, encoding="utf-8").read().split("\n") + ["msgid \"\""]:
        if line.startswith("msgid "):
            if key:
                if key in entries:
                    sys.exit("%s: twice: %s" % (path, key))
                entries[key] = value
            key, value, field, line = "", "", "id", line[6:]
        elif line.startswith("msgstr "):
            field, line = "str", line[7:]
        elif not line.startswith('"'):
            continue
        part = unescape(line.strip()[1:-1])
        if field == "id":
            key += part
        else:
            value += part
    return entries


def escape(s):
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def main():
    found = texts()
    failed = False
    for path in sorted(glob.glob("locale/*.po")):
        po = read_po(path)
        problems = []
        for text, where in found.items():
            if not po.get(text):
                if "--missing" in sys.argv:
                    print('#: %s\nmsgid "%s"\nmsgstr ""\n' % (where, escape(text)))
                problems.append("%s: no translation: %s" % (where, text))
        for key, value in po.items():
            marks = [re.findall(r"%[-+.\d]*[a-z%]", s) for s in (key, value)]
            if key not in found:
                problems.append("%s: not in the code any more: %s" % (path, key))
            elif value and marks[0] != marks[1]:
                problems.append("%s: placeholders differ: %s" % (path, key))
            elif value != key and po.get(value, value) != value:
                problems.append("%s: would be translated twice: %s -> %s -> %s" % (path, key, value, po[value]))
        if "--missing" in sys.argv:
            continue
        print("%s: %d texts, %d problems" % (path, len(po), len(problems)))
        for p in problems:
            print("  " + p)
        failed = failed or bool(problems)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
