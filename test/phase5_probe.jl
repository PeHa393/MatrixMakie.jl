using GLMakie, Test
import Makie

function native_probe()
    f = Figure(size=(620, 480))
    a = Axis(f[1,1], limits=(0,6,0,5))
    hidedecorations!(a)
    s = scatter!(a, [Point2f(1,4)], markersize=30)
    l = linesegments!(a, Point2f[(1,3),(2,3),(3,3),(4,3)], linewidth=8)
    t = text!(a, Point2f[(3,4),(5,4)], text=["HH", "X"], fontsize=42, align=(:center,:center))
    h = heatmap!(a, 0:3, 0:2, reshape(1:6,3,2))
    screen = display(GLMakie.Screen(visible=false), f)
    try
        Makie.colorbuffer(screen)
        @show VERSION pkgversion(GLMakie) pkgversion(Makie) screen.px_per_unit[] a.scene.viewport[]
        function probe(x,y)
            xy = Makie.project(a.scene, Point2f(x,y)) .+ Point2f(minimum(a.scene.viewport[]))
            plot, idx = Makie.pick(a.scene, xy)
            println((x,y), " ", xy, " ", typeof(plot), " ", idx)
            return plot, idx
        end
        @test probe(1,4) == (s,1)
        background, _ = probe(5,1)
        @test background isa Makie.Mesh || isnothing(background)
        @test probe(1.5,3) == (l,2)
        @test probe(3.5,3) == (l,4)
        for (x,k) in ((2.85,1), (3.15,2), (5,3))
            @test probe(x,4) == (t,k)
        end
        for i in 1:3, j in 1:2
            @test probe(i-0.5,j-0.5) == (h,i+3*(j-1))
        end
    finally
        GLMakie.destroy!(screen)
    end
end

@testset "5.4a native GL" native_probe()
