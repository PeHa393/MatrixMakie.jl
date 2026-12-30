module BuiltinGlyphTests
using Test, MatrixMakie
import CairoMakie, Makie
const MM = MatrixMakie
const auto = Makie.automatic
const blue = Makie.to_color(:steelblue)
const gray = Makie.to_color(:gray45)

@testset "Built-in constructors, defaults and channels" begin
    types = (Bubble, Tile, Marker, NumberGlyph, Sector, Bar, Lollipop, Dial)
    @test Set(Base.uniontypes(MM.BuiltinGlyph)) == Set(types)
    @test !Base.isexported(MM, :BuiltinGlyph)
    for T in types
        @test Base.isexported(MM, nameof(T)) && Base.Docs.hasdoc(MM, nameof(T))
        glyph = T === Marker ? T(:star5) : T()
        @test glyph isa MM.BuiltinGlyph && !isempty(MM.defaults(glyph))
    end
    @test MM.defaults(Sector()) == (fraction=1.0, radius=0.4, startangle=π/2, clockwise=true,
        color=:steelblue, strokecolor=auto, strokewidth=1)
    @test MM.defaults(Bar()) == (direction=:y, height=0.4, width=0.6, color=:steelblue,
        strokecolor=:black, strokewidth=0, baselinecolor=:gray45, baselinewidth=1,
        baselinelength=0.86, baselinestyle=:solid)
    @test MM.defaults(Lollipop()) == (direction=:y, height=0.4, dotsize=0.14, marker=Makie.Circle,
        color=:steelblue, linecolor=auto, linewidth=2, strokecolor=:black, strokewidth=0,
        baselinecolor=:gray45, baselinewidth=1, baselinelength=0.43, baselinestyle=:dash)
    @test MM.defaults(Dial()) == (angle=π/2, radius=0.4, startangle=0, endangle=π, arccolor=:gray65,
        arcwidth=1.5, needleratio=0.85, color=:steelblue4, linewidth=2.5, dotsize=0.09)
    for g in (Sector(), Bar(), Lollipop(), Dial())
        style = MM.glyph_defaults(g, (color=:red,), (glyph=(color=:green,),))
        @test style.color === :green
        @test MM.glyph_defaults(g, (color=:red,), (;)).color === :red
        @test MM.cell_parameters((color=:blue,), style, nothing).color === :blue
        @test_throws "colour" MM.glyph_defaults(g, (;), (glyph=(colour=:black,),))
        @test_throws "horizontal" MM.check_channels(g, (horizontal=true,))
        @test MM.explicit_channels(g, c -> nothing, nothing) === nothing
        @test MM.explicit_channels(g, c -> (color=c,), :red) == (color=:red,)
        @test_throws "size" MM.explicit_channels(g, c -> (size=1,), nothing)
    end
    @test_throws "width" MM.check_channels(Lollipop(), (width=0.7,))
    @test_throws "marker" MM.check_channels(Bar(), (marker=:rect,))
end

@testset "Mixed continuous colors and line styles" begin
    f, a, p = matrixplot([0.25 0.75]; glyph=Bubble(), encode=(color=:value=>Scale(domain=(0,1)),))
    pen = MM.legend_pen(100,60)
    pen.index = 7
    for (style,c) in ((:dash,:gray45),(:solid,0.25))
        Makie.linesegments!(pen,[(-10,0),(10,0)];color=c,linestyle=style)
    end
    pen.stage = 0
    pen.center = Makie.Point2d(100,0)
    pen.index = 9
    Makie.linesegments!(pen,[(-10,0),(10,0)];color=:gray45)
    dash, solid = pen.batches
    @test dash.indices==[7] && solid.indices==[7,9]
    palette = (p.marker_colorrange[],p.fill_map[],p.fill_low[],p.fill_high[])
    args = MM.render_batch(solid, Makie.Circle, Lollipop(), p.rules[], palette, p.stroke_palette[])
    @test args.linestyle === nothing && args.linewidth == ones(4)
    @test args.color[3:4]==[gray,gray] && args.color[1]==args.color[2]!=gray
    @test args.color[1:2:4] == MM.plot_colors(nothing,solid.colors,nothing,palette...)
    @test eltype(args.color) == Makie.RGBAf
    @test MM.render_batch(dash,Makie.Circle,Lollipop(),p.rules[],palette,p.stroke_palette[]).linestyle === :dash
    deletematrix!(p)
