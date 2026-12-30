module LegendLayouts

using Test, CairoMakie, MatrixMakie
include("../examples/coastal_wind.jl")

listeners(x) = length(Makie.Observables.listeners(x))
subscriptions(ax) = (listeners(ax.scene.viewport), listeners(ax.finallimits),
                     length(ax.scene.compute.viewport.parent.dependents))
snapshot(p) = (copy(p.context[].axis.parent.content), subscriptions(p.context[].axis),
               listeners(p.attributes.onchange),
               listeners(Makie.ComputePipeline.get_observable!(p.rules)))
wind = (angle=c -> c.data.angle, color=c -> c.value >= 8.3 ? :white : "#075672")
directions = deg2rad.([90, 0, -90, 180])
calm = (value=5.0,)

@testset "M1 independent inputs and old dispatch" begin
    D = MatrixData(value=[1 4 9], angle=[0.0 π/2 π])
    f, ax, heat = matrixplot(D; layout=MatrixLayout(D; colperm=[3, 2, 1]),
        encode=(color=:value => Scale(domain=(1, 13)),))
    cb = matrixlegend(f[1,2], heat; source=:value, values=[1,3,13])
    @test cb isa Colorbar && cb.ticks[] == ([0, 1/6, 1], ["1","3","13"])
    @test matrixlegend(f[1,3], heat, Makie.automatic) isa Colorbar
    arrows = matrixplot!(heat; glyph=wind_arrow!, encode=wind)
    for (speed, color) in ((5.0,"#075672"), (10.0,:white))
        key = matrixlegend(f[1,4], arrows, :angle; values=directions, fixed=(value=speed,))
        @test [e.params.angle for e in key.entries] == directions
        @test all(e -> e.params.color == color, key.entries)
        delete!(key)
    end
    for (options, expected) in (((cells=[(1,1)],), :white), ((cells=[(1,1)], index=:original), "#075672"),
                                ((samples=[(angle=0, color=:red)], labels=["custom"]), :red))
        a = matrixlegend(f[1,4], arrows; options...)
        b = matrixlegend(f[1,5], arrows, GlyphLegend(; options...))
        @test a.inputs == b.inputs
        @test only(a.entries).params.color == expected
        delete!(a)
        delete!(b)
    end
    for (glyph, label) in ((gust_ring!, "Gust"), (rain_drop!, "Rain"))
        layer = matrixplot!(heat; glyph)
        key = matrixlegend(f[1,4], layer; label)
        @test only(key.entries).label == label && only(key.entries).params == (;)
        delete!(key)
    end
    bubble = matrixplot!(heat; glyph=Bubble(),
        encode=(size=:value => Scale(sqrt; domain=(0,9), range=(0,0.75)),))
    key = matrixlegend(f[1,4], bubble; channel=:size, values=[1,4,9], cellsize=40)
    @test [e.params.size for e in key.entries] ≈ [0.25,0.5,0.75]
    before = snapshot(arrows)
    pos = f[1,5]
    @test_throws "samples" matrixlegend(pos, arrows; label="Wind")
    @test_throws "missing value" matrixlegend(pos, arrows, :angle; values=[0])
    @test_throws BoundsError matrixlegend(pos, arrows; cells=[(0,1)])
    @test_throws ArgumentError matrixlegend(pos, arrows, :angle; values=[0], fixed=(angle=1,))
    @test_throws ArgumentError matrixlegend(pos, arrows, :angle; values=[0], channel=:color)
    @test_throws ArgumentError matrixlegend(pos, arrows, :angle; values=[0], labels=["a","b"])
    @test_throws ArgumentError matrixlegend(pos, arrows, GlyphLegend(; cells=[(1,1)]); label="x")
    @test_throws ArgumentError matrixlegend(pos, arrows, Makie.automatic; samples=[(;)])
    for opts in ((label="a", labels=["a"]), (label="a", samples=[(;)]),
                 (cells=[(1,1)], samples=[(;)]), (samples=[(;)], channel=:size),
                 (samples=[(;)], source=:value), (cells=[(1,1)], index=:bad),
                 (samples=[(;)], index=:display), (fixed=calm, values=[1]),
                 (cells=[(1,1)], values=[0]), (label="a", group=1))
        @test_throws ArgumentError matrixlegend(pos, arrows; opts...)
    end
    @test snapshot(arrows) == before
    deletematrix!(heat)
