"""Run from the repository root after docs:build. Read built HTML, leave it untouched."""
import re
from pathlib import Path
from urllib.parse import urljoin, urlsplit, unquote
from bs4 import BeautifulSoup

root = Path("docs/build/1")
guide = "generated/guide/"
old = ["legends", "legends/placement", "legends/colorbars", "legends/channels", "legends/samples"]
new = ["legend_presets", "legend_presets/bubbles", "legend_presets/gallery"]

def load(path):
    return BeautifulSoup((root / path.lstrip("/")).read_text(encoding="utf-8"), "html.parser")

def resolve(path, href):
    target = urlsplit(urljoin("/" + path, href))
    return unquote(target.path).strip("/").removesuffix(".html"), unquote(target.fragment)

def links(node, path, selector="a[href]"):
    return [resolve(path, a["href"])[0] for a in node.select(selector)]

pairs = {}
for locale in ["", "en/"]:
    folder = locale + guide
    api = load(locale + "api.html")
    assert all(api.find(id=re.compile("^MatrixMakie\\." + name + "($|-Tuple)")) for name in
               ("GlyphLegend", "matrixlegend", "matrixplot", "matrixplot!"))
    assert set(folder+x for x in new) <= set(links(api.select_one("main"), locale+"api.html"))
    for name in old + new:
        path = folder + name + ".html"
        doc = load(path)
        body = doc.select_one("main .vp-doc")
        assert body and "@ref" not in body.text and "# hide" not in body.text
        assert "GlyphLegendView(" not in body.text
        assert not re.search(r"colorbar orientation only|只改变颜色条的方向", body.text)
        nav = links(doc, path, ".VPNavBarMenuGroup a[href]")
        assert nav == [folder+x for x in ["axes", "glyphs", "legends", "legend_presets"]], nav
        langs = links(doc, path, ".VPNavBarTranslations a[href]")
        assert ("" if locale else "en/") + guide + name in langs, (path, langs)
        side = links(doc, path, "#VPSidebarNav a[href]")
        index = side.index(folder+name)
        assert [x for x in side if x.startswith(folder+"legend")] == [folder+x for x in old+new]
        pager = links(doc, path, ".prev-next a[href]")
        assert pager == [side[index-1],side[index+1]], (path, pager)
        refs = links(body, path)
        if name == new[0]:
            assert all(folder+x in refs for x in old[1:] + new[1:])
        if name in old:
            assert any(folder+x in refs for x in new)
        imgs = body.select("img")
        assert imgs
        if name in new:
            assert len(body.select("figure.legend-detail[tabindex='0'] img")) == new.index(name)
        for img in imgs:
            assert img.get("alt","").strip()
            src = img["src"]
            if not src.startswith("data:"):
                filename = unquote(urlsplit(urljoin("/"+path, src)).path).lstrip("/")
                assert (root/filename).stat().st_size > 0, (path,filename)
        signature = [img["src"] for img in imgs], [block.get_text() for block in body.select("pre code")]
        alts = [img["alt"] for img in imgs]
        if not locale:
            pairs[name] = signature, alts
        else:
            assert pairs[name][0] == signature, path
            assert all(a != b for a,b in zip(pairs[name][1],alts))
        anchors = []
        for link in body.select("a[href]"):
            dest, anchor = resolve(path, link["href"])
            if dest.endswith("api"):
                assert dest == locale+"api" and api.find(id=anchor), (path, dest, anchor)
                anchors.append(anchor.split("-Tuple")[0])
            elif dest.startswith(locale+"generated/"):
                assert (root/(dest+".html")).is_file(), dest
        if name in new:
            assert "MatrixMakie.matrixlegend" in anchors
        print(path, "OK", len(imgs), "images", len(anchors), "API refs", "pager", *pager)
print("PASS bilingual links, translated alts, matching image paths and code, navigation and anchors")
