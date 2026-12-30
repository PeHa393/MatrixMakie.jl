"""Compare saved Julia outputs, including vector renderings, without changing them."""
from collections import Counter
from hashlib import sha256
from pathlib import Path
from xml.etree import ElementTree
import csv
import re

import pymupdf
from PIL import Image

run = Path(__file__).resolve().parent
figures = run.parent / "figure"
root = figures / run.name


def outputs(side):
    folder = root / side
    files = {p.relative_to(folder).as_posix(): p for p in folder.rglob("*") if p.is_file()}
    for category in ("gl", "cost"):
        log = (run / side / (category + ".log")).read_text(encoding="utf-8")
        folder = figures / re.search(r"glyphs-" + category + r"-\d+", log)[0]
        files.update({category + "/" + p.name: p for p in folder.iterdir() if p.is_file()})
    return files


def rgba(path):
    if path.suffix == ".png":
        with Image.open(path) as img:
            return img.size, img.convert("RGBA").tobytes()
    if path.suffix == ".svg":
        ElementTree.parse(path)
    with pymupdf.open(path) as doc:
        assert len(doc) == 1
        px = doc[0].get_pixmap(matrix=pymupdf.Matrix(2, 2), alpha=True)
        return (px.width, px.height), px.samples


before, after = outputs("before"), outputs("after")
assert before.keys() == after.keys(), before.keys() ^ after.keys()
assert Counter(p.split("/")[0] for p in before) == {"docs": 140, "gallery": 30, "m1": 11, "gl": 4, "cost": 16}
total, identical, differences = Counter(), Counter(), []
with (run / "images.csv").open("w", encoding="utf-8", newline="") as out:
    table = csv.writer(out)
    table.writerow(["file", "width", "height", "before_sha256", "after_sha256", "different_pixels"])
    for name in sorted(before):
        a, b = before[name], after[name]
        h1, h2 = (sha256(p.read_bytes()).hexdigest() for p in (a, b))
        size, left = rgba(a)
        size2, right = rgba(b)
        assert size == size2, (name, size, size2)
        count = 0 if left == right else sum(left[i:i+4] != right[i:i+4] for i in range(0,len(left),4))
        table.writerow([name, *size, h1, h2, count])
        group = name.split("/")[0] + a.suffix
        total[group] += 1
        identical[group] += h1 == h2
        if count:
            differences.append((name, count))
for key in total:
    print(key, "files", total[key], "byte_identical", identical[key])
print("files", sum(total.values()), "byte_identical", sum(identical.values()), "pixel_differences", differences)
assert not differences