end

function capture(f, name)
    haskey(ENV, "M1_RUN") && save(joinpath(ENV["M1_RUN"], name * ".png"), f; px_per_unit=1)
end

@testset "M1 column placement and logical pixels" begin
    f, ax, p = matrixplot([1 4 9]; glyph=Bubble(), figure=(size=(740,300),),
        encode=(size=:value => Scale(sqrt; domain=(0,9), range=(0,0.75)),))
    key = matrixlegend(f[1,2], p, :value; values=[1,4,9], title="Size", cellsize=40)
    diameters() = [only(s.markersize[])[1] for s in key.axis.scene.plots]
    @test diameters() ≈ [10,20,30]
    @test key.axis.yticks[] == ([20,60,100], ["9","4","1"])
    @test [only(s[1][]) for s in key.axis.scene.plots] == Point2d[(20,100),(20,60),(20,20)]
    Makie.update!(key; cellsize=80)
    @test diameters() ≈ [20,40,60]
    for (i,glyph) in enumerate((gust_ring!, rain_drop!, Sector()))
        q = matrixplot!(p; glyph, visible=false)
        symbol = matrixlegend(f[1,i+2], q; label=("Gust","Rain","Sector")[i], cellsize=52)
        @test !isempty(symbol.axis.scene.plots)
        if glyph === rain_drop!
            @test [first(plot.color[]) for plot in symbol.axis.scene.plots] == Makie.to_color.([:white,"#245CE5"])
        end
    end
    capture(f, "column")
    Makie.update!(key; spec=GlyphLegend(; samples=[(size=12px,)]))
    @test diameters() == [12]
    Makie.update!(key; cellsize=40)
    @test diameters() == [12]
    deletematrix!(p)
end

function failing!(ax, items, place!)
    lines!(ax, [0,1], [0,1])
    error("after line")
end

