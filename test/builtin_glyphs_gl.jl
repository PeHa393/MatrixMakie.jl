using GLMakie, MatrixMakie, Test
import CairoMakie
GLMakie.activate!()
include("phase6s_mix.jl")
include("phase6s_picks.jl")

@testset "Built-in glyphs on GL, picks and Cairo round trip" begin
    out=mkpath(joinpath(@__DIR__,"../notebooks/plan/figure","glyphs-gl-$(time_ns())"))
    @show out
    D=MatrixData(repeat([0.25 0.5 1.0],4,1))
    layout=MatrixLayout(D;colperm=[3,1,2])
    fig,ax,base=matrixplot(D;layout,glyph=Tile(),visible=false,encode=(color=:yellow,),
        matrixticks=false,axis=(limits=(0,3,0,4),),figure=(size=(480,640),figure_padding=0))
    hidedecorations!(ax)
    hidespines!(ax)
    calls=Ref(0)
    color=:value=>Scale(domain=(0,1))
    sector=matrixplot!(base;glyph=Sector(),mask=c->c.i==1,
        encode=(fraction=c->(calls[]+=1;c.value),color=color,strokewidth=5))
    bar=matrixplot!(sector;glyph=Bar(),mask=c->c.i==2,encode=(height=0.32,color=color,baselinewidth=4))
    stick=matrixplot!(sector;glyph=Lollipop(),mask=c->c.i==3,
        encode=(height=0.32,color=color,baselinewidth=2,linewidth=4))
    dial=matrixplot!(sector;glyph=Dial(),mask=c->c.i==4,encode=(arcwidth=4,linewidth=4,color=color))
    screen6s(fig) do screen
        frame()=Makie.colorbuffer(screen)
        function snapshot(name)
            img=copy(frame())
            save(joinpath(out,"glyphs-gl-$name.png"),img)
            save(joinpath(out,"glyphs-gl-$name.svg"),fig;backend=CairoMakie)
            @test Makie.getscreen(ax.scene)===screen && frame()==img
        end
        @test Tuple(ax.scene.viewport[].widths)==(480,640)
        @test frame()[60,220].r > 0.95
        sample6s(sector,1,1,-20,20,nothing)
        Makie.update!(base;visible=true)
        frame()
        sample6s(base,1,1,-20,20,Makie.Heatmap)
        sample6s(sector,1,1,18,20,Makie.Scatter)
        Makie.update!(base;visible=false)
        frame()
        sample6s(sector,1,1,18,20,Makie.Scatter)
        sample6s(sector,1,1,-64,0,Makie.Lines)
        sample6s(bar,2,2,0,25,Makie.Scatter)
        sample6s(bar,2,3,56,0,Makie.LineSegments)
        sample6s(stick,3,2,-32,0,Makie.LineSegments)
        sample6s(stick,3,2,0,24,Makie.LineSegments)
        sample6s(stick,3,2,0,51,Makie.Scatter)
        sample6s(dial,4,1,0,64,Makie.Lines)
        sample6s(dial,4,1,0,25,Makie.LineSegments)
        sample6s(dial,4,1,0,0,Makie.Scatter)
        sample6s(dial,4,1,25,0,nothing)
        snapshot("pick")
        ink()=count(c->c.r<0.9,frame()[400,367:393])
        dashed=ink()
        Makie.update!(stick;style=(glyph=(baselinestyle=:solid,),))
        @test 0 < dashed < ink()
        sample6s(stick,3,2,-26,0,Makie.LineSegments)
        Makie.update!(stick;encode=(height=0.32,baselinewidth=0,linewidth=4,color=color))
        frame()
        sample6s(stick,3,2,-26,0,nothing)
        for option in ((visible=false,), (visible=true,mask=Where(_->false)))
            Makie.update!(stick;option...)
            frame()
            sample6s(stick,3,2,0,51,nothing)
        end
        Makie.update!(stick;mask=c->c.i==3,style=(;),
            encode=(height=0.32,color=color,baselinewidth=2,linewidth=4))
        @test ink()==dashed
        sample6s(stick,3,2,-32,0,Makie.LineSegments)
        sample6s(stick,3,2,0,51,Makie.Scatter)
        Makie.update!(sector;pathmode=:flatten,colormap=:plasma)
        frame()
        @test calls[]==3
        sample6s(sector,1,1,18,20,Makie.Mesh)
        Makie.update!(sector;mask=Where(_->false))
        frame()
        sample6s(sector,1,1,18,20,nothing)
        Makie.update!(sector;mask=c->c.i==1)
        updatedata!(sector,repeat([0.75 0.25 1.0],4,1))
        frame()
        sample6s(sector,1,1,18,-20,Makie.Mesh)
        @test calls[]==9
        ext=Base.get_extension(MatrixMakie,:MatrixMakieGLExt)
        @test_throws "GL cannot stroke" ext.strategy(MatrixMakie.GlyphBatch(kind=:strokepath,mode=:path),:pending)
        snapshot("updated")
        delete!(ax,stick)
        frame()
        sample6s(base,3,2,0,51,nothing)
        deletematrix!(base)
    end
end
