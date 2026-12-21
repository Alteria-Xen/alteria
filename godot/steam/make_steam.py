#!/usr/bin/env python3
"""Makes the Steam edition: a copy of the Godot project without the franchise cards.

    python3 steam/make_steam.py OUT_DIR

The project itself is not touched, so the normal build keeps every card. In the copy:
- cards that have original art keep only that art, under their original name and ability names;
- cards with no original version are left out;
- card ids, folders and script names follow the original names too;
- everything steam/edition.json says is applied.
Afterwards the copy is searched for leftovers, and the script fails if it finds any.
"""
import hashlib
import json
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP = {".godot", "export", "steam"}
LITERAL = re.compile(r'"(?:[^"\\\n]|\\.)*"')


def fail(msg):
    sys.exit("make_steam: " + msg)


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def word(term):
    """Matches term as a whole word or phrase."""
    return r"(?<![A-Za-z0-9])" + re.escape(term) + r"(?![A-Za-z0-9])"


def swap(text, terms):
    """Replaces every term in one pass, longest first, so a replacement is never replaced again."""
    if not terms:
        return text
    rx = re.compile("|".join(word(t) for t in sorted(terms, key=len, reverse=True)))
    return rx.sub(lambda m: terms[m.group(0)], text)


def slug(name):
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")


def strip_comments(src):
    """Drops GDScript comments (they talk about the cards by their old names)."""
    out = []
    for line in src.split("\n"):
        quote, i = None, 0
        while i < len(line):
            ch = line[i]
            if quote:
                if ch == "\\":
                    i += 1
                elif ch == quote:
                    quote = None
            elif ch in "\"'":
                quote = ch
            elif ch == "#":
                break
            i += 1
        out.append(line[:i].rstrip())
    return "\n".join(out)


