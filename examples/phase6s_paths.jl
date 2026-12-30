if abspath(PROGRAM_FILE)==@__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__,".."))
    using CairoMakie
end
include("phase6_common.jl")
include("phase6_shapes.jl")
include("phase6_weighted.jl")
include("phase6_dial.jl")

function sector_path(r)
    arc=Makie.EllipticalArc(0,0,0.5,0.5,0,π/2,π/2-2π*abs(r))
    start=abs(r)==1 ? Makie.MoveTo(0,0.5) : Makie.MoveTo(0,0)
    return Makie.BezierPath([start,arc,Makie.ClosePath()])
end

function sector6s!(pen;r,color)
    iszero(r) && return
    Makie.poly!(pen,sector_path(r);scale=0.8cs,color)
end

const dial_arc=Makie.BezierPath([Makie.EllipticalArc(0,0,0.5,0.5,0,0,π)])
function dial6s!(pen;angle,color=:steelblue4)
    Makie.lines!(pen,dial_arc;scale=0.8cs,color=:gray65,linewidth=1.5px)
    needle6!(pen,angle,color)
end

function combined6s!(pen;r,color)
    sector6s!(pen;r,color)
    # Keep the arc automatic even on a layer that explicitly flattens its fills.
    Makie.lines!(pen,dial_arc;scale=0.9cs,color=:gray35,linewidth=2px,pathmode=:auto)
end

function plain6s(A,glyph;side=180,kwargs...)
    w,h=side.*reverse(size(A))
    f,a,p=matrixplot(A;glyph,matrixticks=false,figure=(size=(w,h),figure_padding=0),
                     axis=(width=w,height=h,),kwargs...)
    Makie.hidedecorations!(a)
    Makie.hidespines!(a)
    return f,a,p
end

function straight6s!(pen;polygon)
    if polygon
        points=[(0.4cospi(k/8)*cs,0.4sinpi(k/8)*cs) for k in 0:16]
        Makie.lines!(pen,points;linewidth=2,color=:steelblue4)
    else
        Makie.lines!(pen,sector_path(1);scale=0.8cs,linewidth=2,color=:steelblue4)
    end
end

function export6s(f,name,formats=("png","svg","pdf");ppu=2)
    dir=joinpath(@__DIR__,"..","notebooks","plan","figure")
    mktempdir(dir) do tmp
        for ext in formats
            file="phase6s-$name.$ext"
            output=joinpath(dir,file)
            temp=joinpath(tmp,file)
            Makie.save(temp,f;backend=CairoMakie,px_per_unit=ppu)
            if isfile(output) && read(output)!=read(temp)
                output=joinpath(dir,"phase6s-$name-$(time_ns()).$ext")
            end
            isfile(output) || cp(temp,output)
            println(normpath(output)," bytes=",filesize(output))
        end
    end
end

if abspath(PROGRAM_FILE)==(@__FILE__) && "--gl" in ARGS
    import GLMakie
    GLMakie.activate!()
    f,a,p=plain6s([0.7 -0.25],combined6s!;encode=signed6,pathmode=:flatten)
    screen=GLMakie.Screen(visible=false,scalefactor=1)
    try
        display(screen,f)
        before=copy(Makie.colorbuffer(screen))
        export6s(f,"path-override")
        @assert Makie.getscreen(a.scene)===screen && Makie.colorbuffer(screen)==before
        updatedata!(p,[0.25 -0.7])
        @assert Makie.colorbuffer(screen)!=before
    finally
        GLMakie.destroy!(screen)
    end
elseif abspath(PROGRAM_FILE)==@__FILE__
    for (w,h,suffix) in ((638,660,""),(924,484,"-wide"))
        local f,a,p=shape_chart(sector6s!;w,h)
        for unit in (1,2,4)
            export6s(f,"b1$suffix-$(unit)x",("png",);ppu=unit)
        end
        export6s(f,"b1$suffix",("svg","pdf"))
    end
    export6s(first(shape_chart(bar6!)),"b2",("png","svg"))
    D,L=weighted6()
    for (w,h,suffix) in ((600,360,"wide"),(360,600,"tall"))
        export6s(first(weighted_chart(D,L,false,w,h)),"c2-$suffix",("png","svg"))
    end
    f,a,p,key=dial_chart(dial6s!)
    export6s(f,"b7")
    Makie.update!(key;cellsize=60)
    export6s(f,"b7-legend60")
    export6s(first(plain6s([true false],straight6s!;encode=(polygon=c->c.value,))),"polygon-vs-arc")
    export6s(first(plain6s([0.7 -0.25],combined6s!;encode=signed6,pathmode=:flatten)),"path-override")
    export6s(first(plain6s([0.7 1.0],sector6s!;encode=signed6)),"fill")
    export6s(first(plain6s(ones(1,1),pen->Makie.lines!(pen,dial_arc;scale=0.8cs,color=:black,linewidth=1.5px))),"arc")
end
