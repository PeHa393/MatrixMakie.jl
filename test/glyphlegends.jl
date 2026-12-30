@testset "4.4b Raw, real-cell and final-channel ellipse legends" begin
    D = MatrixData(value=[-1.0 -0.5 0; 0.5 0.8 1], n=[10 50 100; 100 50 10])
    major = CountPreparation(0,0)
    calls = Ref(0)
    enc = (angle=Source(:value, sign) => Levels(-1 => -π/4,0 => 0,1 => π/4),
           ratio=Source(:value, abs) => Scale(domain=(0,1), range=(1,5)),
           color=Source(:value, r -> (calls[] += 1; abs(r))) => Scale(domain=(0,1)),
           major=Source(:n, major) => Scale(sqrt; domain=(0,100),range=(0,0.86)))
    fig, ax, p = matrixplot(D; glyph=oblong!, encode=enc, mask=Lower)
    baseline = (calls[], major.values)
    indices = deepcopy(p.batch_indices[])
    @test indices == [[2]]
    key = matrixlegend(fig[1,2], p, GlyphLegend(:value; values=-1:0.5:1, fixed=(n=100,)))
    @test (calls[], major.values) .- baseline == (5,5)
    @test [e.params.angle for e in key.entries] ≈ [-π/4,-π/4,0,π/4,π/4]
    @test [e.params.ratio for e in key.entries] ≈ [5,3,1,3,5]
    @test [e.params.color for e in key.entries] ≈ [1,0.5,0,0.5,1]
    @test all(e -> e.params.major == 0.86, key.entries)
    Makie.update!(key; spec=GlyphLegend(:n; values=[10,50,100], fixed=(value=0.8,)))
    @test [e.params.major for e in key.entries] ≈ 0.86 .* sqrt.([0.1,0.5,1])
    @test all(e -> e.params.ratio ≈ 4.2, key.entries)
    @test_throws "fixed" matrixlegend(fig[1,3], p, GlyphLegend(:value; values=[0]))
    @test_throws "missing n" matrixlegend(fig[1,3], p, GlyphLegend(:value; values=[0]))
    baseline = (calls[], major.values)
    sample = GlyphLegend(; samples=[(angle=0,ratio=1,color=:red), (color=0.5,)], labels=["red","mid"])
    Makie.update!(key; spec=sample, cellsize=50)
    old = last(key.axis.scene.plots).color[]
    @test only(first(key.axis.scene.plots).markersize[]) == Vec2f(43)
    Makie.update!(p; colormap=:plasma)
    @test last(key.axis.scene.plots).color[] != old
    @test (calls[], major.values) == baseline && major.calls == 1 && p.batch_indices[] == indices
    bypos = matrixlegend(fig[1,3], p, GlyphLegend(; cells=[(1,2)]))
    byid = matrixlegend(fig[1,4], p, GlyphLegend(; cells=[(1,2)], index=:original))
    @test only(bypos.entries).params.angle == only(byid.entries).params.angle == -π/4
    L = MatrixLayout(D; rowperm=[2,1], colperm=[3,1,2])
    updatedata!(p => D; layout=L)
    Makie.colorbuffer(fig; px_per_unit=1)
    @test only(bypos.entries).params.angle == π/4 && only(byid.entries).params.angle == -π/4
    @test only(bypos.entries).params.major ≈ 0.86
    @test only(byid.entries).params.major ≈ 0.86sqrt(0.5)
    @test major.calls == 2
    delete!(ax, p)
    @test all(k -> isnothing(k.axis.parent), (key,bypos,byid))
end

@testset "4.4b Missing inputs, metadata, styles and skipped labels" begin
    (; D, L, A, rows) = metacells()
    fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), matrixticks=false)
    q = matrixplot!(p, A; glyph=Bubble(), encode=c -> (color=c.rowdata.group == :A ? :red : :blue,))
    spec = GlyphLegend(; cells=[(1,1)])
    g = matrixlegend(fig[1,2], q, spec)
    @test only(g.entries).params.color === :red
    updatemeta!(p; rowdata=(group=[:A,:A,:B],))
    @test only(g.entries).params.color === :blue
    q.metadata[].values.rowdata.group[3] = :A
    notifymeta!(p; rowdata=(:group,))
    @test only(g.entries).params.color === :red
    b = matrixplot!(q; glyph=Bubble(), encode=c -> (size=c.i/4,))
    before = (length(fig.content), subscriptions(ax))
    raw = GlyphLegend(:value; values=[1])
    @test_throws "rowdata" matrixlegend(fig[1,3], q, raw)
    @test_throws "missing i" matrixlegend(fig[1,3], b, raw)
    @test_throws "colorrange" matrixlegend(fig[1,3], q, GlyphLegend(; samples=[(color=1,)]))
    @test_throws ArgumentError GlyphLegend(:value; values=[1], cells=[(1,2)])
    @test_throws ArgumentError GlyphLegend(; cells=[(1,1)], samples=[(size=1,)])
    @test_throws ArgumentError GlyphLegend(; cells=[(1,1)], index=:bad)
    @test_throws ArgumentError GlyphLegend(:value; values=[1,2], labels=["one"])
    @test_throws ArgumentError GlyphLegend(; samples=[(;), (size=missing,)], labels=["one"])
    @test before == (length(fig.content), subscriptions(ax))
    encode = c -> c.value == 1 ? nothing : c.value == 2 ? (;) :
                  c.value == 3 ? (size=missing,) : (color=missing,)
    t = matrixplot!(p; glyph=Bubble(), encode, style=(glyph=(size=0.6,),), missingcolor=:gray85)
    skip = matrixlegend(fig[1,3], t, GlyphLegend(:value; values=1:4, labels=["a","b","c","d"]))
    @test [e.label for e in skip.entries] == ["b","d"]
    @test first(skip.entries).params.size == 0.6
    @test last(skip.entries).params.color == Makie.to_color(:gray85)
    Makie.update!(t; missingcolor=nothing)
    @test only(skip.entries).label == "b"
    deletematrix!(p)
