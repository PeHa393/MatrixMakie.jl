using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
using CairoMakie, MatrixMakie
import Makie
include("correlation.jl")

out = mkpath(joinpath(@__DIR__, "..", "notebooks", "plan", "figure"))
function snapshot(fig, name)
    png = repr(MIME"image/png"(), fig)
    path = joinpath(out, "phase3-$name.png")
    if isfile(path) && read(path) != png
        path = joinpath(out, "phase3-$name-$(time_ns()).png")
    end
    isfile(path) || write(path, png)
    println(normpath(path))
end

panel = (titlealign=:left, titlecolor="#142F49", titlesize=22, titlegap=16,
         subtitlecolor="#475C70", subtitlesize=15, backgroundcolor="#F3F7FA",
         xgridvisible=false, ygridvisible=false, xticksvisible=false, yticksvisible=false,
         xaxisposition=:top, xticklabelsize=15, yticklabelsize=15)

# A mask changes which cells are drawn. Updating the data also changes the color scale.
A = [1 2 3; 4 5 6]
D = MatrixData(A; colweights=[2, 2, 1])
L = MatrixLayout(D; rowperm=[2, 1], colperm=[3, 1, 2])
fig, ax, p = matrixplot(D; layout=L, colormap=:viridis, axis=panel,
                        figure=(size=(690, 390), figure_padding=26))
hidespines!(ax)
matrixlegend(fig[1, 2], p; source=:value)
ax.title = "Weighted columns"
ax.subtitle = "All six values are visible. Column 3 is half as wide as the others."
snapshot(fig, "01-full")

Makie.update!(p; mask=c -> c.value != 6)
ax.title = "Maximum hidden"
ax.subtitle = "The other five colors stay the same. The scale still reaches 6."
snapshot(fig, "02-masked")

Makie.update!(p; mask=c -> false)
ax.title = "All cells hidden"
ax.subtitle = "The row and column labels and the full color scale remain visible."
@assert cellcenter(p, 1, 1) == Point2d(0.5, 1.5)
snapshot(fig, "03-empty")

Makie.update!(p; mask=nothing)
B = copy(A)
updatedata!(p, B)
B[2, 3] = 11
notifydata!(p, :value)
ax.title = "Maximum increased from 6 to 11"
ax.subtitle = "The value 5 now lies 40% of the way up the scale, down from 80%."
snapshot(fig, "04-updated")
Makie.update!(p; colormap=:plasma)
Makie.colorbuffer(fig)

# A replacement color does not change the numeric range.
with_missing = [1.0 2.0 missing; 2.0 3.0 1.0]
pair = Figure(size=(940, 335), figure_padding=26)
for (col, title, replacement) in ((1, "Skip missing values", nothing),
                                  (3, "Show missing values in gray", :gray85))
    a = Axis(pair[1, col]; panel..., title, limits=(0, 3, 0, 2))
    hidedecorations!(a)
    hidespines!(a)
    layer = matrixplot!(a, copy(with_missing); missingcolor=replacement)
    matrixlegend(pair[1, col+1], layer; source=:value)
end
colgap!(pair.layout, 2, 44)
snapshot(pair, "05-missing")

function localdisk!(pen; diameter=0.8, color=:steelblue)
    d = MatrixMakie.resolve(diameter, pen, cs)
    Makie.scatter!(pen, 0, 0; marker=Makie.Circle, markersize=d, color=color)
end

circles = Figure(size=(1280, 690), figure_padding=24)
for (row, w, h, diameter) in ((1, 500, 320, 75), (2, 600, 160, 60))
    for (col, title, glyph, encode) in (
        (1, "Built-in bubble", Bubble(), (size=c -> c.value / 8, color=:steelblue)),
        (2, "Custom circle", localdisk!, (diameter=c -> c.value / 8, color=:steelblue)))
        a = Axis(circles[row, col]; panel..., title, width=w, height=h, limits=(0, 5, 0, 2),
                 subtitle="$w × $h px    ·    Upper left diameter $diameter px")
        hidedecorations!(a)
        hidespines!(a)
        matrixplot!(a, D; layout=L, glyph, encode)
        vlines!(a, L.x.hi[1:end-1]; color=:white, linewidth=2)
        hlines!(a, L.y.lo[1:end-1]; color=:white, linewidth=2)
    end
end
Makie.update_state_before_display!(circles)
for (row, dims) in enumerate(((500, 320), (600, 160))), col in 1:2
    @assert Tuple(Makie.widths(content(circles[row, col]).scene.viewport[])) == dims
end
snapshot(circles, "06-circles")

labels, R = correlation_example()
order = sortperm(labels)
@assert labels[order] == split("am carb cyl disp drat gear hp mpg qsec vs wt")
corr = MatrixData(R; rownames=labels, colnames=labels)
ordered = MatrixLayout(corr; rowperm=order, colperm=order)
f, a, layer = matrixplot(corr; layout=ordered, colormap=:RdBu,
    encode=(color=:value => Scale(domain=(-1, 1)),),
    figure=(size=(740, 740), figure_padding=26),
    axis=(; panel..., title="Vehicle correlations", subtitle="Variables in alphabetical order",
          width=550, height=550))
hidespines!(a)
matrixlegend(f[1, 2], layer; source=:value)
resize_to_layout!(f)
snapshot(f, "07-a2")
