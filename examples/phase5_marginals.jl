if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
end
using MatrixMakie
import Makie
if "--gl" in ARGS
    using GLMakie
else
    using CairoMakie
end
include("phase5_common.jl")

meanabs(v) = sum(abs,v)/length(v)
groupcolor(g) = Dict('A'=>"#378373",'B'=>"#C48B3D",'C'=>"#547FB2")[g]
typecolor(v) = v ? "#9B6281" : "#7667A8"

function margins()
    D = correlations()
    f = Figure(size=(900,820),figure_padding=24)
    a = Axis(f[3,2];tickstyle...,xautolimitmargin=(0,0),yautolimitmargin=(0,0),
             xticklabelrotation=0,yticklabelpad=4)
    p = matrixplot!(a,D;layout=ordered(D),matrixticks=true,colormap=:RdBu,
        gridvisible=true,gridcolor=:white,gridwidth=1,encode=(color=corr.color,))
    top = marginalaxis(f[1,2],p,:col;title="Mean |r| by column",titlealign=:left)
    col = marginalaxis(f[2,2],p,:col)
    row = marginalaxis(f[3,1],p,:row)
    right = marginalaxis(f[3,3],p,:row;title="Mean |r| by row",titlesize=16)
    x,y = axisvars(p,:col),axisvars(p,:row)
    bars = barplot!(top,x.centers,axisstat(meanabs,x,:value);width=x.widths,gap=0.1,color="#517A9B")
    side = barplot!(right,y.centers,axisstat(meanabs,y,:value);direction=:x,width=y.widths,gap=0.1,color="#517A9B")
    vg = vspan!(col,x.lo,x.hi;ymin=0.5,ymax=1,color=axismeta(groupcolor,x,:group),strokewidth=0)
    vt = vspan!(col,x.lo,x.hi;ymin=0,ymax=0.5,color=axismeta(typecolor,x,:datatype),strokewidth=0)
    hg = hspan!(row,y.lo,y.hi;xmin=0,xmax=0.5,color=axismeta(groupcolor,y,:group),strokewidth=0)
    ht = hspan!(row,y.lo,y.hi;xmin=0.5,xmax=1,color=axismeta(typecolor,y,:datatype),strokewidth=0)
    ylims!(top,0,0.8)
    xlims!(right,0,0.8)
    hidedecorations!(col)
    hidedecorations!(row)
    hidexdecorations!(top)
    hideydecorations!(right)
    hidespines!.((a,top,col,row,right))
    rowsize!(f.layout,1,110)
    rowsize!(f.layout,2,34)
    colsize!(f.layout,1,34)
    colsize!(f.layout,3,142)
    rowgap!(f.layout,9)
    colgap!(f.layout,10)
    return (;f,a,p,top,col,row,right,x,y,plots=(bars,side,vg,vt,hg,ht))
end

function alignment(t)
    (;a,top,col,row,right,p) = t
    err = 0.
    for (name,b,k,axis) in ((:top,top,1,matrixlayout(p).x),(:col,col,1,matrixlayout(p).x),
                            (:row,row,2,matrixlayout(p).y),(:right,right,2,matrixlayout(p).y))
        u,v = a.scene.viewport[],b.scene.viewport[]
        reverse = k==1 ? :xreversed : :yreversed
        @assert getproperty(a,reverse)[] == getproperty(b,reverse)[]
        println(name," ",reverse,"=",getproperty(b,reverse)[]," limits=",b.finallimits[]," viewport=",v)
        @assert u.origin[k] == v.origin[k] && Makie.widths(u)[k] == Makie.widths(v)[k]
        @assert minimum(a.finallimits[])[k] == minimum(b.finallimits[])[k]
        @assert maximum(a.finallimits[])[k] == maximum(b.finallimits[])[k]
        for x in [axis.lo;axis.centers;axis.hi]
            pt = Point2d(x,x)
            err = max(err,abs((Makie.project(a.scene,pt)[k]+u.origin[k])-(Makie.project(b.scene,pt)[k]+v.origin[k])))
        end
    end
    @assert err < 0.001
    println("projection Δ=",err," limits=",a.finallimits[]," viewport=",a.scene.viewport[])
end

function show_margins(gl)
    t = margins()
    (;f,a,p,top,right) = t
    screen = gl ? display(GLMakie.Screen(visible=true,scalefactor=1),f) : nothing
    function record(name)
        println(name)
        if gl
            sleep(0.25)
            Makie.colorbuffer(screen)
        else
            save5(f,name)
        end
        alignment(t)
    end
    try
        gl && println("GLMakie ",pkgversion(GLMakie)," scale=",screen.px_per_unit[])
        record("c5")
        @assert cellat(p,0.5,10.5).value == -0.49
        D = correlations(true)
        updatedata!(p=>D;layout=gapped(D))
        record("c10")
        xlims!(a,1,14)
        record("c10-zoom")
        xlims!(top,4,17)
        ylims!(right,2,16)
        record("c10-pan")
        a.aspect = DataAspect()
        if gl
            GLMakie.GLFW.SetWindowSize(screen.glscreen,1020,720)
        else
            Makie.resize!(f,1020,720)
        end
        record("e1-resize")
        xlims!(a,0,19.5)
        ylims!(a,0,18.1)
        gl ? record("reset") : Makie.colorbuffer(f)
    finally
        gl && GLMakie.destroy!(screen)
    end
end

if abspath(PROGRAM_FILE) == @__FILE__
    show_margins("--gl" in ARGS)
end
