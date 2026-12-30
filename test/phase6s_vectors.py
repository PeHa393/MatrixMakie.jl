"""Independent read-only checks of the exported SVG, PDF and PNG files."""
from pathlib import Path
from xml.etree import ElementTree
import re
import pymupdf
import numpy as np
from PIL import Image

figures = Path(__file__).resolve().parents[1] / "notebooks/plan/figure"

def paths(name):
    root = ElementTree.parse(figures / f"phase6s-{name}.svg")
    assert not root.findall(".//{*}image")
    return [p.attrib for p in root.findall(".//{*}path") if "d" in p.attrib]

def check_curves(name, fills, strokes, width=None):
    svg = [p for p in paths(name) if " C " in p["d"]]
    sf = [p for p in svg if p.get("fill","none") != "none"]
    ss = [p for p in svg if p.get("stroke-width") and (not width or float(p["stroke-width"])==width)]
    with pymupdf.open(figures / f"phase6s-{name}.pdf") as doc:
        page = doc[0]
        assert not page.get_images()
        curves = [d for d in page.get_drawings() if any(i[0]=="c" for i in d["items"])]
        pf = [d for d in curves if d["fill"]]
        ps = [d for d in curves if d["color"] and (not width or abs(d["width"]-0.75*width)<0.001)]
        print(name,"curved fill/stroke SVG",len(sf),len(ss),"PDF",len(pf),len(ps),"images 0")
        if fills is not None:
            assert len(sf)==len(pf)==fills
        assert len(ss)==len(ps)==strokes
        if name.startswith("b1"):
            assert sum("21.176471%" in p["fill"] for p in sf)==61
            w,h=(58,60) if name=="b1" else (84,44)
            for k,d in enumerate(pf):
                x,y=d["items"][0][1]
                col,row=divmod(k,11)
                assert abs(x-0.75*(79+w*(col+0.5)))<0.01
                assert abs(y-0.75*(143+h*(row+0.5)-(0.4*min(w,h) if row==col else 0)))<0.01
        if name.startswith("b7"):
            assert all(" Z" not in p["d"] for p in ss)
            assert all(abs(d["rect"].width-36)<0.01 for d in ps[:121])
            legend_width=36 if name.endswith("60") else 24
            assert all(abs(d["rect"].width-legend_width)<0.01 for d in ps[121:])

for name in ("b1","b1-wide"):
    check_curves(name,121,0)
for name in ("b7","b7-legend60"):
    check_curves(name,None,126,1.5)
check_curves("fill",2,0)
check_curves("arc",0,1,1.5)
check_curves("path-override",0,2)
check_curves("polygon-vs-arc",0,1)
polygon, circle = paths("polygon-vs-arc")
assert polygon["d"].count(" L ")+polygon["d"].count(" Z")==16
assert " C " not in polygon["d"] and " C " in circle["d"]
assert " Z" not in paths("arc")[0]["d"]
for frame in ("before","updated"):
    check_curves(f"roundtrip-{frame}",3,3)
check_curves("cross-cell",0,1,9)
check_curves("overlap",1,1,9)

# Cairo records the creation time. Check the actual drawing objects in later files.
for file in figures.glob("phase6s-*-[0-9]*.pdf"):
    original=file.with_name(file.name.rsplit("-",1)[0]+".pdf")
    with pymupdf.open(file) as new, pymupdf.open(original) as old:
        assert not new[0].get_images()
        assert new[0].get_drawings()==old[0].get_drawings()
        print(file.name,"drawings unchanged")

for name in ("b2","c2-wide","c2-tall"):
    a,b = [np.array(Image.open(figures/f"{tag}-{name}.png").convert("RGB"),dtype=int)
           for tag in ("phase6","phase6s")]
    delta=np.max(abs(a-b),axis=2)
    y,x=np.nonzero(delta)
    bars=[p for p in paths(name) if p.get("fill","").startswith(("rgb(21.176471%","rgb(80.392158%"))]
    assert len(bars)==121
    edge=np.zeros(x.shape,dtype=bool)
    for bar in bars:
        pts=np.array(re.findall(r"[\d.]+",bar["d"]),float).reshape(-1,2)*2
        (l,t),(r,b)=pts.min(0),pts.max(0)
        dx,dy=np.minimum(x+0.5-l,r-x-0.5),np.minimum(y+0.5-t,b-y-0.5)
        edge|=(abs(np.minimum(dx,dy))<=1)
    print(name,"rectangles",len(bars),"changed",x.size,"of",delta.size,"max channel",delta.max(),
          "away from edges",(~edge).sum())
    assert edge.all() and delta.max() <= 8