end

function localglyph(glyph, w=100, h=60; kwargs...)
    pen = MM.legend_pen(w, h)
    MM.draw!(pen, glyph, merge(MM.defaults(glyph), (; kwargs...)))
    return pen.batches
end
kinds(batches) = getproperty.(batches, :kind)
path(b) = only(b.paths)[1].commands
diameter(b) = only(b.paths)[2]

@testset "Projected signed axes, zero and explicit units" begin
    for (w,h) in ((100,60),(60,100)), direction in (:x,:y), height in (-0.4,0.4)
        x = direction === :x
        axis, cross = x ? (w,h) : (h,w)
        along = Makie.Vec2d(x, !x)
        tip = height*axis*along
        bar, base = localglyph(Bar(),w,h; direction,height)
        @test only(bar.positions) ≈ tip/2 atol=0.001
        @test only(bar.diameters) ≈ abs.(tip)+0.6cross*reverse(along) atol=0.001
        dash, stem, dot = localglyph(Lollipop(),w,h; direction,height)
        @test dash.linestyle === :dash && base.linestyle === stem.linestyle === :solid
        for (b, len) in ((base,0.86cross),(dash,0.43cross))
            @test b.positions ≈ [-len/2*reverse(along),len/2*reverse(along)] atol=0.001
            @test only(b.widths)==1 && only(b.colors)==gray
        end
        @test stem.positions ≈ [Makie.Point2d(0),tip] atol=0.001
        @test only(dot.positions) ≈ tip atol=0.001
        @test only(dot.diameters) ≈ Makie.Vec2f(8.4) atol=0.001
        @test only(stem.colors)==only(dot.colors)==blue
    end
    @test kinds(localglyph(Bar();height=0)) == [:line]
    @test isempty(localglyph(Bar();height=0,baselinewidth=0))
    @test kinds(localglyph(Lollipop();height=0)) == [:line,:scatter]
    @test kinds(localglyph(Lollipop();height=0,baselinewidth=0)) == [:scatter]
    @test kinds(localglyph(Lollipop();baselinewidth=0)) == [:line,:scatter]
    bar, base = localglyph(Bar();height=-15px,width=0.5ch,direction=:x,strokewidth=2px,
                           baselinelength=18px,baselinestyle=:dash)
    @test only(bar.diameters) == Makie.Vec2f(15,30) && only(bar.widths)==2
    @test base.linestyle === :dash && last(base.positions)[2]==9
    for (g,key) in ((Bar(),:width),(Bar(),:strokewidth),(Lollipop(),:dotsize),
                    (Lollipop(),:baselinelength),(Lollipop(),:linewidth),(Bar(),:baselinewidth),
                    (Sector(),:radius),(Sector(),:strokewidth),(Dial(),:arcwidth),
                    (Dial(),:needleratio),(Dial(),:radius),(Dial(),:linewidth),(Dial(),:dotsize))
        @test_throws string(key) localglyph(g; key => -1)
    end
    @test_throws "direction" localglyph(Bar();direction=:z)
    @test_throws "linestyle" localglyph(Lollipop();baselinestyle=:other)
end

