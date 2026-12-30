"""Read one explicit gallery export. All geometry below is measured in PDF points."""
from collections import Counter
from math import sin, cos, pi, dist
from pathlib import Path
import re
import sys
from xml.etree import ElementTree

import pymupdf
from PIL import Image

root = Path(sys.argv[1])
unit = 0.75
src = (Path(__file__).parents[1] / "examples/correlation.jl").read_text(encoding="utf-8")
R = [[float(x) for x in row.split()] for row in src.split("R = [")[1].split("]")[0].strip().splitlines()]
values = [-1, -.85, -.5, -.25, 0, .25, .5, .85, 1]
red, blue, zero, gray, arc = (205,38,38), (54,100,139), (127,)*3, (115,)*3, (166,)*3
colors = {red, blue, zero, gray, arc}


def rgb(d):
    return tuple(round(c * 255) for c in (d["fill"] or d["color"]))


def shape(d):
    return (rgb(d), round((d["width"] or 0)/unit, 2), any(i[0] == "c" for i in d["items"]),
            bool(d["dashes"] and d["dashes"] != "[] 0"))


def close(a, b):
    assert dist(a, b) < .01, (a, b)


def read(name, size):
    file = root / ("glyphs-" + name)
    with Image.open(file.with_suffix(".png")) as img:
        assert all(abs(n-1.5*s) <= 1 for n,s in zip(img.size,size))
    svg = ElementTree.parse(file.with_suffix(".svg"))
    assert not svg.findall(".//{*}image")
    objects = Counter()
    for e in svg.findall(".//{*}path"):
        attr = e.attrib
        color = attr.get("stroke", attr.get("fill",""))
        c = tuple(round(float(x)*255/100) for x in re.findall(r"([\d.]+)%", color))
        if c not in colors:
            continue
        w = float(attr.get("stroke-width",0))
        curve = " C " in attr["d"]
        dash = "stroke-dasharray" in attr
        if dash:
            assert attr["stroke-dasharray"] == "3 3" and w == 1 and c == gray
        if w == 1.5:
            assert curve and " Z" not in attr["d"]
        objects[c,w,curve,dash] += 1
    with pymupdf.open(file.with_suffix(".pdf")) as doc:
        page = doc[0]
        assert not page.get_images() and not page.get_image_info()
        close((page.rect.width,page.rect.height), tuple(round(n*unit) for n in size))
        raw = page.get_drawings()
        close((raw[0]["rect"].width,raw[0]["rect"].height), tuple(n*unit for n in size))
    glyphs = [d for d in raw if rgb(d) in colors]
    assert Counter(map(shape,glyphs)) == objects, (name,Counter(map(shape,glyphs))-objects, objects-Counter(map(shape,glyphs)))
    grid = [d for d in raw if d["type"]=="s" and d["width"] < .7]
    xs,ys = [sorted({item[k] for d in grid for i in d["items"] for item in i[1:]}) for k in (0,1)]
    print(name, "SVG/PDF",len(glyphs),"editable objects,",sum(n for k,n in objects.items() if k[3]),"dashed, images 0")
    return raw,glyphs,xs,ys


