if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
end
using GLMakie
include("phase6_common.jl")
include("phase6_shapes.jl")
include("phase6_intervals.jl")

function visible6(intervals)
    D=intervals6()
    f,a,p = intervals ? interval_chart(;D,width=80) : shape_chart(stick6!)
    screen=display(GLMakie.Screen(visible=true,scalefactor=1,focus_on_show=true),f)
    function inspect(i,j,dx,dy,expected)
        xy=cellcenter(p,i,j;space=:figure) .+ Vec2d(dx,dy)
        window=screen.glscreen
        _,h=GLMakie.GLFW.GetWindowSize(window)
        x,y=xy .* screen.scalefactor[]
        GLMakie.GLFW.SetCursorPos(window,round(x),round(h-y))
        GLMakie.pollevents(screen,Makie.BackendTick)
        delivered=events(a).mouseposition[]
        hit=pickcell(p)
        pos=mousecell(p)
        println("GLFW ",xy," delivered ",delivered," expected ",expected,
                " actual ",isnothing(hit) ? nothing : (typeof(hit.plot),hit.index,hit.cell.i,hit.cell.j))
        @assert maximum(abs.(delivered .- xy))<1.5 && (pos.i,pos.j)==(i,j)
        if isnothing(expected)
            @assert isnothing(hit)
        else
            @assert hit.plot isa expected && hit.layer===p && (hit.cell.i,hit.cell.j)==(i,j)
        end
    end
    try
        sleep(0.4)
        Makie.colorbuffer(screen)
        println("GL ",pkgversion(GLMakie)," scale=",screen.px_per_unit[]," viewport=",a.scene.viewport[],
                " limits=",a.finallimits[]," focus=",events(f).hasfocus[])
        if intervals
            for (dx,dy) in ((-9,0),(-18,5),(18,5),(0,0))
                inspect(4,5,dx,dy,iszero(dx) ? Makie.Scatter : Makie.LineSegments)
            end
            U=copy(D.matrices.upper)
            U[4,5]=missing
            updatedata!(p;upper=U)
            Makie.colorbuffer(screen)
            inspect(4,5,0,0,nothing)
            Makie.update!(p;mask=Where(_->false))
            Makie.colorbuffer(screen)
            inspect(7,10,0,0,nothing)
            Makie.update!(p;mask=nothing)
            U[4,5]=8
            notifydata!(p,:upper)
            rejected6(p)
            Makie.colorbuffer(screen)
            inspect(4,5,0,0,Makie.Scatter)
        else
            for (i,s) in ((10,1),(2,-1))
                inspect(i,5,0,s*8,Makie.LineSegments)
                inspect(i,5,0,s*17,Makie.Scatter)
            end
        end
    finally
        GLMakie.destroy!(screen)
    end
end

if abspath(PROGRAM_FILE) == @__FILE__
    visible6(false)
    visible6(true)
end