end

@testset "4.4b Independent units and shared preparation" begin
    count = CountPreparation(0,0)
    spec = GlyphLegend(:value; values=[1,4])
    fig, ax, p = matrixplot([1 4 9]; glyph=Bubble(), axis=(width=60,height=20,limits=(0,3,0,1)),
        encode=(size=Source(:value,count) => Scale(sqrt; domain=(0,nothing), range=(0,0.8)),),
        legend=spec)
    auto = only(p.matrix_legends[]).value
    Makie.update!(auto; cellsize=30)
    diameters() = [only(s.markersize[])[1] for s in auto.axis.scene.plots]
    @test diameters() ≈ [8,16]
    updatedata!(p,[1 4 16])
    @test diameters() ≈ [6,12]
    Makie.update!(auto; spec=GlyphLegend(:value; values=[4,1], labels=["four","one"]))
    @test diameters() ≈ [12,6]
    Makie.update!(p; mask=Upper)
    @test count.calls == 2 && p.index_map[] == [2,3]
    fixed = [(size=0.8cs-2px,), (size=12px,)]
    Makie.update!(auto; spec=GlyphLegend(; samples=fixed), cellsize=50)
    @test diameters() ≈ [38,12]
    @test count.calls == 2
    Makie.colorbuffer(fig; px_per_unit=1)
    Makie.update!(p; encode=c -> fixed[c.col-1])
    Makie.colorbuffer(fig; px_per_unit=1, update=false)
    @test first.(only(p.plots).markersize[]) ≈ [14,12]
    @test diameters() ≈ [38,12]
    delete!(ax,p)
end

@testset "4.4b Real-cell legend veto before coordinated publication" begin
    for mode in (:display,:original), action in (:delete,:replace,:layer)
        A = reshape(collect(1:12),3,4)
        fig, ax, p = matrixplot(A)
        h = matrixplot!(p, copy(A); glyph=Bubble(), visible=false, encode=(size=:value => identity,))
        signals = (p.binding,h.binding,p.metadata,p.geometry,h.rules)
        events = zeros(Int, length(signals))
        for (k, signal) in enumerate(signals)
            on(_ -> events[k] += 1, signal)
        end
        state() = (subscriptions(ax), length(fig.content),
                   map(n -> length(Makie.Observables.listeners(Makie.ComputePipeline.get_observable!(n))),signals))
        baseline = state()
        for cell in ((0,1),(3,5))
            @test_throws BoundsError matrixlegend(fig[1,2],h,GlyphLegend(; cells=[cell],index=mode))
            @test state() == baseline
        end
        key = matrixlegend(fig[1,2],h,GlyphLegend(; cells=[(3,4)],index=mode))
        updatedata!(p => A .+ 2, h => A .+ 1)
        image = copy(Makie.colorbuffer(fig; px_per_unit=1))
        old, live = map(n -> n[], signals), state()
        ticks = (ax.xticks[], ax.yticks[])
        batches = (p.index_map[], p.heat_z[], h.batches[], key.entries)
        fill!(events, 0)
        B = A[1:2,1:3]
        L = MatrixLayout(MatrixData(B))
        @test_throws BoundsError updatedata!(p => B, h => B; layout=L)
        @test all(iszero,events) && map(n -> n[], signals) === old
        @test (p.index_map[],p.heat_z[],h.batches[],key.entries) === batches
        @test (ax.xticks[], ax.yticks[]) === ticks && state() == live
        @test image == Makie.colorbuffer(fig; px_per_unit=1)
        if action === :layer
            delete!(ax,h)
            @test isnothing(key.axis.parent)
            updatedata!(p => B; layout=L)
        else
            if action === :delete
                delete!(key)
                @test state() == baseline
            else
                Makie.update!(key; spec=GlyphLegend(; cells=[(2,3)],index=mode))
            end
            updatedata!(p => B, h => B; layout=L)
            @test h.binding[].data.value === B && events[2] == 1
        end
        @test p.binding[].data.value === B && matrixlayout(p) === L && events[1] == 1
        deletematrix!(p)
    end
end