@testset "M1 custom layouts" begin
    D = MatrixData(value=[1 10], angle=[0.0 π])
    f, ax, heat = matrixplot(D; figure=(size=(900,340),))
    p = matrixplot!(heat; glyph=wind_arrow!, encode=wind)
    ids, picks = copy(p.index_map[]), copy(p.context[].picks)
    spec = GlyphLegend(:angle; values=directions, fixed=calm, labels=["N","E","S","W"], title="Downwind")
    anchors = Point2d[]
    seen = []
    function record!(axis, items, place!)
        empty!(anchors)
        empty!(seen)
        compass!(axis, items, (item, x, y) -> begin
            push!(anchors, Point2d(x,y))
            push!(seen, (item.label, item.params))
            place!(item, x, y)
        end)
    end
    options = (size=(166,166), cellsize=94)
    a = matrixlegend(f[1,2], p, spec; layout=record!, options...)
    @test all(isapprox.(anchors, Point2d[(0,52),(52,0),(0,-52),(-52,0)]; atol=64eps(Float64)*52))
    @test first.(seen) == spec.labels
    @test [params.angle for (_,params) in seen] == directions
    @test all(params.color == "#075672" for (_,params) in seen)
    reference = copy(anchors), copy(seen)
    b = matrixlegend(f[1,3], p, :angle; values=directions, fixed=calm, labels=spec.labels,
                     title="Downwind", options...) do axis, items, place!
        record!(axis, items, place!)
    end
    @test reference == (anchors, seen)
    @test a.axis !== b.axis && !a.axis.yticklabelsvisible[]
    @test length(a.axis.scene.plots) == length(b.axis.scene.plots) == 6
    @test a.axis.scene.plots[1].linewidth[] == 2
    meshes(key) = [copy(Makie.coordinates(s[1][])) for s in key.axis.scene.plots[3:end]]
    orig = meshes(a)
    @test meshes(b) == orig
    for (points, anchor) in zip(orig, anchors)
        @test any(pt -> isapprox(pt, anchor .* (1 + 94*0.266/52); atol=1e-5), points)
    end
    for sz in ((218,166), (166,210), (166,166))
        Makie.update!(a; size=sz)
        Makie.colorbuffer(f; px_per_unit=1)
        @test Tuple(a.axis.scene.viewport[].widths) == sz
        @test a.axis.finallimits[] == Makie.Rect2d(-sz[1]/2, -sz[2]/2, sz...)
        @test meshes(a) == orig && anchors == reference[1]
    end
    Makie.update!(b; cellsize=70, spec=GlyphLegend(:angle; values=deg2rad.(0:45:315), fixed=calm))
    @test length(anchors) == 8
    capture(f, "compass")
    Makie.update!(b; spec=GlyphLegend(; samples=[(angle=t,color=:red) for t in (0.12,missing,1.73)],
                                      labels=["one","skip","three"]))
    @test first.(seen) == ["one","three"]
    @test anchors ≈ [Point2d(52cos(t),52sin(t)) for t in (0.12,1.73)]
    Makie.update!(b; spec=GlyphLegend(; samples=[]))
    @test !b.axis.scene.visible[] && isempty(b.axis.scene.plots)
    Makie.update!(b; spec)
    @test b.axis.scene.visible[] && length(b.axis.scene.plots) == 6
    @test p.index_map[] == ids && p.context[].picks == picks
    before = snapshot(p)
    pos = f[1,4]
    @test_throws ArgumentError matrixlegend(record!, pos, p, spec; layout=record!, options...)
    @test_throws ArgumentError matrixlegend(pos, heat; layout=record!, options...)
    @test_throws ArgumentError matrixlegend(pos, p, spec; size=(60,60))
    for size in ((0,1), (100,-1), (Inf,1), (1,NaN), (1,), nothing)
        @test_throws ArgumentError matrixlegend(pos, p, spec; layout=record!, size)
    end
    for cellsize in (0, -1, Inf, NaN)
        @test_throws ArgumentError matrixlegend(pos, p, spec; cellsize)
    end
    for z in (Inf, NaN)
        @test_throws ArgumentError matrixlegend(pos, p, spec; layout=(_,items,put) -> put(first(items),0,z), options...)
    end
    @test_throws "after line" matrixlegend(pos, p, spec; layout=failing!, options...)
    @test snapshot(p) == before
    fail = Ref(false)
    c = matrixlegend(pos, p, spec; options...) do args...
        fail[] ? failing!(args...) : compass!(args...)
    end
    fail[] = true
    @test_throws "after line" Makie.update!(c; cellsize=80)
    fail[] = false
    Makie.update!(c; cellsize=94)
    @test meshes(c) == orig
    delete!(c)
    @test snapshot(p) == before
    deletematrix!(heat)
end

getkey(p) = only(p.matrix_legends[]).value

