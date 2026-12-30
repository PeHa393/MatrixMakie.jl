if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
end
using MatrixMakie, Printf
import Makie
if !isdefined(@__MODULE__, :GLMakie)
    using CairoMakie
end
include("phase5_common.jl")

numbers = (text=c -> @sprintf("%.2f", c.value), color=corr.color, fontsize=17)
names_on_diagonal = Layer(NumberGlyph(); mask=Diag, encode=(text=c -> c.rowname, color=:red, fontsize=17))

function diagonal!(pen; color)
    Makie.linesegments!(pen,[(-0.42cs,-0.42cs),(0.42cs,0.42cs)];color,linewidth=1.5)
end

function stairlabels!(ax,p,lower)
    x,y = axisvars(p,:col),axisvars(p,:row)
    g = Makie.ComputeGraph()
    map!(g,[x.lo,y.centers,axismeta(y,:name)],[:positions,:names]) do left, centers, names
        rows = lower ? (2:length(names)) : eachindex(names)
        return [Point2d(left[lower ? 1 : i],centers[i]) for i in rows], names[rows]
    end
    text!(ax,g.positions;text=g.names,color=:red,fontsize=16,align=(:right,:center),
          offset=(-5,0),inspectable=false)
    if lower
        map!(g,[x.centers,y.hi,axismeta(x,:name)],[:tops,:columns]) do centers,tops,names
            return Point2d.(centers[1:end-1],tops[2:end]), names[1:end-1]
        end
        text!(ax,g.tops;text=g.columns,color=:red,fontsize=16,rotation=π/2,
              align=(:left,:center),offset=(0,4),inspectable=false)
    end
end

function region(id)
    D = correlations()
    order = id in (1,3) ? (1:11) : id == 4 ? q4 : q5
    layout = MatrixLayout(D; rowperm=order,colperm=order)
    stair = id in (4,5)
    fig = Figure(size=(790,750),figure_padding=30)
    ax = Axis(fig[1,1];tickstyle...,aspect=DataAspect(),xaxisposition=:top,
        xticklabelcolor=:red,yticklabelcolor=:red,yticklabelsvisible=id in (1,3),
        xticklabelsvisible=id in (1,3,5),limits=(stair ? -0.95 : 0,11,0,11))
    hidespines!(ax)
    gridmask = id == 4 ? Lower : id == 5 ? Upper | Diag : nothing
    settings = (;layout,gridmask,gridvisible=true,gridcolor=:gray75,gridwidth=1,matrixticks=true)
    if id == 6
        p = matrixplot!(ax,D;settings...,glyph=Marker(Makie.Rect),mask=!Diag,encode=bubble_area,
            colormap=["#AB763C","#EAC793","#FFFFFF","#89CFC4","#25877F"])
        matrixplot!(p;glyph=NumberGlyph(),mask=!Diag,encode=(text=numbers.text,color=:black,fontsize=16))
        matrixplot!(p,names_on_diagonal)
    else
        glyph = id == 1 ? NumberGlyph() : id == 4 ? Marker(Makie.Rect) : id == 5 ? ellipse! : Bubble()
        encode = id == 1 ? numbers : id == 5 ? corr : bubble_area
        mask = id == 4 ? Lower : id in (5,7) ? Upper : nothing
        p = matrixplot!(ax,D;settings...,glyph,encode,mask,colormap=:RdBu)
        if id == 7
            digits = matrixplot!(p;glyph=NumberGlyph(),mask=Lower,encode=numbers,colormap=:RdBu)
            matrixplot!(digits,names_on_diagonal)
        elseif id == 5
            matrixplot!(p;glyph=diagonal!,mask=Diag,encode=(color=corr.color,),colormap=:RdBu)
        end
        stair && stairlabels!(ax,p,id==4)
        matrixlegend(id == 4 ? fig[2,1] : fig[1,2],p;source=:value,vertical=id != 4)
    end
    return fig,ax,p
end

if abspath(PROGRAM_FILE) == @__FILE__
    for id in (1,3,4,5,6,7)
        f,ax,p = region(id)
        save5(f,"a$id")
    end
end
