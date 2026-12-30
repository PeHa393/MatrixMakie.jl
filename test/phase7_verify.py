"""Check the final run against the immediately preceding baseline and its actual exports."""
from collections import defaultdict
import csv
from pathlib import Path
import re
from statistics import median
from xml.etree import ElementTree
import pymupdf

plan = Path(__file__).resolve().parents[1] / "notebooks/plan"
figures = plan / "figure"

def log(label, prefix="phase7"):
    file = max(plan.glob(f"{prefix}-{label}-????????-??????-???.txt"))
    content = file.read_text(encoding="utf-8-sig")
    assert content.strip().endswith("exit 0"), file
    print(file.name, "exit 0")
    return content

def groups(label, prefix="phase7"):
    rows = re.findall(r"^(.+?)\s+\|\s+(\d+)\s+\2\s+\d+\.", log(label, prefix), re.M)
    print(label, len(rows), sum(int(n) for _, n in rows))
    return rows

def runs():
    base = groups("baseline")
    final = groups("bounds")
    assert final == groups("pkg")
    assert len(base)==99 and len(final)==104
    # Two additional assertions for each of the two axis aspects in 5.3c.
    expected = [(name, str(int(n)+4) if name.startswith("5.3c ") else n) for name,n in base]
    assert final[:len(base)] == expected
    assert [int(n) for _,n in final[len(base):]] == [4312,78,152,27,24]
    print("5.3c", [row for row in expected if row[0].startswith("5.3c ")])
    print("new", final[len(base):])
    for k, count in zip(("5","6","6s"), (7,5,6)):
        before = groups("before"+k)
        assert len(before)==count and before == groups("phase"+k+"_gl")
    for label in ("phase6s_probe","small","large","visibleMargins","visible5","visible6","pathsGL","viewport","sparse"):
        assert log(label)
    cairo = sorted({p.stem.split("-")[1] for p in plan.glob("phase7-phase*-*.txt")
                    if not p.stem.split("-")[1].endswith(("_gl","_probe"))})
    assert len(cairo)==22, cairo
    for name in cairo:
        assert f"examples/{name}.jl" in log(name)
    for label in ("perf","calibration","controls","vectors"):
        log(label)

def exports():
    # save4 reuses a prior filename only for byte-identical output.
    history = "\n".join(f.read_text(encoding="utf-8-sig") for f in plan.glob("phase6s-*.txt"))
    vectors = log("vectors")
    names = set()
    for mask in ("phase7-phase*.txt","phase7-pathsGL-*.txt","phase7-visible*.txt"):
        for file in plan.glob(mask):
            names.update(re.findall(r"figure[\\/](phase[\w.-]+\.(?:png|svg|pdf))",
                                    file.read_text(encoding="utf-8-sig")))
    for name in sorted(names):
        assert (figures/name).stat().st_size>0
        if re.search(r"-\d{10,}\.pdf$", name):
            assert name+" drawings unchanged" in vectors, name
        if re.search(r"-\d{10,}\.(png|svg)$", name):
            assert name in history, name
            if name.startswith(("phase6-b2-","phase6-c2-")):
                ref = name.rsplit("-",1)[0].replace("phase6-","phase6s-")+".png"
                assert (figures/name).read_bytes()==(figures/ref).read_bytes()
        print("verified",name)
    assert names

def curves(prefix="phase7"):
    paths = re.findall(r"(phase7-arc-pan[^\\/ ]+\.(?:pdf|svg)|phase7-arc-pan\.(?:pdf|svg)) bytes=",log("small", prefix))
    assert len(paths)==4, paths
    svg, pdf = [], []
    for name in paths:
        print(name)
        if name.endswith(".svg"):
            root = ElementTree.parse(figures/name)
            assert not root.findall(".//{*}image")
            svg.append([p.attrib for p in root.findall(".//{*}path")
                        if p.get("stroke-width")=="9" and " C " in p.get("d","")])
        else:
            with pymupdf.open(figures/name) as doc:
                assert not doc[0].get_images()
                pdf.append([d for d in doc[0].get_drawings()
                            if d["width"]==6.75 and any(i[0]=="c" for i in d["items"])])
    for a,b in (svg,pdf):
        assert len(a)==1 and a==b
    for name in ("gap","stroke","arc-pan","overlap"):
        for suffix in ("","-cairo"):
            assert (figures/f"phase7-{name}{suffix}.png").read_bytes()==(figures/f"phase7-{name}-full{suffix}.png").read_bytes()

def costs(label, prefix="phase7"):
    files = re.findall(r"phase7-e8-(?:segments-)?\d+\.csv",log(label, prefix))
    for file in files:
        print(file)
        samples = defaultdict(list)
        with (plan/file).open() as f:
            for row in csv.DictReader(f):
                key = (int(row["k"]),row.get("frame"),row.get("op",row.get("segment")))
                assert float(row["ms"])>=0 and int(row["bytes"])>=0
                if "picks" in row:
                    assert row["marks"]==row["picks"]==row["commands"]
                    assert int(row["plots"])==1
                    assert int(row["stat_slots"])==int(row["nnz"])*int(row["preparations"])
                    assert int(row["encodes"])+int(row["reuse"])==int(row["selected"])
                samples[key].append(row)
        for key,rows in samples.items():
            assert [int(r["rep"]) for r in rows]==([0] if key[2]=="display" else list(range(8)))
            warm = rows[1:] or rows
            print(*key,"median_ms",median(float(r["ms"]) for r in warm),
                  "median_bytes",median(int(r["bytes"]) for r in warm))
        assert len(samples)==(31 if "segments" in file else 26), len(samples)
    return files

if __name__=="__main__":
    runs()
    exports()
    curves()
    assert len(costs("perf"))==1 and len(costs("calibration"))==2
    assert len(costs("segments"))==1
    print("Phase 7 verification complete")
