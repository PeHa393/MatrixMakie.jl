if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
    using CairoMakie
    include("phase6_common.jl")
end

function dial6!(pen;angle,color=:steelblue4)
    arc = [(0.4pen.cs*cos(t),0.4pen.cs*sin(t)) for t in range(0,π;length=37)]
    Makie.lines!(pen,arc;color=:gray65,linewidth=1.5)
    needle6!(pen,angle,color)
end

function needle6!(pen,angle,color)
    Makie.linesegments!(pen,[(0.,0.),(0.34pen.cs*cos(angle),0.34pen.cs*sin(angle))];color,linewidth=2.5)
    Makie.scatter!(pen,0,0;markersize=0.09cs,color)
end

function dial_chart(glyph=dial6!)
    axis = panel("Correlation dials","Needles turn clockwise from −1 at left to +1 at right.",660,660;rotate=true)
    f,a,p = matrixplot(correlations();glyph,encode=(angle=:value=>Scale(domain=(-1,1),range=(π,0)),),
        axis,cells6...,figure=page6(925,860))
    key = matrixlegend(f[1,2],p,GlyphLegend(:value;values=[-1,-0.5,0,0.5,1],title="Correlation");cellsize=40)
    return f,a,p,key
end

if abspath(PROGRAM_FILE) == @__FILE__
    f,a,p,key = dial_chart()
    save6(f,"b7")
    Makie.update!(key;cellsize=60)
    save6(f,"b7-legend60")
end
