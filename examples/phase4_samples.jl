using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
using CairoMakie, MatrixMakie
import Makie
include("phase4_common.jl")

D = MatrixData(value=[-1.0 -0.5 0; 0.5 0.8 1], n=[10 50 100; 100 50 10])
encode = (; corr..., color=Source(:value, abs) => Scale(domain=(0,1)),
          major=:n => Scale(sqrt; domain=(0,100), range=(0,0.86)))
fig, ax, layer = matrixplot(D; glyph=ellipse!, encode, colormap=:viridis,
    figure=(size=(925,420), figure_padding=32),
    axis=(title="Reading a correlation ellipse", titlealign=:left, titlegap=14,
          subtitle="Angle shows sign. Length shows sample size.", subtitlesize=14,
          subtitlecolor="#475C70", aspect=DataAspect(), xticks=0:3, yticks=0:2))
hidedecorations!(ax; grid=false)
hidespines!(ax)
specs = (GlyphLegend(:value; values=-1:0.5:1, fixed=(n=100,), title="r  (n = 100)"),
         GlyphLegend(:n; values=[10,50,100], fixed=(value=0.8,), title="n  (r = 0.8)"),
         GlyphLegend(; cells=[(1,2),(2,1)], labels=["1, 2","2, 1"], title="Cells"),
         GlyphLegend(; samples=[(angle=0, ratio=1, color=:red)], labels=["Circle"], title="Sample"))
for (i, spec) in enumerate(specs)
    matrixlegend(fig[1,i+1], layer, spec; cellsize=44)
end
colgap!(fig.layout, 34)
save4(fig, "samples")

A = [1 4 7 10; 2 5 8 11; 3 6 9 12]
f, a, base = matrixplot(A; figure=(size=(645,400), figure_padding=28),
    axis=(title="Resize rejected", subtitle="The sample at (3, 4) still needs three rows and four columns.",
          titlealign=:left, titlegap=14, subtitlesize=14, xgridvisible=false, ygridvisible=false))
hidden = matrixplot!(base, copy(A); glyph=Bubble(), visible=false,
                     encode=(size=:value => Scale(range=(0.2,0.8)),))
key = matrixlegend(f[1,2], hidden, GlyphLegend(; cells=[(3,4)], title="Sample"); cellsize=48)
B = A[1:2,1:3]
L = MatrixLayout(MatrixData(B))
try
    updatedata!(base => B, hidden => B; layout=L)
    error("expected out-of-bounds sample")
catch e
    e isa BoundsError || rethrow()
    @assert Tuple(cellcenter(base, 3, 4)) == (3.5, 0.5)
end
save4(f, "cells-rejected")
delete!(key)
updatedata!(base => B, hidden => B; layout=L)
@assert matrixlayout(base) === L
