using Test, MatrixMakie
import Makie
using Makie: Point2d, BezierPath, EllipticalArc, MoveTo, CurveTo, ClosePath, LineTo

function distance6(q,a,b)
    d=b-a
    t=iszero(d) ? 0. : clamp(sum((q-a).*d)/sum(abs2,d),0,1)
    hypot((q-a-t*d)...)
end

@testset "6S physical error, endpoints and budgets" begin
    worst=0.0
    for radius in (23.2,17.6), ppu in (1,2,4,8), sign in (-1,1),
        sweep in (0,1e-8,π,1.4π,2π-1e-6,2π)
        r=radius*ppu
        arc=EllipticalArc(0,0,0.5,0.5,0,π/2,π/2+sign*sweep)
        # Makie 0.24 rejects a zero-sweep arc while constructing its bounding box.
        path=iszero(sweep) ? (;commands=[arc]) : BezierPath([arc])
        pts=MatrixMakie.flatten_path(path,2r)
        @test first(pts) ≈ Point2d(0,r) atol=1e-10
        @test last(pts) ≈ r*Point2d(cos(arc.a2),sin(arc.a2)) atol=1e-10
        @test all(i->pts[i]!=pts[i+1],1:length(pts)-1)
        for (a,b) in zip(pts,Iterators.drop(pts,1))
            err=r-hypot(((a+b)/2)...)
            worst=max(worst,err)
            @test err<=0.10000001
        end
        sweep==2π && sign==1 && println("radius=",r," segments=",length(pts)-1)
    end
    println("max circular sagitta=",worst)
    for curve in (EllipticalArc(0,0,1,0.25,0.7,0,1.65π),
                  CurveTo(2,1,-2,-1,0.05,0.01),CurveTo(1,2,-1,2,0.8,0.4))
        arc=curve isa EllipticalArc
        path=arc ? BezierPath([curve]) : BezierPath([MoveTo(0,0),curve])
        pts=MatrixMakie.flatten_path(path,180.)
        function error(t)
            pt=if arc
                x,y=cos(1.65π*t),0.25sin(1.65π*t)
                Point2d(x*cos(0.7)-y*sin(0.7),x*sin(0.7)+y*cos(0.7))
            else
                3t*(1-t)^2*curve.c1 + 3t^2*(1-t)*curve.c2 + t^3*curve.p
            end
            minimum(i->distance6(180pt,pts[i],pts[i+1]),1:length(pts)-1)
        end
        deviation=maximum(error,range(0,1;length=3001))
        println(typeof(curve)," segments=",length(pts)-1," worst=",deviation)
        @test deviation<=0.1
        @test pts[1] != pts[2] && pts[end] != pts[end-1]
    end
    @test_throws ArgumentError MatrixMakie.flatten_path(BezierPath([EllipticalArc(0,0,1,1,0,0,π)]),1e15)
end