@testset "Circular paths and independent outlines" begin
    @test isempty(localglyph(Sector();fraction=0,strokewidth=0))
    @test kinds(localglyph(Sector();fraction=0)) == [:strokepath]
    @test kinds(localglyph(Sector();strokewidth=0)) == [:fillpath]
    for fraction in (0.25,0.85,1.0), clockwise in (true,false), startangle in (π/2,2.19)
        fill, ring = localglyph(Sector();fraction,clockwise,startangle,color=(:red,0.6),strokecolor=:blue)
        @test fill.kind === :fillpath && ring.kind === :strokepath
        @test only(fill.colors) ≈ Makie.RGBAf(1,0,0,0.6) && only(ring.colors)==Makie.to_color(:blue)
        @test diameter(fill)==diameter(ring)==48
        cmds = path(fill)
        @test last(cmds) isa Makie.ClosePath
        @test abs(path(ring)[2].a2-path(ring)[2].a1) ≈ 2π
        @test first(path(ring)).p ≈ Makie.point_at_angle(path(ring)[2],path(ring)[2].a1)
        if fraction == 1
            pts = MM.flatten_path(only(fill.paths)...)
            @test first(pts)==last(pts) && all(pt -> hypot(pt...) ≈ 24, pts)
        else
            @test first(cmds).p == Makie.Point2d(0)
            @test cmds[2].a1 ≈ startangle
            @test cmds[2].a2 ≈ startangle + (clockwise ? -1 : 1)*2π*fraction atol=1e-12
        end
    end
    for value in (-0.1,1.1)
        @test_throws "fraction" localglyph(Sector();fraction=value)
    end
    for angle in (π,π/2,0), r in (0.4,0.3)
        arc, needle, center = localglyph(Dial();angle,radius=r)
        @test last(path(arc)) isa Makie.EllipticalArc && diameter(arc) ≈ 120r
        @test last(needle.positions) ≈ 60r*0.85*Makie.Vec2d(cos(angle),sin(angle)) atol=0.001
        @test only(center.positions)==Makie.Point2d(0) && center.colors==needle.colors
        @test only(center.diameters) ≈ Makie.Vec2f(5.4) atol=0.001
    end
end

@testset "Layers, styles, mappings and legend samples" begin
    values = [-1.0 0 0.5]
    signcolor = Source(:value,sign)=>Levels(-1=>:red,0=>:gray50,1=>:blue)
    extent = :value=>Scale(domain=(-1,1),range=(-0.4,0.4))
    levels = :value=>Bins([0.0],[:x,:y])
    configs = ((Sector(),(fraction=Source(:value,abs)=>Scale(domain=(0,1)),color=signcolor)),
               (Bar(),(direction=levels,height=extent,color=signcolor)),
               (Lollipop(),(direction=levels,height=extent,color=signcolor)),
               (Dial(),(angle=:value=>Scale(domain=(-1,1),range=(π,0)),color=signcolor)))
    for (g,encode) in configs
        f,a,p = matrixplot(values,Layer(g;encode))
        @test p.encoded[].cells==vec(collect(CartesianIndices(values)))
        @test first(p.encoded[].params).color===:red
        q=matrixplot!(p;glyph=g,mask=Where(c->false))
        @test isempty(q.index_map[])
        Makie.update!(q;mask=nothing)
        @test all(==(MM.defaults(g)),q.encoded[].params)
        Makie.update!(q;encode=c->c.j==1 ? (color=:purple,) : nothing)
        @test unique(q.index_map[])==[1] && only(q.encoded[].params).color===:purple
        params=first(p.encoded[].params)
        specs=(GlyphLegend(:value;values=[-1]),GlyphLegend(;cells=[(1,1)]),GlyphLegend(;samples=[params]))
        for (i,spec) in enumerate(specs)
            key=matrixlegend(f[1,i+1],p,spec;cellsize=40)
            @test only(key.entries).params==params
            @test kinds(first.(only(key.entries).commands)) == kinds(localglyph(g,40,40;params...))
            Makie.update!(key;cellsize=60)
            @test key.cellsize==60 && only(key.entries).params==params
        end
        bad = g isa Sector ? :fraction : g isa Dial ? :angle : :height
        Makie.update!(q;encode=(;bad=>missing),missingcolor=:red)
        @test isempty(q.index_map[])
        deletematrix!(p)
    end
    f,a,p=matrixplot(values;glyph=Bar(),style=(glyph=(height=0.2,color=:orange,),))
    q=matrixplot!(p,Layer(Lollipop();style=(glyph=(color=:green,),));encode=(height=0.3,))
    @test first(q.encoded[].params).color===:green && first(q.encoded[].params).height==0.3
    Makie.update!(q;encode=(;),style=(;))
    @test first(q.encoded[].params).height==0.2 && first(q.encoded[].params).color===:orange
    @test_throws "baselinestyle" matrixplot!(p;glyph=Dial(),encode=(baselinestyle=:solid,))
    deletematrix!(p)
end

