if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
    using CairoMakie
    include("save4.jl")
    include("correlation.jl")
end
using MatrixMakie
import Makie

const e1frames = (full=(0,11,0,11), resize=(0,11,0,11), a=(0,5,6,11),
                  b=(2,7,6,11), back=(0,5,6,11), reset=(0,11,0,11))

function viewport7(; limits=e1frames.full)
    names, R = correlation_example()
    D = MatrixData(R; rownames=names, colnames=names)
    encode = (size=Source(:value,abs) => Scale(sqrt; domain=(0,1), range=(0,0.8)),
              color=:value => identity)
    f,a,p = matrixplot(D; glyph=Bubble(), encode, colormap=:RdBu,
        axis=(; width=660, limits, title="Vehicle correlations", titlealign=:left,
               xticksvisible=false, yticksvisible=false, xgridvisible=false, ygridvisible=false),
        figure=(size=(880,550), figure_padding=25))
    Makie.hidespines!(a)
    bar = matrixlegend(f[1,2],p; source=:value)
    return f,a,p,bar
end

if abspath(PROGRAM_FILE) == @__FILE__
    f,a,p,bar = viewport7()
    for (frame,limits) in pairs(e1frames)
        frame in (:full,:resize) && Makie.resize!(f,880,
            size(f.scene)[2] + (frame == :full ? 440 : 550) - a.scene.viewport[].widths[2])
        Makie.limits!(a,limits...)
        img = Makie.colorbuffer(f; px_per_unit=1)
        println(frame," viewport=",a.scene.viewport[]," limits=",a.finallimits[]," ticks=",bar.ticks[])
        frame == :back || save4(img,"e1-$frame"; prefix="phase7")
    end
end