@testset "M1 declarations, ownership and rollback" begin
    D = MatrixData(value=[1 10], angle=[0.0 π])
    L = MatrixLayout(D; colperm=[2,1])
    f = Figure()
    ax = Axis(f[1,1])
    original = subscriptions(ax)
    bad = (position=f[1,2], samples=[(;)], layout=failing!, size=(50,50))
    @test_throws "position" matrixplot!(ax, D; legend=(label="no position",))
    @test_throws "after line" matrixplot!(ax, D; gridvisible=true, matrixticks=true, legend=bad)
    @test f.content == [ax] && isempty(ax.scene.plots) && subscriptions(ax) == original
    @test ax.xgridvisible[] && ax.xticks[] === Makie.automatic
    config = (position=f[1,2], source=:angle, values=directions, fixed=calm,
              layout=compass!, size=(166,166), cellsize=94)
    p = matrixplot!(ax, D; glyph=wind_arrow!, encode=wind, layout=L, legend=config)
    @test matrixlayout(p) === L && !haskey(p, :legend)
    @test getkey(p).layout === compass! && [e.params.angle for e in getkey(p).entries] == directions
    q = matrixplot!(p, Layer(gust_ring!; label="old", legend=f[1,9]); label="Gust", legend=f[1,3])
    @test q.label[] == only(getkey(q).entries).label == "Gust"
    r = matrixplot!(q, [1 2], Layer(Bubble(); label="Rain", legend=f[1,4]))
    @test r.label[] == only(getkey(r).entries).label == "Rain"
    plain = matrixplot!(p; glyph=Bubble(), label="only label")
    @test plain.label[] == "only label" && !haskey(plain, :matrix_legends)
    @test length(f.content) == 4
    ctx = p.context[]
    shared = (color=:value => Scale(share=:all),)
    t = matrixplot!(p; glyph=Tile(), encode=shared, legend=f[1,5])
    @test getkey(t) isa Colorbar
    s = matrixplot!(p; glyph=Bubble(), encode=(size=:value => Scale(),),
                    legend=(position=f[1,6], channel=:size, source=:value, values=[1,10]))
    @test getkey(s).spec.channel == :size
    state() = (snapshot(p), copy(ctx.layers), copy(ax.scene.plots), copy(ctx.picks),
               Set(keys(ctx.graph.inputs)), copy(ctx.graph.shared[][:all].bounds),
               length(ctx.graph.geometry.parent.dependents), getkey(t).ticks[])
    baseline = state()
    for data in ((), ([5 21],))
        @test_throws "position" matrixplot!(p, data...; legend=(samples=[(;)],))
        @test_throws "after line" matrixplot!(p, data...; glyph=Bubble(), encode=shared,
                                              legend=((position=f[1,7], label="first"), bad))
        @test state() == baseline
    end
    GC.gc()
    updatedata!(p; angle=[π/2 -π/2])
    @test length(getkey(p).axis.scene.plots) == 6
    @test only(getkey(q).entries).label == "Gust"
    @test_throws "after line" matrixlegend(f[1,7], q; samples=[(;)], layout=failing!, size=(50,50))
    @test state() == baseline
    delete!(ax, p)
    @test length(f.content) == 5
    notifydata!(q)
    @test only(getkey(r).entries).label == "Rain"
    deletematrix!(q)
    @test isempty(ctx.layers) && isempty(ctx.picks) && f.content == [ax]
    @test subscriptions(ax) == original

    spec = GlyphLegend(; samples=[(;)])
    f, ax, h = matrixplot([1 4]; legend=(Makie.automatic, spec, (label="One",)))
    @test length(f.content) == 4
    @test h.matrix_legends[][1].value isa Colorbar
    @test h.matrix_legends[][2].value.spec === spec
    @test only(h.matrix_legends[][3].value.entries).label == "One"
    deletematrix!(h)
end

mutable struct CountPreparation
    calls::Int
    values::Int
end
(f::CountPreparation)(x) = (f.values += 1; x)
function MatrixMakie.prepare(scale::Scale, src::Source{CountPreparation}, A)
    src.transform.calls += 1
    return invoke(MatrixMakie.prepare, Tuple{Scale,Source,Any}, scale, src, A)
end

@testset "M1 preset caching, replacement and teardown" begin
    count = CountPreparation(0,0)
    A = [1 4; 9 16]
    f, ax, p = matrixplot(A; glyph=Bubble(), style=(glyph=(color=:orange,),),
        encode=(size=Source(:value,count)=>Scale(domain=(0,nothing)),))
    before = snapshot(p)
    k = matrixlegend(f[1,2],p; preset=:size_range,values=1:4)
    counts = count.calls, count.values
    cache = k.inputs
    Makie.update!(k; labelmode=3,vertical=false,labelposition=:bottom,cellsize=45,gap=6,labelgap=5)
    @test k.inputs === cache
    Makie.update!(k; labels=["a","b","c","d"])
    @test k.axis.xticks[][2] == ["a","d"] && (count.calls,count.values) == counts
    @test_throws ArgumentError Makie.update!(k; labels=["a","d"])
    @test k.axis.xticks[][2] == ["a","d"]
    Makie.update!(p; mask=Upper)
    xlims!(ax,0,1)
    @test count.calls == 1
    updatedata!(p,copy(A))
    notifydata!(p)
    @test count.calls == 3 && k.axis.xticks[][2] == ["a","d"]
    Makie.update!(k; spec=GlyphLegend(;cells=[(1,1),(2,2)]))
    Makie.update!(k; labels=["first","last"],labelmode=:all)
    @test k.axis.xticks[][2] == ["first","last"] && k.axis.xaxisposition[] === :bottom
    @test all(e -> e.params.color === :orange,k.entries)
    @test_throws ArgumentError Makie.update!(k;nsamples=3)
    B = ones(1,1)
    @test_throws BoundsError updatedata!(p=>B;layout=MatrixLayout(MatrixData(B)))
    @test size(p.binding[].data.value) == (2,2)
    delete!(k)
    @test snapshot(p) == before
    deletematrix!(p)
