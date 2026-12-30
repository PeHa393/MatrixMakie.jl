"""Compare the D12 final batch with the archived phase 7 run, using actual output paths."""
from collections import Counter
import re

from phase7_verify import costs, curves, figures, groups, log, plan

FINAL = "d12f"


def check_tests():
    baseline = groups("bounds")
    current = groups("bounds", FINAL)
    assert current == groups("pkg", FINAL)
    assert [g for g in current if not g[0].startswith("D12 ")] == baseline
    assert [g for g in current if g[0].startswith("D12 ")] == [
        ("D12 Uniform and varying marker strokes", "5"), ("D12 Public API and README", "59")]
    for suite in ("phase5_gl", "phase6_gl", "phase6s_gl", "phase6s_probe", "small", "d4"):
        old = groups("large" if suite == "d4" else suite)
        assert old and old == groups(suite, FINAL)
    assert groups("phase7_probe", FINAL) == groups("q18")


def files(text):
    return re.findall(r"figure[\\/](phase[\w.-]+\.(?:png|svg|pdf))", text)


def check_images():
    vector_log = log("vectors", FINAL)
    examples = plan.parents[1] / "examples"
    entrypoints = {f.stem for f in examples.glob("*.jl") if "Pkg.activate" in f.read_text(encoding="utf-8")}
    assert len(entrypoints) == 27
    aliases = {"phase5_interaction": "visible5", "phase6_interaction": "visible6"}
    baseline = {"phase7_sparse": "sparse", "phase7_viewport": "viewport", "d4": "large"}
    counts = Counter()
    for key in sorted((entrypoints - {"phase7_performance"}) |
                      {"phase5_gl","phase6_gl","phase6s_gl","small","d4","visibleMargins","pathsGL"}):
        label = aliases.get(key, key)
        text = log(label, FINAL)
        if key in entrypoints:
            assert f"examples/{key}.jl" in text
        old = files(log(baseline.get(label, label)))
        new = files(text)
        assert len(new) == len(old), label
        for name, ref in zip(new, old):
            file = figures/name
            assert file.stat().st_size > 0
            if file.suffix == ".pdf":
                assert re.sub(r"-\d+\.pdf$", ".pdf", name) == re.sub(r"-\d+\.pdf$", ".pdf", ref)
                if name.startswith("phase6s-") and re.search(r"-\d+\.pdf$", name):
                    assert name+" drawings unchanged" in vector_log
            else:
                assert file.read_bytes() == (figures/ref).read_bytes(), name
            counts[file.suffix] += 1
            print("verified", name)
    curves(FINAL)
    print("Image references including repeated frames", dict(counts))


if __name__ == "__main__":
    check_tests()
    check_images()
    assert "examples/phase7_performance.jl" in log("perf", FINAL)
    for label in ("perf", "measure", "work"):
        assert len(costs(label, FINAL)) == 1
    assert groups("window", FINAL) == [("7.4 E8 window only", "24")]
    print("D12 verification complete")
