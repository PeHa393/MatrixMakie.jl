using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
using CairoMakie, MatrixMakie
import Makie
include("phase4_common.jl")

labels, R = correlation_example()
D = MatrixData(R; rownames=labels, colnames=labels)
panel = (width=528, height=528, xaxisposition=:top, xticks=(0.5:10.5, labels),
         yticks=(0.5:10.5, reverse(labels)), xgridvisible=false, ygridvisible=false,
         xticksvisible=false, yticksvisible=false, xticklabelsize=14, yticklabelsize=14,
         titlealign=:left, titlesize=22, titlegap=15, subtitlecolor="#475C70", subtitlesize=14)
symbols = Layer(Marker(:circle); style=(glyph=(color="#16527A",),), encode=(
    marker=Source(:value, sign) => Levels(-1 => :dtriangle, 0 => :circle, 1 => :utriangle),
    size=Source(:value, abs) => Bins([0.70,0.80], [0.35,0.60,0.85])))
fig, ax, p = matrixplot(D, symbols; figure=(size=(865,685), figure_padding=30),
    axis=(; panel..., title="Direction and strength", subtitle="Triangle orientation shows the sign of the correlation."))
hidespines!(ax)
keys_layout = GridLayout(fig[1,2])
matrixlegend(keys_layout[1,1], p; channel=:marker, title="Sign", cellsize=38)
matrixlegend(keys_layout[2,1], p; channel=:size, title="Magnitude", cellsize=38)
rowgap!(keys_layout, 44)
colgap!(fig.layout, 40)
save4(fig, "b4")

size_rule = Source(:value, abs) => Scale(sqrt; domain=(0,1), range=(0,0.8))
chart, axis, bubbles = matrixplot(D; glyph=Bubble(), colormap=:RdBu,
    encode=(size=size_rule, color=corr.color), legend=Makie.automatic,
    figure=(size=(755,695), figure_padding=30),
    axis=(; panel..., title="Strong correlations",
          subtitle="Stars mark |r| ≥ 0.70 in the upper triangle. Area shows |r|."))
hidespines!(axis)
mask_for(t) = Upper & Where(c -> abs(c.value) >= t)
stars = matrixplot!(bubbles; glyph=Marker(:star5), encode=(color=:white, size=0.34), mask=mask_for(0.70))
save4(chart, "b6-070")
Makie.update!(stars; mask=mask_for(0.80))
axis.subtitle = "Stars mark |r| ≥ 0.80 in the upper triangle. Area shows |r|."
save4(chart, "e2-080")
Makie.update!(stars; visible=false)
Makie.colorbuffer(chart)
Makie.update!(stars; visible=true)
Makie.colorbuffer(chart)
Makie.update!(stars; mask=mask_for(0.70))
axis.subtitle = "Stars mark |r| ≥ 0.70 in the upper triangle. Area shows |r|."
Makie.colorbuffer(chart)

# The rectangular fixture has a separate p matrix.
A = ([1 2 3; 4 5 6] .- 3.5) ./ 2.5
P = [0.8 0.009 0.04; 0.05 0.0009 0.01]
data = MatrixData((value=A, p=P); colweights=[2,2,1])
layout = MatrixLayout(data; rowperm=[2,1], colperm=[3,1,2])
f, a, e = matrixplot(data; layout, glyph=ellipse!, encode=corr, mask=Upper, colormap=:RdBu,
    figure=(size=(820,340), figure_padding=28),
    axis=(title="Significance by interval", titlealign=:left, titlegap=14, aspect=DataAspect(),
          xticks=0:5, yticks=0:2))
hidedecorations!(a)
hidespines!(a)
cuts = Bins([0.001,0.01,0.05], ["***","**","*",""])
words = matrixplot!(e; glyph=NumberGlyph(), mask=Upper,
    encode=(text=:p => cuts, fontsize=20, color=:black))
matrixlegend(f[1,2], words; channel=:text, title="p value", cellsize=44)
save4(f, "p-bins")
