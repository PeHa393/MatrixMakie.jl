if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
end
using GLMakie, MatrixMakie
import Makie
include("phase5_regions.jl")

threshold(t) = Upper & Where(c -> abs(c.value)>=t)

function star_chart()
    D = correlations()
    f,a,p = matrixplot(D;glyph=Bubble(),colormap=:RdBu,encode=bubble_area,
        figure=(size=(755,695),figure_padding=30),
        axis=(;tickstyle...,width=528,height=528,xaxisposition=:top,title="Strong correlations",
              titlealign=:left,subtitle="Stars mark |r| ≥ 0.70 in the upper triangle. Area shows |r|."))
    hidespines!(a)
    cb = matrixlegend(f[1,2],p;source=:value)
    stars = matrixplot!(p;glyph=Marker(:star5),encode=(color=:white,size=0.34),mask=threshold(0.7))
    return f,a,p,stars,cb
end

function switch!(a,stars,t,visible)
    Makie.update!(stars;mask=threshold(t),visible)
    a.subtitle = visible ? @sprintf("Stars mark |r| ≥ %.2f in the upper triangle. Area shows |r|.",t) :
                          "Star layer hidden. Area shows |r|."
end

function report(p)
    pos = mousecell(p)
    hit = pickcell(p)
    source = isnothing(hit) ? nothing : (typeof(hit.plot),hit.index,hit.cell.i,hit.cell.j,hit.cell.value)
    println("position=",isnothing(pos) ? nothing : (pos.i,pos.j,pos.value)," pick=",source)
    return hit
end

# Exercise the visible GLFW window, letting its normal event loop deliver pointer moves.
function move_to!(screen,a,xy)
    window = screen.glscreen
    _,h = GLMakie.GLFW.GetWindowSize(window)
    x,y = xy .* screen.scalefactor[]
    GLMakie.GLFW.SetCursorPos(window,round(x),round(h-y))
    GLMakie.pollevents(screen,Makie.BackendTick)
    @assert maximum(abs.(events(a).mouseposition[] .- xy)) < 1.5 (xy,events(a).mouseposition[])
    println("GLFW target=",xy," delivered=",events(a).mouseposition[])
end

function visible_demo(mixed=false; manual=false)
    if mixed
        f,a,p = region(7)
    else
        f,a,p,stars,_ = star_chart()
    end
    screen = display(GLMakie.Screen(visible=true,scalefactor=1,focus_on_show=true),f)
    listeners = [on(events(f).mousebutton) do event
        event.action == Mouse.press && report(p)
    end]
    if !mixed
        push!(listeners,on(events(f).keyboardbutton) do event
            event.action == Keyboard.press && event.key == Keyboard.space || return
            switch!(a,stars,occursin("0.70",a.subtitle[]) ? 0.8 : 0.7,true)
        end)
    end
    try
        sleep(0.4)
        Makie.colorbuffer(screen)
        println("GL ",pkgversion(GLMakie)," focus=",events(f).hasfocus[]," size=",size(f.scene)," scale=",screen.px_per_unit[],
                " viewport=",a.scene.viewport[])
        if manual
            println("Click a cell to inspect it. In the star chart press Space to change the threshold.")
            wait(screen)
        elseif !mixed
            move_to!(screen,a,cellcenter(p,2,5;space=:figure))
            @assert report(p).layer === stars
            for (t,v,owner) in ((0.8,true,p),(0.8,false,p),(0.8,true,p),(0.7,true,stars))
                switch!(a,stars,t,v)
                Makie.colorbuffer(screen)
                @assert report(p).layer === owner
            end
        else
            for zoom in (false,true)
                if zoom
                    xlims!(a,0,6)
                    ylims!(a,5,11)
                    Makie.colorbuffer(screen)
                end
                println("limits=",a.finallimits[])
                for ((x,y),id) in (((1.5,10.5),98),((1.93,10.5),0),((0.5,9.5),108))
                    xy = Makie.project(a.scene,Point2d(x,y)) .+ minimum(a.scene.viewport[])
                    if id == 108
                        # Locate ink in the first digit of "0.79" before moving the cursor.
                        xy = text_pixel(a,xy)
                    end
                    move_to!(screen,a,xy)
                    hit = report(p)
                    @assert (isnothing(hit) ? 0 : hit.cell.i+11(hit.cell.j-1)) == id
                    @assert mousecell(p).i == (id==108 ? 9 : 10)
                end
            end
        end
    finally
        foreach(off,listeners)
        GLMakie.destroy!(screen)
    end
end

function text_pixel(a,center)
    for dx in -19:-6, dy in -4:4
        xy = round.(center .+ Vec2d(dx,dy))
        plot,_ = Makie.pick(a.scene,xy)
        plot isa Makie.Text && return xy
    end
    error("no glyph ink at the mirror cell")
end

if abspath(PROGRAM_FILE) == @__FILE__
    visible_demo(false;manual="--manual" in ARGS)
    visible_demo(true;manual="--manual" in ARGS)
end
