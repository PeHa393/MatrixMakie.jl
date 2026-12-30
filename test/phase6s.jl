module Phase6S
using Test, CairoMakie
include("../examples/phase6s_paths.jl")
include("phase6s_precision.jl")
include("phase6s_baseline.jl")
const MM=MatrixMakie

function svg6s(f)
    io=IOBuffer()
    show(io,MIME"image/svg+xml"(),f;backend=CairoMakie)
    String(take!(io))
end

@testset "6S commands, layers, legend replay and errors" begin
    spec=Layer(combined6s!;pathmode=:flatten,encode=signed6)
    f,a,p=matrixplot([0.7 -0.7],spec)
    keys=[matrixlegend(f[1,i+1],p,s) for (i,s) in enumerate((
        GlyphLegend(:value;values=[0.7]),GlyphLegend(;cells=[(1,1)]),
        GlyphLegend(;samples=[(r=0.7,color=:steelblue4)])))]
    q=matrixplot!(p,[0.5 1.],spec;pathmode=:path)
    @test p.binding[]!==q.binding[]
    @test [b.mode for b in q.batches[]]==[:path,:auto]
    for mode in (:flatten,:auto,:path)
        Makie.update!(p;pathmode=mode)
        @test [b.mode for b in p.batches[]]==[mode,:auto]
        for key in keys
            fill,stroke=first.(only(key.entries).commands)
            @test (fill.mode,stroke.mode)==(mode,:auto)
            @test first(fill.paths)[1]==sector_path(0.7)
            @test only(stroke.widths)==2
        end
        @test occursin(r"\bC\b",svg6s(f))
        @test all(isempty(child.plots) for child in p.plots)
    end
    @test_throws ArgumentError Makie.update!(p;pathmode=:bad)
    @test_throws ArgumentError (p.pathmode=:bad)
    @test p.pathmode[]===:path
    @test_throws ArgumentError Layer(sector6s!;pathmode=:bad)
    @test_throws ArgumentError matrixplot!(p;pathmode=:bad)
    deletematrix!(p)
    @test all(k->isnothing(k.axis.parent),keys)
    pen=MM.legend_pen(40,40)
    @test_throws ArgumentError poly!(pen,dial_arc;color=:blue)
    @test_throws ArgumentError lines!(pen,dial_arc;color=:blue,pathmode=:x)
    @test_throws ArgumentError lines!(pen,dial_arc;color=:red,scale=NaN)
    @test_throws ArgumentError lines!(pen,dial_arc;color=:red,linewidth=Inf)
    bow=BezierPath([MoveTo(0,0),LineTo(1,1),LineTo(1,0),LineTo(0,1)])
    @test_throws ArgumentError lines!(pen,bow;color=:black)
    for cmds in ([MoveTo(0,0),LineTo(0,1),MoveTo(1,1),LineTo(1,0)],
                 [MoveTo(0,0),LineTo(1,1),LineTo(1,0),LineTo(0,1)],
                 [MoveTo(0,0),LineTo(NaN,1),LineTo(1,1)])
        @test_throws ArgumentError poly!(pen,BezierPath([cmds;ClosePath()]);color=:blue)
    end
    f,a,p=plain6s([true false],straight6s!;encode=(polygon=c->c.value,))
    @test length(first(p.batches[]).positions)==17
    @test occursin(r"\bC\b",svg6s(f))
    @test !occursin("<image",svg6s(f))
    Makie.update!(p;pathmode=:flatten)
    @test !occursin(r"\bC\b",svg6s(f))
end

@testset "6S fixed, encoded and constructed geometry" begin
    for source in (:fixed,:encoded,:local)
        pred,encode,draw=Ref(0),Ref(0),Ref(0)
        template=sector_path(0.5)
        mapping(c)=(encode[]+=1; (;v=source===:fixed ? template : source===:encoded ? sector_path(c.value) : c.value))
        function paint(pen;v)
            draw[]+=1
            poly!(pen,source===:local ? sector_path(v) : v;scale=0.8cs,color=(:red,0.6))
        end
        f,a,p=matrixplot([0.5 0.5 0.5];glyph=paint,mask=c->(pred[]+=1;c.j!=2),encode=mapping,
            axis=(width=360,height=120,limits=(0,3,0,1)),matrixticks=false)
        @test (pred[],encode[],draw[])==(3,2,2)
        svg6s(f)
        start=draw[]
        a.width=300
        svg6s(f)
        @test (pred[],encode[],draw[])==(3,2,start+2)
        @test p.indices[]==[1,3]
        @test all(c->c≈RGBAf(1,0,0,0.6),only(p.batches[]).colors)
        start=draw[]
        Makie.update!(p;pathmode=:flatten)
        @test draw[]==start+2
        @test (pred[],encode[])==(3,2)
        deletematrix!(p)
    end
