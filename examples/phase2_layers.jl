using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
using CairoMakie, MatrixMakie
import Makie

A = [1 2 3; 4 5 6]
P = fill(0.50, size(A))
P[2, 3] = 0.01
D = MatrixData((value=A, p=P); colweights=[2, 2, 1])
L = MatrixLayout(D; rowperm=[2, 1], colperm=[3, 1, 2])
dots = (size=c -> c.value / 8, color=:steelblue)
fig, ax, base = matrixplot(D; layout=L, glyph=Bubble(), encode=dots,
    figure=(size=(660, 456), figure_padding=24),
    axis=(titlealign=:left, titlecolor="#142F49", titlesize=22,
          subtitlecolor="#475C70", subtitlesize=14, titlegap=16,
          xaxisposition=:top, xticklabelsize=13, yticklabelsize=13,
          xticksvisible=false, yticksvisible=false, xgridvisible=false, ygridvisible=false,
          backgroundcolor="#F3F7FA"))
hidespines!(ax)

function guides!(ax, layout)
    ax.xticks = (layout.x.centers, "Column " .* string.(layout.x.perm))
    ax.yticks = (reverse(layout.y.centers), "Row " .* string.(reverse(layout.y.perm)))
    return (vlines!(ax, layout.x.hi[1:end-1]; color=:white, linewidth=2),
            hlines!(ax, layout.y.lo[1:end-1]; color=:white, linewidth=2))
end

out = mkpath(joinpath(@__DIR__, "..", "notebooks", "plan", "figure"))
function snapshot(name)
    png = repr(MIME"image/png"(), fig)
    path = joinpath(out, "phase2-$name.png")
    if isfile(path) && read(path) != png
        path = joinpath(out, "phase2-$name-$(time_ns()).png")
    end
    isfile(path) || write(path, png)
    println(normpath(path))
    return png
end

guides = guides!(ax, L)
stars = matrixplot!(base; glyph=Marker(:star5), mask=c -> c.data.p < 0.05,
                    encode=(size=0.32cs, color=:black))
ax.title = "Shared matrix layers"
ax.subtitle = "Blue circles show A    ·    A star marks p < 0.05"
@assert cellcenter(stars, 2, 3; index=:original) == Point2d(0.5, 1.5)
initial = snapshot("01-star")
Poff = copy(P)
Poff[2, 3] = 0.05
updatedata!(base; p=Poff)
@assert initial != snapshot("02-threshold")
Peq = copy(Poff)
updatedata!(stars; p=Peq)
Peq[2, 3] = 0.01
notifydata!(base, :p)
@assert initial == repr(MIME"image/png"(), fig)

control = lines!(ax, [0.1, 0.3], [0.1, 0.1]; color=:gray, linewidth=2)
N = [0 0 4; 0 0 0]
aux = matrixplot!(stars, N; glyph=Bubble(), mask=c -> c.value > 0,
                  encode=(size=c -> c.value / 8, color=:darkorange))
delete!(ax, base)
updatedata!(stars; p=Poff)
updatedata!(stars; p=P)
again = matrixplot!(stars; glyph=Bubble(), mask=c -> c.j == 1, encode=dots)
ax.title = "After removing the base layer"
ax.subtitle = "Blue · A in column 1       Orange · positive N       Star · p < 0.05"
previous = snapshot("03-after-delete")

aux.visible = false
A3 = [3 2; 4 1; 5 6]
P3 = fill(0.50, size(A3))
P3[1, 2] = 0.01
N3 = [0 0; 0 2; 0 5]
D3 = MatrixData((value=A3, p=P3); rowweights=[1, 2, 1], colweights=[1, 2])
L3 = MatrixLayout(D3; rowperm=[3, 1, 2], colperm=[2, 1])
rejected = try
    updatedata!(stars => D3; layout=L3)
    false
catch err
    err isa Union{ArgumentError, DimensionMismatch} || rethrow()
    true
end
@assert rejected && matrixlayout(stars) === L
aux.visible = true
@assert previous == snapshot("04-rejected")

aux.visible = false
updatedata!(stars => D3, aux => N3; layout=L3)
aux.visible = true
@assert matrixlayout(again) === matrixlayout(aux) === L3
@assert cellcenter(stars, 1, 2; index=:original) == Point2d(1, 2.5)
foreach(line -> delete!(ax, line), guides)
guides!(ax, L3)
ax.title = "Both matrices resized together"
Makie.resize!(fig, 580, 660)
snapshot("05-resized")
