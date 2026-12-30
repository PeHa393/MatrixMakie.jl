@testset "6.4a Theme precedence, outline units and missing colors" begin
    Makie.with_theme(MatrixPlot=(style=(glyph=(color=:orchid,strokewidth=3),),),
                     Axis=(xticklabelsize=19,)) do
        f=Figure()
        a=Axis(f[1,1];xticklabelsize=12)
        p=matrixplot!(a,[1 2];glyph=Bubble(),style=(glyph=(color=:orange,),))
        @test a.xticklabelsize[]==12 && p.glyph_style[].strokewidth==3
        spec=Layer(Marker(:diamond);style=(glyph=(color=:blue,),))
        q=matrixplot!(p,spec;encode=(color=:red,strokewidth=0))
        @test all(x->x.color===:red && x.strokewidth==0,q.encoded[].params)
        @test all(iszero,only(q.plots).strokewidth[])
        Makie.update!(q;encode=(;))
        @test q.glyph_style[].color===:blue && only(q.batches[]).widths==[3,3]
        Makie.update!(q;style=(glyph=(strokewidth=2px,),))
        @test q.glyph_style[].color===:orange && only(q.batches[]).widths==[2,2]
        delete!(a,p)
        r=matrixplot!(q;glyph=Bubble())
        @test r.glyph_style[].color===:orange && r.glyph_style[].strokewidth==3
        deletematrix!(q)
        f,a,p=matrixplot([1 2];glyph=Bubble())
        @test a.xticklabelsize[]==19 && p.glyph_style[].color===:orchid
        deletematrix!(p)
    end
    f,a,p=matrixplot([1 2];glyph=Bubble())
    @test p.glyph_style[].color===:steelblue && p.glyph_style[].strokewidth==0
    @test_throws "strokewidth" matrixplot!(p;glyph=Bubble(),encode=(strokewidth=-1,))
    @test_throws "colorrange" matrixplot!(p;glyph=Bubble(),encode=(strokecolor=c->c.value,))
    @test_throws "conflicts" matrixplot!(p;glyph=Bubble(),encode=(strokecolor=:value=>Scale(),),
                                         colorrange=(strokecolor=(0,5),))
    deletematrix!(p)
    f,a,p,fill,stroke=stroke_chart()
    render6(f)
    @test first(stroke.ticks[]) ≈ 0:1/6:1
    @test parse.(Float64,last(stroke.ticks[])) ≈ 10. .^ (0:-1:-6)
    @test [x.strokecolor for x in p.encoded[].params] ≈ [1,0,0.5,0.5,0,1]
    before=copy(only(p.plots).strokecolor[])
    old=p.marker_colors[],p.rules[],p.batch_indices[],fill.colormap[]
    cells=matrixlegend(f[2,1],p,GlyphLegend(;cells=[(1,1)]))
    samples=matrixlegend(f[2,2],p,GlyphLegend(;samples=[(strokecolor=1,strokewidth=8,color=0,)]))
    raw=matrixlegend(f[2,3],p,GlyphLegend(:value;values=[1],fixed=(p=1e-6,)))
    for cmap in (:plasma,:coolwarm)
        Makie.update!(p;colormap=(color=:viridis,strokecolor=cmap))
        @test stroke.colormap[]==cmap && (p.marker_colors[],p.rules[],p.batch_indices[],fill.colormap[])==old
        s=only(p.plots)
        @test (before==s.strokecolor[])==(cmap===:plasma)
        for key in (cells,samples,raw)
            @test only(only(only(key.entries).commands)[2].strokecolor)==first(s.strokecolor[])
        end
    end
    deletematrix!(p)
    D=(value=[1 missing 2 missing 3],stroke=[missing 1 2 missing 3],size=[1 1 1 1 missing])
    en=(color=:value=>Scale(),strokecolor=:stroke=>Scale(),size=c->c.data.size,
        strokewidth=c->c.j*px)
    f,a,p=matrixplot(D;glyph=Bubble(),encode=en)
    @test p.index_map[]==[3]
    old=p.rules[]
    Makie.update!(p;missingcolor=:orange)
    @test p.rules[]===old && p.index_map[]==1:4
    @test only(p.batches[]).widths==1:4
    @test all(==(Makie.to_color(:orange)),only(p.plots).strokecolor[][[1,4]])
    @test isnan.(p.marker_colors[])==[false,true,false,true]
    Makie.update!(p;missingcolor=nothing)
    @test p.index_map[]==[3]
    deletematrix!(p)
    f,a,p=matrixplot([-1 0 1 2];glyph=Bubble(),encode=(color=c->c.value,strokecolor=c->c.value,strokewidth=4),
        colorrange=(color=(-1,2),strokecolor=(0,1)),lowclip=(strokecolor=:red,),highclip=(strokecolor=:blue,))
    @test only(p.plots).strokecolor[][[1,4]]==Makie.to_color.([:red,:blue])
    deletematrix!(p)
end

@testset "D12 Uniform and varying marker strokes" begin
    f, a, p = matrixplot([1 2]; glyph=Bubble())
    @test only(p.plots).strokewidth[] === 0f0
    Makie.update!(p; encode=(strokewidth=c -> c.value,))
    @test only(p.plots).strokewidth[] == Float32[1, 2]
    updatedata!(p, [3 3])
    @test only(p.plots).strokewidth[] === 3f0
    Makie.update!(p; mask=Where(c -> false))
    @test only(p.plots).strokewidth[] === 0f0 && isempty(p.index_map[])
    Makie.update!(p; mask=nothing)
    @test only(p.plots).strokewidth[] === 3f0 && p.index_map[] == [1, 2]
    deletematrix!(p)
end