@testset "Concrete auxiliaries, automatic colors, independent stroke palette" begin
    A = [-1.0 0.25 2.0 missing]
    scale = :value=>Scale(domain=(0,1),outside=:extend)
    fill = (color=scale,)
    palettes = (color=:viridis,strokecolor=:plasma)
    f,a,p = matrixplot(A;glyph=Sector(),encode=fill,colormap=palettes,
        lowclip=(color=(:red,0.5),),highclip=(color=:blue,),missingcolor=:orange)
    key = matrixlegend(f[1,2],p,GlyphLegend(;cells=[(1,j) for j in 1:4]))
    fillbar = matrixlegend(f[1,3],p;channel=:color)
    function checklegend(plot,view)
        for (i,e) in enumerate(view.entries), (j,(_,args)) in enumerate(e.commands)
            stride = haskey(args,:linestyle) ? 2 : 1
            @test args.color[1] == plot.plots[j].color[][1+(i-1)*stride]
        end
    end
    @test p.plots[1].color[] == p.plots[2].color[]
    @test p.plots[1].color[][[1,3,4]] == Makie.to_color.([(:red,0.5),:blue,:orange])
    @test all(q -> eltype(q.color[]) == Makie.RGBAf,p.plots)
    checklegend(p,key)
    primary = copy(first(p.plots).color[])
    Makie.update!(p;encode=(color=scale,strokecolor=scale))
    stroke = matrixlegend(f[1,4],p;channel=:strokecolor)
    @test stroke.colormap[]===:plasma && fillbar.colormap[]===:viridis
    rings = copy(last(p.plots).color[])
    @test rings != primary
    Makie.update!(p;colormap=(color=:viridis,strokecolor=:inferno))
    @test first(p.plots).color[]==primary && last(p.plots).color[]!=rings
    @test stroke.colormap[]===:inferno
    checklegend(p,key)
    Makie.update!(p;encode=fill)
    @test p.plots[1].color[]==p.plots[2].color[]==primary
    q = matrixplot!(p;glyph=Lollipop(),encode=fill,missingcolor=:orange,
                    lowclip=(:red,0.5),highclip=:blue)
    key2 = matrixlegend(f[1,5],q,GlyphLegend(;cells=[(1,j) for j in 1:4]))
    @test q.plots[2].color[][1:2:end]==q.plots[3].color[]==primary
    for linecolor in (:green,auto)
        Makie.update!(q;encode=(color=scale,linecolor=linecolor),colormap=:plasma)
        @test all(==(gray),first(q.plots).color[])
        dots = last(q.plots).color[]
        @test dots != primary
        @test q.plots[2].color[][1:2:end]==(linecolor===auto ? dots : Base.fill(Makie.to_color(:green),4))
        checklegend(q,key2)
    end
    for (g,k) in ((Bar(),:baselinecolor),(Lollipop(),:linecolor),(Dial(),:arccolor))
        r = matrixplot!(p;glyph=g,encode=(; k=>missing))
        @test isempty(r.index_map[])
        Makie.update!(r;missingcolor=:orange)
        @test any(b->all(==(Makie.to_color(:orange)),b.colors),r.batches[])
        @test_throws string(k) matrixplot!(p;glyph=g,encode=(; k=>0.3))
    end
    deletematrix!(p)
end

