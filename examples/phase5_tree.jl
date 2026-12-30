if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
end
using MatrixMakie, CairoMakie
import Makie
include("phase5_common.jl")

# Original leaf ids are fixed outside the package. Internal nodes follow the leaves.
function merges(order)
    level = copy(order)
    edges = NTuple{3,Int}[]
    height = 0
    while length(level)>1
        height += 1
        parents = Int[]
        for k in 1:2:length(level)-1
            push!(edges,(level[k],level[k+1],height))
            push!(parents,length(order)+length(edges))
        end
        isodd(length(level)) && push!(parents,last(level))
        level = parents
    end
    return edges
end

function branches(centers,order,edges,top)
    nodes = Dict(id=>(x,0) for (id,x) in zip(order,centers))
    points = Point2d[]
    point(x,h) = top ? Point2d(x,h) : Point2d(-h,x)
    for (k,(i,j,h)) in enumerate(edges)
        x,u = nodes[i]
        y,v = nodes[j]
        push!(points,point(x,u),point(x,h),point(x,h),point(y,h),point(y,h),point(y,v))
        nodes[length(order)+k] = ((x+y)/2,h)
    end
    return points
end

function trees()
    D = correlations()
    f = Figure(size=(830,770),figure_padding=28)
    a = Axis(f[2,2];tickstyle...,xticklabelrotation=0,yaxisposition=:right,
             xautolimitmargin=(0,0),yautolimitmargin=(0,0))
    p = matrixplot!(a,D;layout=ordered(D),matrixticks=true,colormap=:RdBu,
                    gridvisible=true,gridcolor=:white,encode=(color=corr.color,))
    top = marginalaxis(f[1,2],p,:col)
    left = marginalaxis(f[2,1],p,:row)
    colsize!(f.layout,1,115)
    rowsize!(f.layout,1,115)
    colgap!(f.layout,5)
    rowgap!(f.layout,5)
    hidedecorations!.((top,left))
    hidespines!.((top,left,a))
    xlims!(left,-4.1,0)
    ylims!(top,0,4.1)
    g = Makie.ComputeGraph()
    for (dim,ax,order) in ((:col,top,q4),(:row,left,q5))
        vars = axisvars(p,dim)
        edges = merges(order)
        map!(g,[vars.centers,vars.perm],dim) do centers,perm
            branches(centers,perm,edges,dim == :col)
        end
        linesegments!(ax,g[dim];linewidth=1.8,color="#334B60")
    end
    return (;f,p,a,top,left,g)
end

if abspath(PROGRAM_FILE) == @__FILE__
    t = trees()
    save5(t.f,"c6-initial")
    D = correlations(true)
    updatedata!(t.p=>D;layout=ordered(D))
    save5(t.f,"c6-weighted")
    updatedata!(t.p=>D;layout=gapped(D))
    save5(t.f,"c6-gapped")
end
