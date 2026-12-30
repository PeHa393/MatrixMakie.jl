using GLMakie, Test
import CairoMakie
GLMakie.activate!()
include("../examples/phase6s_paths.jl")
include("phase6s_mix.jl")
include("phase6s_picks.jl")
const GLPaths=Base.get_extension(MatrixMakie,:MatrixMakieGLExt)
const listeners6s=Makie.Observables.listeners
saveframe6s(screen,name)=save4(Makie.colorbuffer(screen),name;prefix="phase6s")

@testset "6S GL single-layer marker compatibility" mixed6s()

@testset "6S GL B1 actual vertices and modes" begin
    f,a,p=shape_chart(sector6s!;w=660,h=660)
    screen6s(f) do screen
        for mode in (:auto,:flatten,:path,:auto)
            Makie.update!(p;pathmode=mode)
            Makie.colorbuffer(screen)
            kind=mode===:path ? Makie.Scatter : Makie.Mesh
            println("B1 ",mode," ",only(p.plots).path_choice[]," scale=",screen.px_per_unit[])
            for i in (10,2)
                one=sample6s(p,i,5,12,9,kind)
                two=sample6s(p,i,5,-6,-14,kind)
                kind===Makie.Mesh && @test one.index!=two.index
                sample6s(p,i,5,-12,10,nothing)
            end
            sample6s(p,1,1,0,12,kind)
        end
        Makie.update!(p;mask=Where(_->false))
        Makie.colorbuffer(screen)
        sample6s(p,1,1,0,12,nothing)
        Makie.update!(p;mask=nothing)
        Makie.colorbuffer(screen)
        sample6s(p,1,1,0,12,Makie.Mesh)
    end
end

@testset "6S GL C2 projected bars and B7 stroke" begin
    D,L=weighted6()
    for (w,h) in ((600,360),(360,600))
        f,a,p=weighted_chart(D,L,false,w,h)
        screen6s(f) do screen
            @test Tuple(a.scene.viewport[].widths)==(w,h)
            for i in (1,2)
                sample6s(p,i,i,0,0.2h*D.rowweights[i]/15,Makie.Scatter)
            end
        end
    end
    f,a,p,key=dial_chart(dial6s!)
    screen6s(f) do screen
        for mode in (:auto,:flatten)
            Makie.update!(p;pathmode=mode)
            Makie.update!(key;cellsize=60)
            Makie.colorbuffer(screen)
            sample6s(p,10,5,0,24,Makie.Lines)
            sample6s(p,10,5,-12,0,nothing)
            sample6s(p,10,5,0,0,Makie.Scatter)
            sample6s(p,10,5,14cos(0.15π),14sin(0.15π),Makie.LineSegments)
            @test length(p.context[].picks)==3
        end
        Makie.update!(p;mask=Where(_->false))
        Makie.colorbuffer(screen)
        sample6s(p,10,5,0,24,nothing)
        Makie.update!(p;mask=nothing,style=(glyph=(color=:orange,),))
        D=correlations()
        updatedata!(p=>D;layout=MatrixLayout(D;rowperm=11:-1:1))
        Makie.colorbuffer(screen)
        sample6s(p,10,5,0,24,Makie.Lines)
        sample6s(p,10,5,0,0,Makie.Scatter)
        @test first(key.entries).label=="-1.0"
        @test_throws ArgumentError GLPaths.strategy(MatrixMakie.GlyphBatch(kind=:strokepath,mode=:path),:pending)
    end
end

@testset "6S GL shared budget and stable fallback" begin
    cap=GLPaths.budget[]
    GLPaths.budget[]=length(GLPaths.admitted)+1
    try
        f,a,p=plain6s(fill(0.212345,1,3),sector6s!;encode=signed6)
        q=matrixplot!(p,fill(0.312345,1,3);glyph=sector6s!,encode=signed6)
        screen6s(f) do screen
            @test only(p.plots).path_choice[]===:marker
            @test only(q.plots).path_choice[]===:budget
            n=length(Makie.get_texture_atlas().mapping)
            native=only(only(q.plots).plots)
            for u in (0.41,0.51,0.41,0.312345)
                updatedata!(q,fill(u,1,3))
                Makie.colorbuffer(screen)
                @test sample6s(q,1,2,12,12,Makie.Mesh).plot===native
                @test length(Makie.get_texture_atlas().mapping)==n
            end
            Makie.update!(q;visible=false)
            Makie.colorbuffer(screen)
            @test !native.visible[]
            sample6s(p,1,2,12,12,Makie.Scatter)
            @test_throws ArgumentError GLPaths.strategy(MatrixMakie.GlyphBatch(kind=:fillpath,
                paths=only(q.batches[]).paths,mode=:path),:pending)
            deletematrix!(p)
        end
    finally
        GLPaths.budget[]=cap
    end
end