def main():
    if len(sys.argv) != 2:
        fail("give the folder to write to")
    out = Path(sys.argv[1]).resolve()
    if out == ROOT or ROOT.is_relative_to(out):
        fail("the output folder can't contain the project")
    if out.exists() and any(out.iterdir()):
        fail("%s is not empty" % out)

    ed = load(ROOT / "steam/edition.json")
    src = ROOT / "characters"
    order = load(src / "order.json")
    cards = {i: load(src / i / "card.json") for i in order}
    removed = set(ed["remove"])
    kept = [i for i in order if i not in removed]
    for i in kept:
        if not cards[i].get("skins") and i not in ed["new_art"]:
            fail("%s has no original art. Give it alt art, or list it in steam/edition.json under "
                 "new_art (its standard art is original) or remove." % i)

    # names and ids
    uses_alt = {i for i in kept if i not in ed["new_art"]}
    names = {i: ed["names"].get(i) or (cards[i]["skins"][0]["name"] if i in uses_alt else cards[i]["name"]) for i in kept}
    renamed = {cards[i]["name"]: names[i] for i in kept if cards[i]["name"] != names[i]}
    ids = {i: i if cards[i]["name"] == names[i] else slug(names[i]) for i in kept}
    if len(set(ids.values())) != len(ids):
        fail("two cards get the same id")
    base_terms = {**renamed, **ed["shared_terms"]}

    def terms_for(i):
        return {**base_terms, **ed["terms"].get(i, {})}

    def convert_script(text, terms):
        def lit(m):
            s = m.group(0)[1:-1]
            if s in ids:
                return '"%s"' % ids[s]
            s = re.sub(r"(?<=characters/)(\w+)(?=/)", lambda n: ids.get(n.group(1), n.group(1)), s)
            return '"%s"' % swap(s, terms)
        text = strip_comments(text)
        for r in removed:  # lists of ids lose the cards that are gone
            text = re.sub(r'"%s"\s*,\s*|,\s*"%s"(?=\s*\])' % (r, r), "", text)
        text = LITERAL.sub(lit, text)
        for old, new in ed["code_terms"].items():
            text = text.replace(old, new)
        return text

    def ignore(folder, entries):
        return [n for n in entries if Path(folder) == ROOT and n in SKIP or n.endswith(".import")]

    out.mkdir(parents=True, exist_ok=True)
    shutil.copytree(ROOT, out, ignore=ignore, dirs_exist_ok=True)
    shutil.rmtree(out / "characters")

    # cards
    old_art = {}  # content hash -> file, for every picture that must not ship
    for i in order:
        c, folder = cards[i], src / i
        dest = out / "characters" / ids.get(i, i)
        pictures = []
        if i in kept:
            drop = ed["drop_skins"].get(i, [])
            skins = [s for s in c.pop("skins", []) if s["art"] not in drop]
            if i in uses_alt:
                pictures = skins
            else:
                pictures = [{"name": names[i], "art": c["art"]}] + skins
            dest.mkdir(parents=True)
            new_skins = []
            for n, s in enumerate(pictures):
                file = "art.jpg" if n == 0 else "alt%s.jpg" % ("" if n == 1 else n)
                fixed = ed["replace_art"].get(i, {}).get(s["art"])
                shutil.copy(ROOT / "steam" / fixed if fixed else folder / s["art"], dest / file)
                if n:
                    new_skins.append({**s, "art": file})
            c["name"], c["art"] = names[i], "art.jpg"
            c["text"] = swap(c.get("text", ""), terms_for(i))
            note = ed["notes"].get(i) or swap(c.get("note", ""), terms_for(i))
            if note:
                c["note"] = note
            if new_skins:
                c["skins"] = new_skins
            if c.get("forms"):
                c["forms"] = [ids[f] for f in c["forms"] if f in ids]
            (dest / "card.json").write_text(json.dumps(c, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
            for f in folder.iterdir():
                if f.suffix == ".gd":
                    name = f.name
                    for old, new in ed["code_terms"].items():
                        name = name.replace(old, new)
                    (dest / name).write_text(convert_script(f.read_text(encoding="utf-8"), terms_for(i)), encoding="utf-8")
        used = {s["art"] for s in pictures} - set(ed["replace_art"].get(i, {}))
        for f in folder.glob("*.jpg"):
            if f.name not in used:
                old_art[hashlib.sha256(f.read_bytes()).hexdigest()] = "%s/%s" % (i, f.name)
    (out / "characters/order.json").write_text(json.dumps([ids[i] for i in kept]) + "\n", encoding="utf-8")
    shutil.copytree(src / "_shared", out / "characters/_shared", ignore=shutil.ignore_patterns("*.uid"))

    # shared scripts
    for f in list(out.rglob("*.gd")):
        rel = f.relative_to(out)
        if rel.parts[0] in ("engine", "ui", "net") or rel.parts[:2] == ("characters", "_shared"):
            f.write_text(convert_script(f.read_text(encoding="utf-8"), base_terms), encoding="utf-8")
    edition = out / "engine/edition.gd"
    text = edition.read_text(encoding="utf-8")
    if "const STEAM := false" not in text:
        fail("engine/edition.gd has no STEAM switch")
    edition.write_text(text.replace("const STEAM := false", "const STEAM := true"), encoding="utf-8")

    check(out, ed, cards, names, ids, removed, renamed, old_art)
    print("Steam edition written to %s: %s cards, %s pictures (%s left out)" % (
        out, len(kept), len(list((out / "characters").rglob("*.jpg"))), len(old_art)))


def check(out, ed, cards, names, ids, removed, renamed, old_art):
    """Looks for anything from the franchise versions that got through."""
    now = set(names.values())
    words = set(renamed) | {cards[i]["name"].split(":")[0] for i in removed} | set(ed["shared_terms"])
    words |= {t for terms in ed["terms"].values() for t in terms}
    # a word is fine where an original card still uses it, so those are checked per card below
    per_card = {t for terms in ed["terms"].values() for t in terms if any(re.search(word(t), v) for o in ed["terms"].values() for v in o.values())}
    per_card |= {"Requip", "Black Slash", "Heaven's Wheel", "Frenzy Virus", "Thunderclap", "Blink", "Phials", "phials", "phial", "wakes",
                 "Falling asleep", "Fall asleep", "falls asleep", "while asleep"}
    words -= per_card | set(ed["allowed_words"]) | now
    old_ids = ({i for i in ids if ids[i] != i} | removed) - set(ids.values())
    found = []
    for f in out.rglob("*"):
        rel = f.relative_to(out)
        if f.is_dir() or rel.parts[0] in ("tests", "addons") or f.suffix in (".uid", ".ttf", ".txt", ".md", ".cfg"):
            continue
        for part in rel.parts:
            if part in old_ids:
                found.append("%s: old id in the path" % rel)
        if f.suffix in (".jpg", ".png"):
            h = hashlib.sha256(f.read_bytes()).hexdigest()
            if h in old_art:
                found.append("%s: is the old picture %s" % (rel, old_art[h]))
            continue
        text = f.read_text(encoding="utf-8")
        for lit in LITERAL.findall(text):
            s = lit[1:-1]
            if s in old_ids:
                found.append("%s: old id %s" % (rel, lit))
            own = {i for i in ids if rel.parts[:2] == ("characters", ids[i])}
            mine = set(words)
            for i in own:
                mine |= {t for t in ed["terms"].get(i, {}) if not any(re.search(word(t), v) for v in ed["terms"][i].values())}
                mine -= now
            for n in now:
                s = s.replace(n, "")
            for w in mine:
                if re.search(word(w), s):
                    found.append("%s: \"%s\" in %s" % (rel, w, lit[:90]))
    if found:
        fail("franchise leftovers:\n  " + "\n  ".join(sorted(set(found))))


main()