end

@testset "6S B2 bar samples, zero, offset and order" begin
    f,a,p=shape_chart(bar6!)
    key=matrixlegend(f[1,2],p,GlyphLegend(:value;values=[-0.7,0.,0.7]))
    for side in (40,60)
        Makie.update!(key;cellsize=side)
        for (r,e) in zip((-0.7,0.,0.7),key.entries)
            @test last(e.commands)[1].kind===:line
            if iszero(r)
                @test length(e.commands)==1
            else
                bar=first(e.commands)[1]
                @test only(bar.positions) ≈ Point2d(0,0.2r*side)
                @test only(bar.diameters) ≈ Vec2f(0.6side,0.28side)
            end
        end
    end
    pen=MM.legend_pen(60,60)
    poly!(pen,Rect2d(50,-2,20,18);color=:red)
    @test only(only(pen.batches).positions)==Point2d(60,7)
    @test only(only(pen.batches).diameters)==Vec2f(20,18)
    deletematrix!(p)
end

@testset "6S B1 projections, seam, sign and sweep" begin
    for (w,h) in ((58,60),(84,44))
        f,a,p=shape_chart(sector6s!;w=11w,h=11h)
        for unit in (1,2,4)
            img=Makie.colorbuffer(f;px_per_unit=unit)
            b=only(p.batches[])
            @test b.indices==1:121
            @test isempty(only(p.plots).plots)
            for (k,r) in enumerate(vec(R))
                i,j=Tuple(CartesianIndices(R)[k])
                path,s=b.paths[k]
                arc=path.commands[2]
                @test s*unit/2 ≈ 0.4min(w,h)*unit atol=0.001
                @test arc.a1-arc.a2 ≈ 2π*abs(r)
                center=cellcenter(p,i,j;space=:figure)
                function pixel(t,rad)
                    x,y=floor.(Int,unit.*(center .+ rad*s .* sincos(t)))
                    return RGBf(img[end-y,x+1])
                end
                ink=RGBf(Makie.to_color(r>0 ? :steelblue4 : :firebrick3))
                @test pixel(π*abs(r),0.34) ≈ ink atol=0.012
                @test pixel(π*abs(r),0.56) ≈ RGBf(1,1,1) atol=0.012
                if r==1
                    @test pixel(0,0.32) ≈ ink atol=0.012
                else
                    @test pixel(π*(1+abs(r)),0.36) ≈ RGBf(1,1,1) atol=0.012
                end
            end
        end
        deletematrix!(p)
    end
    f,a,p=plain6s([0.7 0.06],sector6s!;encode=signed6)
    for mode in (:path,:flatten,:auto)
        Makie.update!(p;pathmode=mode)
        @test occursin(r"\bC\b",svg6s(f))==(mode!==:flatten)
        updatedata!(p,[missing 0.])
        @test isempty(p.index_map[])
        updatedata!(p,[0.7 0.06])
        @test [rad2deg(π/2-x[1].commands[2].a2) for x in only(p.batches[]).paths] ≈ [252,21.6]
    end
end

@testset "6S B7 dials and legend geometry" begin
    f,a,p,key=dial_chart(dial6s!)
    @test [b.kind for b in p.batches[]]==[:strokepath,:line,:scatter]
    for side in (40,60)
        Makie.update!(key;cellsize=side)
        for (i,e) in enumerate(key.entries)
            arc,hand,dot=first.(e.commands)
            @test e.params.angle ≈ π*(5-i)/4
            @test only(arc.paths)==(dial_arc,0.8side)
            @test only(arc.widths)==1.5
            @test last(hand.positions) ≈ 0.34side*Point2d(cos(e.params.angle),sin(e.params.angle))
            @test only(dot.positions)==Point2d(0)
        end
    end
    Makie.update!(key;spec=GlyphLegend(;cells=[(2,5)],index=:original))
    D=correlations()
    updatedata!(p=>D;layout=MatrixLayout(D;rowperm=11:-1:1))
    @test only(key.entries).params.angle ≈ 0.85π
    Makie.update!(p;mask=Where(_->false),style=(glyph=(color=:red,),),pathmode=:flatten)
    @test only(key.entries).params.color===:red && isempty(p.index_map[])
    Makie.update!(key;spec=GlyphLegend(;samples=[(angle=0.,)]))
    @test first(only(key.entries).commands)[1].mode===:flatten
    @test only(key.entries).params.angle==0
    deletematrix!(p)
end
end