@testset "6S GL Cairo round trip, invalidation and release" begin
    values=[0.7 0.25 1.0]
    f,a,p=plain6s(values,combined6s!;encode=signed6)
    q=matrixplot!(p,copy(values);glyph=Bubble(),encode=(size=0.1,color=:black),visible=false)
    screen6s(f) do screen
        ctx=p.context[]
        function frame()
            Makie.colorbuffer(screen)
            for j in 1:3
                sample6s(p,1,j,8,26,Makie.Scatter)
                sample6s(p,1,j,0,81,Makie.Lines)
            end
            sample6s(p,1,1,-20,20,nothing)
            sample6s(p,1,1,-79,0,nothing)
            @test Makie.getscreen(a.scene)===screen
        end
        state()=(Makie.current_backend(),a.finallimits[],copy(a.scene.plots),
                 Makie.collect_atomic_plots(p),length(listeners6s(screen.px_per_unit)),
                 length(listeners6s(a.scene.viewport)),q.visible[],p.visible[])
        for (suffix,A) in (("before",values),("updated",[0.15 0.9 0.5]))
            A===values || updatedata!(p,A)
            frame()
            before=state()
            saveframe6s(screen,"gl-$suffix")
            export6s(f,"roundtrip-$suffix")
            frame()
            @test state()==before
            println("roundtrip ",suffix," scale=",screen.px_per_unit[]," limits=",a.finallimits[],
                    " screens=",typeof.(a.scene.current_screens)," listeners=",before[5:6])
            suffix=="before" && saveframe6s(screen,"gl-after")
        end
        oldleaf=only(first(p.plots).plots)
        Makie.update!(p;pathmode=:flatten)
        Makie.colorbuffer(screen)
        @test isnothing(MatrixMakie.picked_cell(ctx,oldleaf,1))
        sample6s(p,1,1,8,26,Makie.Mesh)
        Makie.update!(p;pathmode=:auto)
        frame()
        old=p.binding[]
        @test_throws DimensionMismatch updatedata!(p,ones(1,4))
        @test p.binding[]===old
        frame()
        updatedata!(p,copy(old.data.value))
        @test p.binding[]!==old
        notifydata!(p,:value)
        frame()
        Makie.update!(p;encode=(r=c->c.value,color=:red))
        frame()
        Makie.update!(p;mask=c->c.j!=1)
        Makie.colorbuffer(screen)
        sample6s(p,1,1,8,26,nothing)
        Makie.update!(p;mask=nothing)
        frame()
        oldplot=only(first(p.plots).plots)
        subscriptions=length(listeners6s(screen.px_per_unit))
        delete!(a,p)
        @test length(listeners6s(screen.px_per_unit))==subscriptions-2
        @test !haskey(screen.cache,objectid(oldplot))
        @test isnothing(MatrixMakie.picked_cell(ctx,oldplot,1))
        r=matrixplot!(q;glyph=combined6s!,encode=signed6)
        Makie.colorbuffer(screen)
        sample6s(r,1,1,8,26,Makie.Scatter)
        deletematrix!(q)
        @test isempty(ctx.picks)
    end
end

@testset "6S GL D11 uncut arc, gap stroke and order" begin
    D=MatrixData([1 2 3;4 5 6])
    L=MatrixLayout(D;colgroups=[:a,:b,:b],colgap=0.2)
    f,a,p=matrixplot(D;layout=L,glyph=bridge6s!,encode=(curve=true,),mask=c->c.i==c.j==1,
                     axis=(width=640,height=300,),figure=(size=(800,440),))
    top=matrixplot!(p;glyph=pen->scatter!(pen,120,0;markersize=20,color=:orange),
                    mask=c->c.i==c.j==1,visible=false)
    screen6s(f) do screen
        for curve in (true,false,true)
            Makie.update!(p;encode=(;curve))
            Makie.update!(top;visible=false)
            Makie.colorbuffer(screen)
            sample6s(p,1,1,120,0,curve ? Makie.Lines : Makie.Scatter;position=nothing)
            sample6s(p,1,1,102,-45,Makie.Lines;position=nothing)
            sample6s(p,1,1,106,-45,nothing;position=nothing)
            if curve
                b=first(p.batches[])
                arc=first(b.paths)[1].commands[2]
                @test arc.c==(Point2d(120,-280)) && arc.r1==450 && arc.r2==280
                @test minimum(b.bounds[1])[1] <= -230 && maximum(b.bounds[1])[1] >= 670
                println("D11 scale=",screen.px_per_unit[]," local=",arc," width=",b.widths,
                    " bounds=",b.bounds," indices=",b.indices)
                saveframe6s(screen,"cross-cell")
                export6s(f,"cross-cell",("svg","pdf"))
            end
            Makie.update!(top;visible=true)
            Makie.colorbuffer(screen)
            sample6s(p,1,1,120,0,Makie.Scatter;owner=top,position=nothing)
            curve && saveframe6s(screen,"overlap")
            curve && export6s(f,"overlap",("svg","pdf"))
        end
    end
end
