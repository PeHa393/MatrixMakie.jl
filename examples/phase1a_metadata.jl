using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
using CairoMakie, MatrixMakie
import Makie

A = reshape(1:12, 3, 4)
rows = (name=["甲","乙","丙"], group=[:B,:A,:A], importance=[1,2,1], area=[2,1,3])
cols = (name=["a","b","c","d"], group=[:Y,:X,:Y,:X])
D = MatrixData((value=A, group=reshape(101:112,3,4), rowdata=fill(7,3,4));
    rowdata=rows, coldata=cols, rownames=:name, colnames=:name,
    rowweights=:importance, colweights=[1.5,1,0.5,2])
L = MatrixLayout(D; rowperm=[3,1,2], colperm=[2,4,1,3])
fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), matrixticks=false,
    encode=(size=0.75, color=c -> c.colname == "a" ? :teal : :steelblue),
    figure=(size=(660,560), figure_padding=24),
    axis=(titlealign=:left, titlecolor="#142F49", titlesize=22, titlegap=16,
          subtitlecolor="#475C70", subtitlesize=15, backgroundcolor="#F3F7FA"))
hidedecorations!(ax)
hidespines!(ax)
vlines!(ax, L.x.hi[1:end-1]; color=:white, linewidth=2)
edges = Observable(L.y.lo[1:end-1])
hlines!(ax, edges; color=:white, linewidth=2)

stars = matrixplot!(p; glyph=Marker(:star5),
    mask=c -> c.rowdata.group === :A && c.coldata.group === :Y,
    encode=(size=0.32cs, color=:black))
N = zeros(Int, 3, 4)
N[3,2] = 1
q = matrixplot!(stars, N; glyph=Bubble(), mask=c -> c.value > 0,
    encode=(size=0.32, color=c -> c.rowdata.group === :A ? :darkorange : :purple))

out = mkpath(joinpath(@__DIR__, "..", "notebooks", "plan", "figure"))
function snapshot(name, title, subtitle, heights)
    layout = matrixlayout(q)
    @assert matrixlayout(p) === matrixlayout(stars) === layout
    @assert layout.y.widths == heights && layout.x.widths == [1,2,1.5,0.5]
    edges[] = layout.y.lo[1:end-1]
    ax.title = title
    ax.subtitle = subtitle
    png = repr(MIME"image/png"(), fig)
    path = joinpath(out, "phase1a-$name.png")
    if isfile(path) && read(path) != png
        path = joinpath(out, "phase1a-$name-$(time_ns()).png")
    end
    isfile(path) || write(path, png)
    println(normpath(path))
    return png
end

snapshot("01-initial", "Row height by importance",
         "Teal marks column a    ·    Stars mark rows in A and columns in Y", [1,1,2])
updatemeta!(q; rowdata=(group=[:A,:B,:B],), rowweights=:area)
snapshot("02-area", "Row height by area",
         "Two stars remain    ·    The dot turns purple as its row moves to B", [3,2,1])
updatemeta!(stars; rowdata=(importance=[9,8,7],))
updatemeta!(p; coldata=(name=["A","B","C","D"],))
v = copy(rows.area)
updatemeta!(q; rowdata=(area=v,))
v[3] = 4
notifymeta!(stars; rowdata=(:area,))
snapshot("03-notified", "Area updated in place",
         "The top row grows    ·    Uppercase labels remove the teal highlight", [4,2,1])

before = Makie.colorbuffer(fig)
layout = matrixlayout(p)
limits = ax.finallimits[]
rejected = try
    updatemeta!(q; coldata=(name=["A","B","C"],))
    false
catch err
    err isa DimensionMismatch || rethrow()
    true
end
@assert rejected && before == Makie.colorbuffer(fig) && ax.finallimits[] == limits
@assert all(layer -> matrixlayout(layer) === layout, (p, stars, q))
@assert cellcenter(stars, 1, 3) == Point2d(3.75,5)
