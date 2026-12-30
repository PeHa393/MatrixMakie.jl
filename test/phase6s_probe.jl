using GLMakie, Test
import CairoMakie, Makie
include("../examples/save4.jl")
include("phase6s_mix.jl")

function native6s()
    GLMakie.activate!()
    @show VERSION pkgversion(Makie) pkgversion(GLMakie) pkgversion(CairoMakie)
    path=wedge6(0.7)
    arc=Makie.BezierPath([Makie.EllipticalArc(0,0,0.5,0.5,0,0,π)])
    for (name,draw,arg) in (("single",poly!,path),("array",poly!,[path]),
            ("points",poly!,[Point2d[(0,0),(0.5,0),(0,0.5)]]),("open",lines!,arc))
        f=Figure(size=(200,200),figure_padding=0)
        a=Axis(f[1,1],limits=(-1,1,-1,1))
        hidedecorations!(a)
        hidespines!(a)
        p=try
            name=="open" ? draw(a,arg;color=:steelblue4,linewidth=4) : draw(a,arg;color=:steelblue4)
        catch err
            println(name," ",typeof(err)," ",first(sprint(showerror,err),300))
            name=="array" || rethrow()
            continue
        end
        screen6s(f) do screen
            xy=name=="open" ? (100,150) : (115,115)
            function hit()
                plot,k=Makie.pick(a.scene,xy)
                println(name," ",xy," ",typeof(plot)," #",k)
                plot in Makie.collect_atomic_plots([p])
            end
            @test hit()
            io=IOBuffer()
            show(io,MIME"image/svg+xml"(),f;backend=CairoMakie)
            svg=String(take!(io))
            curves=count(r"\bC\b",svg)
            images=count("<image",svg)
            println(name," curves=",curves," images=",images)
            @test images==0
            @test (curves>0)==(name in ("single","array"))
            Makie.colorbuffer(screen)
            @test hit()
        end
    end
    paths(k)=[wedge6(0.041+i/100+k/1000) for i in 1:24]
    f=Figure(size=(720,120))
    a=Axis(f[1,1],limits=(0,25,0,2))
    s=scatter!(a,1:24,ones(24);marker=paths(1),markersize=22)
    screen6s(f) do screen
        atlas=Makie.get_texture_atlas()
        start=length(atlas.mapping)
        for k in (1,2,3,4,1,2)
            Makie.update!(s;marker=paths(k))
            Makie.colorbuffer(screen)
            delta=length(atlas.mapping)-start
            println("direct marker k=",k," delta=",delta)
            @test delta<=72
        end
    end
end

@testset "6S native backends" native6s()