def check(name, rows, size, chart, legend=0):
    raw,glyphs,xs,ys = read(name,size)
    assert (len(xs),len(ys)) == (len(rows[0])+1,len(rows)+1), (xs,ys)
    area = (xs[-1]-xs[0],ys[-1]-ys[0])
    target = ((741,447) if name.startswith("directions") else (660,660) if legend else
              (924,484) if name.endswith("wide") else (600,360) if name.startswith("c2") else (638,660))
    close(area,tuple(n*unit for n in target))
    # Match by color, width, command type and position, independently of batch order.
    def take(key, start, end):
        for k,d in enumerate(glyphs):
            if shape(d)!=key:
                continue
            first=d["items"][0]
            if first[0]=="re":
                a,b=first[1].tl,first[1].br
            else:
                a,b=first[1],first[-1]
            if dist(a,start)<.01 and dist(b,end)<.01:
                return glyphs.pop(k)
        raise AssertionError((name,key,start,end))

    full=0
    for i,row in enumerate(rows):
        for j,v in enumerate(row):
            w,h=xs[j+1]-xs[j],ys[i+1]-ys[i]
            x,y=xs[j]+w/2,ys[i]+h/2
            s=min(w,h)
            c=red if v<0 else blue if v>0 else zero
            g=chart[i]
            if g=="sector":
                r=.4*s
                ring=take((c,1,True,False),(x+r,y),(x,y-r))
                assert all(i[0]=="c" for i in ring["items"])
                close((ring["rect"].width,ring["rect"].height),(2*r,2*r))
                if abs(v)==1:
                    disk=take((c,0,True,False),(x+r,y),(x,y-r))
                    assert disk["items"]==ring["items"]
                    full+=1
                elif v:
                    wedge=take((c,0,True,False),(x,y),(x,y-r))
                    theta=2*pi*abs(v)
                    close([t for t in wedge["items"] if t[0]=="c"][-1][-1],
                          (x+r*sin(theta),y-r*cos(theta)))
            elif g=="dial":
                r=.4*s
                curve=take((arc,1.5,True,False),(x+r,y),(x,y-r))
                assert not curve["closePath"] and all(i[0]=="c" for i in curve["items"])
                close(curve["items"][-1][-1],(x-r,y))
                t=(1-v)*pi/2
                take((blue,2.5,False,False),(x,y),(x+.34*s*cos(t),y-.34*s*sin(t)))
                take((blue,0,True,False),(x+.045*s,y),(x-.045*s,y))
            else:
                horiz=g.endswith("x")
                dot=g.startswith("stick")
                dashed=dot and not name.endswith("solid")
                half=.215 if dashed else .43
                dx,dy=(0,half*h) if horiz else (half*w,0)
                take((gray,1,False,dashed),(x-dx,y+dy),(x+dx,y-dy))
                tx,ty=(x+.4*w*v,y) if horiz else (x,y-.4*h*v)
                if dot:
                    if v:
                        take((c,2,False,False),(x,y),(tx,ty))
                    take((c,0,True,False),(tx+.07*s,ty),(tx-.07*s,ty))
                elif v:
                    a,b=(0,.3*h) if horiz else (.3*w,0)
                    take((c,0,False,False),(min(x,tx)-a,min(y,ty)-b),(max(x,tx)+a,max(y,ty)+b))
    if "sector" in chart:
        assert full==(11 if len(rows)==11 else 2)
    if legend:
        arcs=[d for d in glyphs if shape(d)==(arc,1.5,True,False)]
        assert len(arcs)==5 and len(glyphs)==15
        for d in arcs:
            close((d["rect"].width,d["rect"].height),(.8*legend*unit,.4*legend*unit))
            assert not d["closePath"]
    else:
        assert not glyphs, len(glyphs)
    return raw


chart=["sector","barx","bary","stickx","sticky","dial"]
normal,control=[check("directions"+suffix,[values]*6,(909,514),chart) for suffix in ("","-solid")]
def signature(d):
    return repr((d["items"],d["fill"],d["color"],d["width"],d["dashes"]))
common=Counter(map(signature,normal)) & Counter(map(signature,control))
assert len(normal)==len(control)==common.total()+18
print("unchanged PDF objects",common.total())
for name,g in (("b1","sector"),("b1-wide","sector"),("b2","bary"),("b3","sticky"),
               ("c2","bary"),("c2-stick","sticky")):
    size=(720,556) if name.startswith("c2") else (1044,680) if name.endswith("wide") else (758,856)
    check(name,R,size,[g]*11)
for side in (40,60):
    check(f"b7-legend{side}",R,(925,860),["dial"]*11,side)
