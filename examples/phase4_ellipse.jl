using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
using CairoMakie, MatrixMakie
import Makie
include("phase4_common.jl")  # ellipse! and its angle, ratio and color mappings

labels, R = correlation_example()
D = MatrixData(R; rownames=labels, colnames=labels)
q = [10, 9, 5, 1, 8, 7, 6, 3, 2, 4, 11]
L = MatrixLayout(D; rowperm=q, colperm=q)

fig, ax, ellipses = matrixplot(D; layout=L, glyph=ellipse!, encode=corr, mask=Upper,
    colormap=:RdBu, figure=(size=(760, 765), figure_padding=26),
    axis=(aspect=DataAspect(), xticks=0:11, yticks=0:11, title="Vehicle correlations",
          subtitle="Upper triangle · Ellipse orientation shows sign     /     Lower triangle · Area shows strength",
          titlealign=:left, titlesize=22, subtitlesize=14, subtitlecolor="#475C70", titlegap=16))
hidedecorations!(ax; grid=false)
hidespines!(ax)
diameter = Source(:value, abs) => Scale(sqrt; domain=(0, 1), range=(0, 0.8))
matrixplot!(ellipses; mask=Lower, glyph=Bubble(), colormap=:RdBu,
            encode=(size=diameter, color=corr.color))
matrixplot!(ellipses; mask=Diag, glyph=NumberGlyph(),
            encode=(text=c -> c.rowname, color=:red, fontsize=16))
matrixlegend(fig[1, 2], ellipses; source=:value)
save4(fig, "b5")
