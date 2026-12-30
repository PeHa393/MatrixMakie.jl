if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
    using CairoMakie
    include("phase6_common.jl")
end

function flow_chart(;fixed=false,F=flow6(),layout=nothing)
    encode = fixed ? (size=c -> 0.85sqrt(c.value/c.rowdata.total),color=c -> c.value/c.coldata.total) :
        (size=Source(c -> c.value/c.rowdata.total)=>Scale(sqrt;domain=(0,1),range=(0,0.85)),
         color=Source(c -> c.value/c.coldata.total)=>Scale(domain=(0,1)))
    axis = panel("Regional flows by industry","Row height and column width show totals. Relative bubble area shows share within a region.",820,580)
    f,a,p = matrixplot(flowdata(F);glyph=Bubble(),encode,layout,axis,cells6...,colorrange=(0,1),
                        colormap=[:lightskyblue,:teal,:midnightblue],figure=page6(1190,750))
    key = matrixlegend(f[1,2],p,GlyphLegend(;samples=[(size=0.85sqrt(x),color=:steelblue) for x in (0,0.04,0.09,0.16)],
                         title="Row share",labels=["0%","4%","9%","16%"]);cellsize=78)
    cb = matrixlegend(f[1,3],p)
    cb.label = "Column share"
    return f,a,p,key,cb
end

function flow_layers(p)
    digits = matrixplot!(p;glyph=NumberGlyph(),encode=(text=c -> string(c.value),fontsize=13,color=:black))
    aux = matrixplot!(p,control6();glyph=corner6!,encode=(number=c -> c.value,))
    return digits,aux
end

function corner6!(pen;number)
    Makie.text!(pen,0,0.32ch;text=string(number),color=:darkorange3,fontsize=10)
end

struct Percentile6 end
struct Ranked6
    sorted::Vector{Float64}
end
MatrixMakie.prepare(::Percentile6,values) = Ranked6(sort!(Float64.(values)))
(s::Ranked6)(x) = isempty(s.sorted) ? missing : searchsortedlast(s.sorted,x)/length(s.sorted)
MatrixMakie.domain(s::Ranked6) = isempty(s.sorted) ? nothing : extrema(s.sorted)
MatrixMakie.outputrange(::Ranked6) = (0,1)
MatrixMakie.get_ticks(s::Ranked6) = unique(s.sorted[round.(Int,range(1,length(s.sorted);length=5))])
MatrixMakie.get_ticklabels(::Ranked6,xs) = string.(xs)

function comparisons6()
    f = Figure(;page6(1330,560)...)
    for (i,by) in enumerate((:row,:col))
        heading = by === :row ? "Within each region" : "Within each industry"
        a = Axis(f[1,2i-1];panel(heading,"Linear position between the minimum and maximum",480,380)...,
                 xautolimitmargin=(0,0),yautolimitmargin=(0,0))
        p = matrixplot!(a,flowdata(flow6());matrixticks=true,encode=(color=:value=>Scale(;by),))
        matrixlegend(f[1,2i],p)
    end
    save6(f,"d1-groups")
    axis = panel("Percentile across all flows","Color shows the fraction of all 96 observations at or below each value.",760,490)
    f,a,p = matrixplot(flowdata(flow6());axis,figure=page6(1030,660),encode=(color=:value=>Percentile6(),))
    matrixlegend(f[1,2],p;title="Raw flow")
    save6(f,"d1-percentile")
end

if abspath(PROGRAM_FILE) == @__FILE__
    save6(first(flow_chart(;fixed=true)),"d1-fixed")
    f,a,p,key,cb = flow_chart()
    save6(f,"d1")
    digits,aux = flow_layers(p)
    a.subtitle = "Black numbers show raw flows. Orange numbers come from an independent matrix."
    save6(f,"e3-initial")
    F2 = flow6()
    F2[1,1] += 9
    updatedata!(digits,flowdata(F2))
    save6(f,"e3-replaced")
    F2[1:2,1:2] .+= [2 -2;-2 2]
    notifydata!(p,:value)
    save6(f,"e3-notified")
    updatedata!(aux,control6() .+ 10)
    save6(f,"e3-independent")
    updatedata!(p=>flowdata(flow6()),aux=>control6() .+ 1)
    save6(f,"e3-joint")
    comparisons6()
end