end

@testset "M1 layout refresh, real cells and teardown" begin
    count = CountPreparation(0,0)
    A = [1 4; 9 16]
    D = MatrixData(A; rowdata=(color=[:red,:green],))
    f, ax, p = matrixplot(D; glyph=Bubble(),
        encode=(size=Source(:value,count) => Scale(sqrt; domain=(0,nothing)),))
    q = matrixplot!(p, copy(A); glyph=Bubble(), encode=c -> (color=c.rowdata.color, size=c.value/20))
    function row!(axis, items, put)
        lines!(axis, [-40,40], [0,0])
        for (i,item) in enumerate(items)
            put(item, 30i-45, 0)
        end
    end
    opts = (layout=row!, size=(100,60))
    raw = GlyphLegend(:value; values=[1,4])
    before = snapshot(p)
    for _ in 1:2
        tmp = matrixlegend(f[1,2], p, raw; opts...)
        delete!(tmp)
        @test snapshot(p) == before
    end
    key = matrixlegend(f[1,2], p, raw; opts...)
    other = matrixlegend(f[1,3], p; samples=[(size=0.5,)], opts...)
    live = matrixlegend(f[1,4], q; cells=[(1,1),(2,2)], opts...)
    checks = snapshot(p)
    counts = count.calls, count.values
    for side in (40,50,40)
        Makie.update!(key; cellsize=side)
        @test length(key.axis.scene.plots) == 3
        @test only(last(key.axis.scene.plots).markersize[]) ≈ Vec2f(side/2)
    end
    @test (count.calls, count.values) == counts && count.calls == 1
    Makie.update!(key; spec=GlyphLegend(:value; values=[9,16]))
    @test count.values == counts[2]+2 && key.layout === row!
    @test snapshot(p) == checks
    params(k) = [e.params for e in k.entries]
    ref = params(key)
    Makie.update!(p; mask=Upper)
    xlims!(ax,0,1)
    @test params(key) == ref && count.calls == 1
    updatedata!(p, copy(A))
    @test count.calls == 2
    p.binding[].data.value[2,2] = 64
    notifydata!(p)
    @test count.calls == 3 && last(params(key)).size ≈ 0.5
    Makie.update!(p; style=(glyph=(color=:orange,),))
    @test only(params(other)).color == :orange
    Makie.update!(p; encode=(size=:value => Scale(domain=(0,32)), color=:value => Scale()))
    @test first(params(key)).size ≈ 9/32
    previous = last(key.axis.scene.plots).color[]
    Makie.update!(p; colormap=:plasma)
    @test last(key.axis.scene.plots).color[] != previous
    updatemeta!(p; rowdata=(color=[:blue,:green],))
    @test first(params(live)).color == :blue
    q.metadata[].values.rowdata.color[1] = :orange
    notifymeta!(q; rowdata=(:color,))
    @test first(params(live)).color == :orange
    L = MatrixLayout(D; rowperm=[2,1])
    updatedata!(p => A; layout=L)
    @test first(params(live)).color == :green && first(params(live)).size == 9/20
    old = p.binding[], q.binding[], matrixlayout(p), live.entries
    B = reshape([1,2], 2, 1)
    @test_throws BoundsError updatedata!(p => B, q => B; layout=MatrixLayout(MatrixData(B)))
    @test (p.binding[], q.binding[], matrixlayout(p), live.entries) === old
    delete!(other)
    @test_throws ArgumentError Makie.update!(other; cellsize=40)
    Makie.update!(key; cellsize=60)
    @test length(key.axis.scene.plots) == 3
    delete!(ax,p)
    @test isnothing(key.axis.parent) && live.axis.parent === f
    updatedata!(q, A .+ 1)
    @test first(params(live)).size == 10/20
    deletematrix!(q)
    @test isnothing(live.axis.parent) && f.content == [ax]
    @test_throws ArgumentError Makie.update!(live; cellsize=35)
end

end
