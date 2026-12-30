if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, "..", ".."))
end
include("../phase5_regions.jl")

function correlation_triangle(lower)
    D = correlations()
    layout = MatrixLayout(D; rowperm=q5, colperm=q5)
    # Leave room for the stair labels inside the Axis. The strict triangle spans 10 cells.
    n = lower ? length(q5) - 1 : length(q5)
    limits = (-0.8, n + 0.02, -0.02, n + (lower ? 0.8 : 0.02))
    fig = Figure(size=(672,672), figure_padding=lower ? (42,45,34,2) : (6,13,46,42))
    ax = Axis(fig[1,1]; tickstyle..., limits, aspect=DataAspect(), xaxisposition=:top,
              xticklabelcolor=:red, xticklabelsvisible=!lower, yticklabelsvisible=false)
    hidespines!(ax)
    settings = (; layout, gridvisible=true, gridcolor=:gray75, gridwidth=1,
                matrixticks=true, colormap=:RdBu)
    if lower
        mask = Lower & Where(c -> abs(c.value) >= 0.35)
        area = Source(:value, abs) => Scale(sqrt; domain=(0,1), range=(0,0.92))
        p = matrixplot!(ax, D; settings..., gridmask=Lower, mask, glyph=Bubble(),
                        encode=(size=area, color=corr.color))
        overlay = matrixplot!(p; mask, glyph=NumberGlyph(),
                              encode=(text=numbers.text, color=:black, fontsize=13.5))
    else
        # A 45° rotation gives both projected spans 0.88cs, independent of r.
        diameters = c -> (0.88sqrt(1 + c.value), 0.88sqrt(1 - c.value))
        p = matrixplot!(ax, D; settings..., gridmask=Upper | Diag, mask=Upper,
                        glyph=Marker(Makie.Circle),
                        encode=(size=diameters, rotation=π/4, color=corr.color))
        overlay = matrixplot!(p; mask=Diag, glyph=diagonal!,
                              encode=(color=corr.color,), colormap=:RdBu)
    end
    stairlabels!(ax, p, lower)
    ticks = -1:0.2:1
    bar = matrixlegend(lower ? fig[2,1] : fig[1,2], p; source=:value, vertical=!lower,
                       values=ticks, labels=[@sprintf("%g", t) for t in ticks])
    bar.size = 19
    bar.ticksize = 4
    bar.ticklabelsize = 14
    if lower
        rowgap!(fig.layout, 9)
        bar.tellwidth = false
        bar.flipaxis = false
        bar.width = Relative(n / (limits[2] - limits[1]))
        bar.halign = :right
    else
        colgap!(fig.layout, 9)
        bar.ticklabelpad = 11
    end
    return fig, p, overlay, bar
end

if abspath(PROGRAM_FILE) == @__FILE__
    for (lower, name) in ((true, "lower-values"), (false, "upper-ellipses"))
        fig = first(correlation_triangle(lower))
        save4(Makie.colorbuffer(fig; px_per_unit=1), name; prefix="corrplot")
    end
end
