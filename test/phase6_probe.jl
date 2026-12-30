using Test
import Makie
if abspath(PROGRAM_FILE) == @__FILE__
    if "--cairo" in ARGS
        using CairoMakie
    else
        using GLMakie
    end
    include("../examples/save4.jl")
end

function native6(gl)
    f = Figure(size=(660,440), figure_padding=0)
    a = Axis(f[1,1], limits=(0,6,0,4))
    hidedecorations!(a)
    hidespines!(a)
    line = lines!(a,Point2d[(0.5,3),(1.5,3.5),(2.5,3),(NaN,NaN),(3.5,3),(4.5,3.5),(5.5,3)];
                  color=[:red,:red,:red,:red,:blue,:blue,:blue],linewidth=8)
    polys = [Point2d[(x,0.5),(x+1,0.5),(x+1,1.5),(x,1.5)] for x in (0.5,2)]
    faces = Makie.GLTriangleFace[(1,2,3),(1,3,4),(5,6,7),(5,7,8)]
    surface = mesh!(a,Makie.GeometryBasics.Mesh(vcat(polys...),faces);
                    color=repeat([:red,:blue];inner=4),shading=Makie.NoShading)
    poly = poly!(a, [p .+ Ref(Vec2d(3,0)) for p in polys];color=[:red,:blue],strokewidth=0)
    marker = scatter!(a,[Point2d(3,2.25)];marker=Makie.Circle,markersize=40,color=:red,strokecolor=:blue,strokewidth=8)
    screen = gl ? display(GLMakie.Screen(visible=false),f) : nothing
    try
        img = gl ? Makie.colorbuffer(screen) : Makie.colorbuffer(f;px_per_unit=1)
        scale = gl ? screen.px_per_unit[] : 1
        @show VERSION pkgversion(Makie) scale a.scene.viewport[] a.finallimits[]
        gl && @show pkgversion(GLMakie) size(f.scene)
        gl || save4(img,"native";prefix="phase6")
        for (x,y,obj,ids,ink) in ((1,3.25,line,2:2,:red),(2,3.25,line,3:3,:red),
                (4,3.25,line,6:6,:blue),(5,3.25,line,7:7,:blue),(3,3,nothing,0:0,:white),
                (1.2,0.8,surface,3:3,:red),(0.8,1.2,surface,4:4,:red),
                (2.7,0.8,surface,7:7,:blue),(2.3,1.2,surface,8:8,:blue),
                (4,1,poly,1:4,:red),(5.5,1,poly,5:8,:blue),
                (3,2.25,marker,1:1,:red),(3+23/110,2.25,marker,1:1,:blue))
            xy = Makie.project(a.scene,Point2d(x,y)) .+ minimum(a.scene.viewport[])
            i,j = round.(Int,xy .* scale)
            @test RGBf(img[end-j,i]) ≈ RGBf(Makie.to_color(ink))
            gl || continue
            plot,k = Makie.pick(a.scene,xy)
            println("native ",xy," ",typeof(plot)," #",k," target=",typeof(obj)," visible=",isnothing(plot) ? false : plot.visible[])
            if isnothing(obj)
                @test plot !== line && plot !== surface && plot !== marker
            elseif obj === poly
                @test plot in Makie.collect_atomic_plots([poly]) && k in ids
            else
                @test plot === obj && k in ids
            end
        end
    finally
        gl && GLMakie.destroy!(screen)
    end
end

@testset "6.1c Native paths, fills and strokes" native6(!("--cairo" in ARGS))