@testset "Weighted axes, updates, callbacks and recoverable batches" begin
    D=MatrixData(reshape([-0.5,0.5],2,1);rowdata=(dir=[:x,:y],),rowweights=[1,2])
    checks, calls=Ref(0),Ref(0)
    mask=Where(c->(checks[]+=1;true))
    encode=(height=c->(calls[]+=1;c.value*0.8),direction=c->c.rowdata.dir)
    f,a,p=matrixplot(D;glyph=Lollipop(),mask,encode,axis=(width=100,height=180,limits=(0,1,0,3)))
    Makie.colorbuffer(f)
    @test (checks[],calls[])==(2,2)
    @test_throws "rowdata" MM.legend_channels(p,GlyphLegend(:value;values=[0.5]))
    key=matrixlegend(f[1,2],p,GlyphLegend(;cells=[(1,1)],index=:original))
    @test calls[]==4
    function verify(direction,style)
        entry=only(key.entries)
        @test entry.params.direction===direction && entry.params.baselinestyle===style
        @test first(entry.commands)[1].linestyle===style
        @test first(p.batches[]).linestyle===style
        @test p.batch_indices[][1]==repeat(first(p.batches[]).indices,inner=2)
        @test isnothing(first(p.plots).linestyle[]) == (style===:solid)
    end
    verify(:x,:dash)
    @test last(p.batches[]).diameters≈[Makie.Vec2f(8.4),Makie.Vec2f(14)] atol=0.001
    Makie.update!(p;style=(glyph=(baselinestyle=:solid,),))
    verify(:x,:solid)
    Makie.update!(p;style=(glyph=(baselinewidth=0,),))
    @test kinds(p.batches[])==[:line,:scatter] && length(only(key.entries).commands)==2
    Makie.update!(p;style=(;))
    verify(:x,:dash)
    Makie.update!(key;cellsize=60)
    Makie.update!(p;colormap=:plasma,pathmode=:flatten)
    @test (checks[],calls[])==(2,4)
    for (i,update) in enumerate((()->updatedata!(p,copy(D.value)),()->notifydata!(p,:value),
            ()->updatemeta!(p;rowdata=(dir=[:y,:x],)),()->begin
                p.metadata[].values.rowdata.dir[1]=:x
                notifymeta!(p;rowdata=(:dir,))
            end,()->updatedata!(p=>D;layout=MatrixLayout(D;rowperm=[2,1]))))
        update()
        @test (checks[],calls[])==(2+2i,4+3i)
        verify(i==3 ? :y : :x,:dash)
    end
    @test first(p.batches[]).indices==[2,1]
    Makie.update!(p;mask=Where(_->false))
    @test isempty(p.index_map[]) && all(isempty,p.batch_indices[])
    Makie.update!(p;mask)
    verify(:x,:dash)
    Makie.update!(p;encode=(;encode...,baselinestyle=c->c.i==1 ? :solid : :dash,
                           baselinewidth=c->c.i+1))
    @test any(b->b.linestyle===:dash && b.widths==[3],p.batches[])
    @test any(b -> b.linestyle===:solid && (1,2,gray) in zip(b.indices,b.widths,b.colors),p.batches[])
    @test only(key.entries).params.baselinestyle===:solid
    deletematrix!(p)
end

@testset "Sector gaps, zoom and path modes" begin
    f,a,p=matrixplot([0.25 1.0];glyph=Tile(),encode=(color=:yellow,),matrixticks=false,
        figure=(size=(240,120),figure_padding=0),axis=(limits=(0,2,0,1),))
    Makie.hidedecorations!(a)
    Makie.hidespines!(a)
    calls=Ref(0)
    q=matrixplot!(p;glyph=Sector(),encode=(fraction=c->(calls[]+=1;c.value),
                                         color=:red,strokecolor=:blue,strokewidth=3))
    for mode in (:path,:flatten,:auto)
        Makie.update!(q;pathmode=mode)
        frame=Makie.colorbuffer(f;px_per_unit=1)
        @test frame[40,40]==Makie.to_color(:yellow)
        @test frame[40,80]==frame[40,180]==Makie.to_color(:red)
        @test frame[60,80]!=Makie.to_color(:blue)
        @test all(b->b.mode==mode,q.batches[])
    end
    Makie.limits!(a,0,1,0,0.5)
    @test first(q.batches[]).paths[1][2] ≈ 192
    @test all(==(3),last(q.batches[]).widths) && calls[]==2
    deletematrix!(p)
end

@testset "Exact, bounded sector path reuse" begin
    cache=Dict{Tuple{Float64,Float64,Bool},Makie.BezierPath}()
    path=MM.sector_path(0.3,π/2,true,cache)
    @test MM.sector_path(0.3,π/2,true,cache)===path
    for args in ((0.3,π/2,false),(0.3,0.1,true),(nextfloat(0.3),π/2,true))
        @test MM.sector_path(args...,cache)!=path
    end
    for i in 1:120
        @test MM.sector_path(i/121,0.0,true,cache)==MM.sector_path(i/121,0.0,true)
    end
    @test length(cache)==64 && MM.sector_path(0.3,π/2,true,cache)===path
    @test diameter(first(localglyph(Sector(),58,60)))==0.8*58
end
end
