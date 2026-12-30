if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
    using CairoMakie
    include("phase6_common.jl")
end

function sector6!(pen;r,color)
    iszero(r) && return
    radius = 0.4pen.cs
    angle = 2π*abs(r)
    n = max(3,ceil(Int,angle / (2acos(1-0.45/max(1,radius)))))
    arc = [radius .* sincos(t) for t in range(0,angle;length=n+1)]
    abs(r) == 1 ? pop!(arc) : pushfirst!(arc,(0.,0.))
    Makie.poly!(pen,arc;color)
end

function bar6!(pen;r,color)
    h = 0.4r*pen.ch
    if !iszero(h)
        Makie.poly!(pen,Makie.Rect2d(-0.3pen.cw,min(h,0),0.6pen.cw,abs(h));color)
    end
    Makie.linesegments!(pen,[(-0.43cw,0),(0.43cw,0)];color=:gray45,linewidth=1)
end

function stick6!(pen;r,color)
    y = 0.4r*pen.ch
    Makie.linesegments!(pen,[(0,0),(0,y)];color,linewidth=2)
    Makie.scatter!(pen,0,y;markersize=0.14cs,color)
end

sign6 = Source(:value,sign) => Levels(-1=>:firebrick3,0=>:gray50,1=>:steelblue4)
signed6 = (r=:value=>Scale(domain=(-1,1),range=(-1,1)),color=sign6)
function shape_chart(glyph;w=638,h=660,kwargs...)
    title = glyph === bar6! ? "Correlation by signed height" : glyph === stick6! ?
            "Correlation by endpoint" : "Correlation by angle"
    axis = panel(title,"Blue is positive. Red is negative. Magnitude ranges from 0 to 1.",w,h;rotate=true)
    matrixplot(correlations();glyph,encode=signed6,axis,cells6...,figure=page6(w+120,h+196),kwargs...)
end

if abspath(PROGRAM_FILE) == @__FILE__
    for (g,name) in ((sector6!,"b1"),(bar6!,"b2"),(stick6!,"b3"))
        save6(first(shape_chart(g)),name)
    end
    save6(first(shape_chart(sector6!;w=924,h=484)),"b1-wide")
end
