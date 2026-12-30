using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
using CairoMakie, MatrixMakie
import Makie

A = [1 2 3; 4 5 6]
D = MatrixData(A; colweights=[2, 2, 1])
L = MatrixLayout(D; rowperm=[2, 1], colperm=[3, 1, 2])
@assert Tuple(cellcenter(L, 1, 1)) == (0.5, 1.5)

fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(),
    encode=(size=c -> c.value / 8, color=:steelblue),
    figure=(size=(620, 460), figure_padding=24),
    axis=(aspect=nothing, titlealign=:left, titlecolor="#142F49", titlesize=21,
          subtitlecolor="#475C70", subtitlesize=14, titlegap=16,
          xticks=(L.x.centers, "Column " .* string.(L.x.perm)),
          yticks=(reverse(L.y.centers), "Row " .* string.(reverse(L.y.perm))),
          xaxisposition=:top, xticklabelsize=13, yticklabelsize=13,
          xticksvisible=false, yticksvisible=false, xgridvisible=false, ygridvisible=false,
          backgroundcolor="#F3F7FA"))
hidespines!(ax)
vlines!(ax, L.x.hi[1:end-1]; color=:white, linewidth=2)
hlines!(ax, L.y.lo[1:end-1]; color=:white, linewidth=2)

out = mkpath(joinpath(@__DIR__, "..", "notebooks", "plan", "figure"))
function snapshot(name, title, width, height, data)
    source = data === A ? "A" : "B"
    value = data[2, 3]
    ax.title = title
    ax.subtitle = "$source[2, 3] = $value    ·    Diameter $(100 * value ÷ 8)% of the short side"
    # Adjust for decorations to reproduce the plan's measured Axis size.
    Makie.update_state_before_display!(fig)
    w, h = Makie.widths(ax.scene.viewport[])
    fw, fh = size(fig.scene)
    Makie.resize!(fig, fw + width - w, fh + height - h)
    png = repr(MIME"image/png"(), fig)
    @assert Tuple(Makie.widths(ax.scene.viewport[])) == (width, height)
    path = joinpath(out, "phase1-$name.png")
    if isfile(path) && read(path) != png
        path = joinpath(out, "phase1-$name-$(time_ns()).png")
    end
    isfile(path) || write(path, png)
    println(normpath(path))
end

snapshot("01-initial", "Weighted columns", 500, 320, A)
snapshot("02-resized", "Same data, wider view", 600, 160, A)

A[2, 3] = 2
notifydata!(p)
snapshot("03-notified", "In-place edit", 500, 320, A)

B = copy(A)
updatedata!(p, B)
B[2, 3] = 4
notifydata!(p)
snapshot("04-replaced", "Edit to the replacement matrix", 500, 320, B)
