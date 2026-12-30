if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
    using CairoMakie
    include("phase6_common.jl")
end

function interval6!(pen;lo,mid,hi,cap,dotsize,linewidth,color=:steelblue4)
    l,m,h = map(x -> MatrixMakie.resolve(x,pen,cw),(lo,mid,hi))
    y = MatrixMakie.resolve(cap,pen,cs)
    d = MatrixMakie.resolve(dotsize,pen,cs)
    Makie.linesegments!(pen,[(l,0),(h,0),(l,-y),(l,y),(h,-y),(h,y)];color,linewidth)
    Makie.scatter!(pen,m,0;markersize=d,color=:darkorange2)
end

interval_encoding(pos) = (lo=:lower=>pos,mid=:value=>pos,hi=:upper=>pos,
                           cap=0.125,dotsize=0.1875,linewidth=2)
function interval_chart(;fixed=false,width=80,D=intervals6())
    pos = fixed ? Scale(domain=(-13,15),range=(-0.45,0.45)) :
                  Scale(share=:position,range=(-0.45,0.45))
    axis = panel("Interval estimates", "Orange marks the estimate. Each interval uses the same horizontal scale.",10width,448)
    f,a,p = matrixplot(D;glyph=interval6!,encode=interval_encoding(pos),axis,cells6...,
                        figure=page6(10width+250,610))
    spec = GlyphLegend(;cells=[(4,5),(7,10)],index=:original,title="Row, column")
    key = matrixlegend(f[1,2],p,spec;cellsize=64)
    return f,a,p,key
end

function rejected6(p)
    small = MatrixData((value=zeros(6,10),lower=zeros(6,10),upper=ones(6,10)))
    for (exception,operation) in ((DimensionMismatch,() -> updatedata!(p;upper=zeros(6,10))),
            (BoundsError,() -> updatedata!(p=>small;layout=MatrixLayout(small))))
        try
            operation()
            error("invalid replacement accepted")
        catch err
            err isa exception || rethrow()
            println("Rejected ",typeof(err))
        end
    end
end

if abspath(PROGRAM_FILE) == @__FILE__
    save6(first(interval_chart(;fixed=true)),"d2-fixed")
    save6(first(interval_chart(;width=160)),"d2-wide")
    D = intervals6()
    f,a,p,key = interval_chart(;D)
    save6(f,"d2-shared")
    U = copy(D.matrices.upper)
    U[4,5] = missing
    updatedata!(p;upper=U)
    save6(f,"e7-missing")
    Makie.update!(p;mask=Where(_ -> false))
    save6(f,"e7-empty")
    Makie.update!(p;mask=nothing)
    U[4,5] = 8
    notifydata!(p,:upper)
    save6(f,"e7-restored")
    rejected6(p)
    save6(f,"e7-rejected")
end
