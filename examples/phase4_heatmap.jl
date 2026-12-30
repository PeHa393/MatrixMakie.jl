using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
using CairoMakie, MatrixMakie
import Makie
include("correlation.jl")
include("save4.jl")

labels, R = correlation_example()
matrixplot(R)

D = MatrixData(R; rownames=labels, colnames=labels)
q = sortperm(labels)
L = MatrixLayout(D; rowperm=q, colperm=q)
fig, ax, p = matrixplot(D; layout=L, encode=(color=:value => Scale(domain=(-1, 1)),),
    colormap=:RdBu, figure=(size=(775, 750), figure_padding=28),
    axis=(aspect=DataAspect(), xaxisposition=:top, xticklabelrotation=π/2,
          xticklabelcolor=:red, yticklabelcolor=:red, xticksvisible=false, yticksvisible=false,
          xgridvisible=false, ygridvisible=false))
hidespines!(ax)
matrixlegend(fig[1, 2], p; source=:value)
save4(fig, "a2")
