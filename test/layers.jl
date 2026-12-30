function namedcells()
    A, D, L = sixcells()
    P = fill(0.50, size(A))
    P[2, 3] = 0.01
    return A, P, MatrixData((p=P, value=A); colweights=D.colweights), L
end

@testset "2.1a Named matrices and shared updates" begin
    A, P, D, L = namedcells()
    @test D.value === A && D.matrices.p === P
    @test MatrixData(value=A, p=P).matrices === (value=A, p=P)
    @test MatrixData(D) === D
    c = MatrixMakie.CellContext(D, L, 1, 1)
    @test (c.i, c.j, c.value, c.data.p) === (2, 3, 6, 0.01)
    for bad in ((p=P,), (value=A, p=1), (value=A, p=OffsetRows()), (value=A, p=zeros(0, 3)))
        @test_throws ArgumentError MatrixData(bad)
    end
    @test_throws ArgumentError MatrixData(value=A, rowweights=[1, 2])
    @test_throws DimensionMismatch MatrixData(value=A, p=transpose(P))

    fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), encode=encoding)
    q = matrixplot!(p; glyph=Bubble(), encode=(size=c -> c.data.p,))
    @test ax.scene.plots == [p, q]
    @test_throws ArgumentError matrixplot!(q; layout=L, glyph=Bubble())
    before = copy(only(p.plots).markersize[])
    P2 = fill(0.25, size(A))
    updatedata!(p; p=P2)
    @test q.binding[].data.p === P2 && q.binding[].data.value === A
    @test only(p.plots).markersize[] == before
    @test allequal(only(q.plots).markersize[])
    B = fill(2, size(A))
    updatedata!(q; value=B, p=P)
    @test p.binding[].data.value === B && p.binding[].data.p === P
    @test allequal(only(p.plots).markersize[])
    saved = p.binding[]
    @test_throws DimensionMismatch updatedata!(p; value=A, p=transpose(P))
    @test_throws ArgumentError updatedata!(p, A)
    @test_throws ArgumentError updatedata!(q, (value=A, p=P, extra=A))
    @test_throws ArgumentError updatedata!(p; extra=A)
    @test_throws ArgumentError notifydata!(q, :bad)
    @test p.binding[] === q.binding[] === saved
    updatedata!(q, (value=A, p=P2))
    @test p.binding[].data === (value=A, p=P2)
    notifydata!(p, :value, :p)
    @test q.binding[].revision == saved.revision + 2

    _, _, custom = matrixplot((value=A, layout=A, rowweights=P); glyph=Bubble())
    updatedata!(custom; layout=B, rowweights=P2)
    @test custom.binding[].data === (value=A, layout=B, rowweights=P2)
end

@testset "2.1b Shared stars" begin
    A, P, D, L = namedcells()
    checks, sizes = Ref(0), Ref(0)
    fig, ax, base = matrixplot(D; layout=L, glyph=Bubble(), encode=encoding,
                               figure=(size=(500, 320), figure_padding=0))
    hidedecorations!(ax)
    hidespines!(ax)
    stars = matrixplot!(base; glyph=Marker(:star5),
        mask=c -> (checks[] += 1; c.data.p < 0.05),
        encode=(size=c -> (sizes[] += 1; 0.32cs), color=:black))
    @test ax.scene.plots == [base, stars]
    s, b = only(stars.plots), only(base.plots)
    @test s isa Makie.Scatter && b isa Makie.Scatter
    @test s.marker[] == Makie.to_spritemarker(:star5)
    @test b.marker[] == Makie.to_spritemarker(Makie.Circle)
    @test stars.index_map[] == [6]
    @test sort(base.index_map[]) == collect(1:6)
    counts = (checks[], sizes[])
    @test counts == (6, 1)
    for (w, h) in ((500, 320), (600, 160))
        Makie.resize!(fig, w, h)
        Makie.colorbuffer(fig; px_per_unit=1)
        @test Tuple(Makie.widths(ax.scene.viewport[])) == (w, h)
        @test only(s[1][]) == b[1][][findfirst(==(6), base.index_map[])] == Point2d(0.5, 1.5)
        @test only(s.markersize[]) ≈ Vec2f(0.32 * min(w/5, h/2))
        @test only(s.color[]) == Makie.to_color(:black)
        @test (checks[], sizes[]) == counts
    end
    original = copy(b.markersize[])
    Poff = copy(P)
    Poff[2, 3] = 0.05
    updatedata!(base; p=Poff)
    @test all(isempty, (s[1][], s.markersize[], s.color[], stars.index_map[]))
    @test sizes[] == counts[2] && checks[] > counts[1]
    @test b.markersize[] == original
    @test cellcenter(stars, 1, 1) == Point2d(0.5, 1.5)
    @test Makie.data_limits(stars) == Makie.Rect3d(0, 0, 0, 5, 2, 0)
    before = checks[]
    Peq = copy(Poff)
    updatedata!(stars; p=Peq)
    @test isempty(stars.index_map[]) && checks[] > before
    @test base.binding[].data.p === Peq
    Poff[2, 3] = 0.01
    notifydata!(stars, :p)
    @test isempty(stars.index_map[]) && sizes[] == 1
    Peq[2, 3] = 0.01
    notifydata!(base, :p)
    @test stars.index_map[] == [6]
    @test only(s[1][]) == Point2d(0.5, 1.5) && sizes[] == 2
    absent = matrixplot!(stars; glyph=Marker(:star5), mask=c -> missing,
                         encode=(size=c -> error("unselected"),))
    @test isempty(absent.index_map[])
    @test_throws "mask must return" matrixplot!(stars; glyph=Bubble(), mask=c -> 1)
end

function layered(; observe=identity)
    A, P, D, L = namedcells()
    fig, ax, base = matrixplot(D; layout=L, glyph=Bubble(), encode=encoding)
    stars = matrixplot!(base; glyph=Marker(:star5), mask=c -> (observe(:stars); c.data.p < 0.05),
                        encode=(size=0.32cs, color=:black))
    control = lines!(ax, [0.1, 0.3], [0.1, 0.1]; color=:gray)
    N = [0 0 4; 0 0 0]
    aux = matrixplot!(stars, N; glyph=Bubble(), mask=c -> (observe(:aux); c.value > 0),
                      encode=(size=c -> c.value / 8, color=:darkorange))
    delete!(ax, base)
    again = matrixplot!(stars; glyph=Bubble(), mask=c -> (observe(:again); c.j == 1), encode=encoding)
    return (; fig, ax, base, stars, aux, again, control, A, P, N, D, L)
end

function subscriptions(ax)
    return (length(Makie.Observables.listeners(ax.scene.viewport)),
            length(Makie.Observables.listeners(ax.finallimits)),
            length(ax.scene.compute.viewport.parent.dependents))
end

@testset "2.2 Independent bindings and deletion" begin
    calls = Ref(0)
    (; fig, ax, base, stars, aux, again, control, A, P, N, D, L) =
        layered(observe=name -> name == :aux && (calls[] += 1))
    Makie.colorbuffer(fig)
    @test ax.scene.plots == [stars, control, aux, again]
    @test matrixlayout(stars) === matrixlayout(aux) === matrixlayout(again) === L
    @test isempty(base.index_map[])
    @test_throws ArgumentError cellcenter(base, 1, 1)
    @test_throws ArgumentError matrixplot!(base; glyph=Bubble())
    @test_throws ArgumentError matrixplot!(base, N; glyph=Bubble())
    @test_throws ArgumentError updatedata!(base; p=P)
    @test_throws ArgumentError notifydata!(base, :p)
    @test_throws ArgumentError matrixvisible!(base, false)
    @test_throws ArgumentError delete!(Axis(fig[1, 2]), aux)
    @test aux.index_map[] == [5]
    @test only(only(aux.plots)[1][]) == Point2d(0.5, 0.5)
    @test Set(again.index_map[]) == Set([1, 2])
    @test all(pt -> pt[1] == 2, only(again.plots)[1][])
    before = calls[]
    updatedata!(stars; p=fill(0.05, size(P)))
    @test isempty(stars.index_map[])
    updatedata!(stars; p=P)
    @test stars.index_map[] == [6]
    B = copy(A)
    updatedata!(again; value=B)
    @test stars.binding[].data.value === B
    updatedata!(again; value=A)
    @test stars.binding[].data.value === A
    @test aux.binding[].data.value === N && aux.index_map[] == [5]
    @test calls[] == before > 0

    ctx = stars.context[]
    registered() = (copy(ax.scene.plots), copy(ctx.layers), Set(keys(ctx.graph.inputs)),
                    length(ctx.graph.geometry.parent.dependents), subscriptions(ax))
    old = registered()
    @test_throws ArgumentError matrixplot!(stars, MatrixData(N; colweights=ones(3)); glyph=Bubble())
    @test_throws DimensionMismatch matrixplot!(stars, transpose(N); glyph=Bubble())
    @test_throws ArgumentError matrixplot!(stars, N; glyph=Bubble(), rowperm=[2, 1])
    @test_throws ArgumentError matrixplot!(stars; glyph=Bubble(), axis=(;))
    @test_throws "mask must return" matrixplot!(stars, N; glyph=Bubble(), mask=c -> 1)
    @test registered() == old
    q = matrixplot!(stars, MatrixData(A; colweights=[2, 2, 1]); glyph=Bubble(),
                    mask=c -> c.colweight == 1)
    @test Set(q.index_map[]) == Set([5, 6])
    @test q.binding[].data.value === stars.binding[].data.value === A
    updatedata!(q, B)
    @test q.binding[].data.value === B && stars.binding[].data.value === A
    delete!(ax, q)
    @test registered() == old
    pending = Ref(0)
    temp = matrixplot!(stars, N; glyph=Bubble(), mask=c -> (pending[] += 1; true))
    notifydata!(temp)
    last_count = pending[]
    delete!(ax, temp)
    @test isempty(temp.index_map[]) && isempty(temp.plots) && !haskey(temp, :binding)
    @test pending[] == last_count && registered() == old

    aux.visible = false
    @test !only(aux.plots).visible[] && isempty(aux.index_map[])
    @test only(stars.plots).visible[] && stars.index_map[] == [6]
    matrixvisible!(again, false)
    @test all(p -> !only(p.plots).visible[] && isempty(p.index_map[]), (stars, again, aux))
    @test stars.visible[] && !aux.visible[] && control.visible[]
    matrixvisible!(stars, true)
    @test only(again.plots).visible[] && !only(aux.plots).visible[]
    aux.visible = true
    @test aux.index_map[] == [5]
end

@testset "2.2 Context lifetime" begin
    for together in (false, true)
        A, D, L = sixcells()
        fig, ax, other = matrixplot(D; layout=L, glyph=Bubble())
        control = lines!(ax, [0.1, 0.3], [0.1, 0.1])
        baseline = subscriptions(ax)
        calls = Ref(0)
        count_size = (size=c -> (calls[] += 1; c.value / 8),)
        p = matrixplot!(ax, D; layout=L, glyph=Bubble(), encode=count_size)
        ctx = p.context[]
        active = subscriptions(ax)
        @test ctx !== other.context[]
        @test active[1:2] == baseline[1:2] .+ 1
        q = matrixplot!(p; glyph=Bubble())
        r = matrixplot!(q, A; glyph=Bubble())
        @test subscriptions(ax)[1:2] == active[1:2]
        @test length(ctx.layers) == 3 && length(unique(values(ctx.layers))) == 2
        Makie.colorbuffer(fig)
        before = calls[]
        if together
            @test deletematrix!(r) === ax
        else
            delete!(ax, p)
            @test haskey(ctx.graph, p.binding_key[])
            notifydata!(q)
            @test length(q.index_map[]) == 6 && calls[] == before
            delete!(ax, q)
            @test !haskey(ctx.graph, p.binding_key[]) && haskey(ctx.graph, r.binding_key[])
            @test subscriptions(ax)[1:2] == active[1:2]
            delete!(ax, r)
        end
        @test isempty(ctx.layers) && isempty(ctx.graph.observerfunctions)
        @test all(layer -> isempty(layer.index_map[]) && !haskey(ctx.graph, layer.binding_key[]), (p, q, r))
        @test isempty(ctx.graph.geometry.parent.dependents) && isempty(ctx.graph.pixel_scale.parent.dependents)
        @test subscriptions(ax) == baseline
        @test ax.scene.plots == [other, control]
        @test cellcenter(other, 1, 1) == Point2d(0.5, 1.5)
        B = copy(A)
        updatedata!(other, B)
        Makie.resize!(fig, 640, 300)
        Makie.colorbuffer(fig)
        @test other.binding[].data.value === B
        @test calls[] == before > 0
    end
end

function resizedcells()
    A = [3 2; 4 1; 5 6]
    P = fill(0.50, size(A))
    P[1, 2] = 0.01
    N = [0 0; 0 2; 0 5]
    D = MatrixData((value=A, p=P); rowweights=[1, 2, 1], colweights=[1, 2])
    L = MatrixLayout(D; rowperm=[3, 1, 2], colperm=[2, 1])
    return A, P, N, D, L
end

@testset "2.3a Coordinated updates and notifications" begin
    (; ax, base, stars, aux, again, A, P, N, D, L) = layered()
    other = matrixplot!(ax, D; layout=L, glyph=Bubble())
    B, Q, M = copy(A), copy(P), copy(N)
    updatedata!(stars => (value=B, p=Q), aux => M)
    @test again.binding[].data === (value=B, p=Q)
    @test aux.binding[].data.value === M
    @test matrixlayout(aux) === L
    @test other.binding[].data.value === A
    Q[2, 3] = 0.05
    M[1, 1] = 3
    notifydata!(again, aux)
    @test isempty(stars.index_map[])
    @test Set(aux.index_map[]) == Set([1, 5])
    @test stars.binding[].revision == again.binding[].revision == aux.binding[].revision == 2
    old = (stars.binding[], aux.binding[], other.binding[])
    for invalid in (base, again, other)
        @test_throws ArgumentError updatedata!(stars => D, invalid => D)
        @test_throws ArgumentError notifydata!(stars, invalid)
        @test (stars.binding[], aux.binding[], other.binding[]) === old
    end
    @test_throws ArgumentError updatedata!(aux => N, stars => (value=A, p=OffsetRows()))
    @test_throws DimensionMismatch updatedata!(aux => N, stars => (value=A, p=transpose(P)))
    @test (stars.binding[], aux.binding[]) === old[1:2]
    notifydata!(stars, aux)
    @test stars.binding[].revision == aux.binding[].revision == 3

    newweights = [1, 1, 2]
    updatedata!(aux, MatrixData(N; colweights=newweights))
    @test matrixlayout(aux) === matrixlayout(stars) === matrixlayout(again)
    @test matrixlayout(again).x.perm == L.x.perm
    @test cellcenter(stars, 1, 1) == Point2d(1, 1.5)
    @test again.metadata[].values.colweights === newweights
    equalweights = copy(newweights)
    updatedata!(stars, MatrixData((value=A, p=P); colweights=equalweights))
    @test aux.metadata[].values.colweights === equalweights
    equalweights[3] = 3
    updatedata!(stars, MatrixData((value=A, p=P); colweights=equalweights))
    @test matrixlayout(aux).x.widths == [3, 1, 1]
    @test only(only(aux.plots)[1][]) == Point2d(1.5, 0.5)
    @test aux.binding[].data.value === N
    @test matrixlayout(other) === L
end

function shapes(data, N, L)
    return (size(data.value), size(data.p), size(N), (length(L.y.perm), length(L.x.perm)))
end

@testset "2.3b Split publication control" begin
    A, P, D, L = namedcells()
    A3, P3, N3, D3, L3 = resizedcells()
    graph, left, right = Makie.ComputeGraph(), Makie.ComputeGraph(), Makie.ComputeGraph()
    Makie.add_input!(graph, :data, (value=A, p=P))
    Makie.add_input!(graph, :aux, copy(A))
    Makie.add_input!(graph, :layout, L)
    Makie.add_input!(left, :data, graph.data)
    Makie.add_input!(right, :aux, graph.aux)
    Makie.add_input!(right, :layout, graph.layout)
    events = []
    on(left.data) do data
        push!(events, shapes(data, right.aux[], right.layout[]))
    end
    Makie.update!(graph; data=D3.matrices)
    Makie.update!(graph; aux=N3, layout=L3)
    @test first(events) == ((3, 2), (3, 2), (2, 3), (2, 3))
    @test !allequal(first(events))
end

function layer_snapshot(p)
    s = only(p.plots)
    return (p.binding[], p.metadata[], p.geometry[], p.visible[], s.visible[], copy(s[1][]),
            copy(s.markersize[]), copy(s.color[]), copy(p.index_map[]))
end

function check_markers(p, ax, points, color)
    s = only(p.plots)
    @test length(s[1][]) == length(s.markersize[]) == length(s.color[]) == length(p.index_map[]) == length(points)
    w, h = Makie.widths(ax.scene.viewport[]) ./ Makie.widths(ax.finallimits[])
    for (index, x, y, width, height, fraction) in points
        k = only(findall(==(index), p.index_map[]))
        @test s[1][][k] == Point2d(x, y)
        @test s.color[][k] == Makie.to_color(color isa Function ? color(index) : color)
        @test s.markersize[][k] ≈ Vec2f(fraction * min(w * width, h * height))
    end
end

@testset "2.3b Atomic resize with a hidden binding" begin
    observe = Ref{Function}(identity)
    (; fig, ax, stars, again, aux, A, P, N, L) = layered(observe=name -> observe[](name))
    A3, P3, N3, D3, L3 = resizedcells()
    layers = (; stars, again, aux)
    aux.visible = false
    Makie.colorbuffer(fig)
    old = map(layer_snapshot, layers)
    events = []
    function record(name)
        shared = name == :again ? again : stars
        dims = shapes(shared.binding[].data, aux.binding[].data.value, layers[name].geometry[])
        push!(events, (name, dims))
    end
    # Read the connected inputs from inside each mask, and force evaluation during publication.
    observe[] = record
    for (name, layer) in pairs(layers)
        on(layer.positions) do _
            record(name)
        end
    end
    @test_throws DimensionMismatch updatedata!(stars => D3; layout=L3)
    @test_throws ArgumentError updatedata!(stars => A3, aux => N3; layout=L3)
    @test_throws DimensionMismatch updatedata!(stars => D3, aux => N; layout=L3)
    @test_throws ArgumentError updatedata!(stars => D3, aux => MatrixData(N3; rowweights=ones(3)); layout=L3)
    @test_throws DimensionMismatch updatedata!(stars => D3, aux => N3; layout=L)
    @test_throws DimensionMismatch updatedata!(stars => D3, aux => N3)
    for field in (:lo, :perm)
        bad = deepcopy(L3)
        getproperty(bad.x, field)[1] = field == :lo ? Inf : 1
        @test_throws ArgumentError updatedata!(stars => D3, aux => N3; layout=bad)
    end
    @test map(layer_snapshot, layers) == old
    @test all(p -> matrixlayout(p) === L, layers)
    @test stars.binding[].data.value === A && again.binding[].data.p === P && aux.binding[].data.value === N
    @test Tuple(Makie.widths(ax.finallimits[])) == (5, 2)
    @test !aux.visible[] && stars.index_map[] == [6]
    @test isempty(events)
    aux.visible = true
    @test aux.index_map[] == [5] && aux.binding[].data.value === N
    notifydata!(stars, aux)
    map(layer_snapshot, layers)
    @test Set(first.(events)) == Set(keys(layers))
    @test all(e -> last(e) == ntuple(_ -> (2, 3), 4), events)
    empty!(events)
    aux.visible = false

    updatedata!(stars => D3, aux => N3; layout=L3)
    @test !isempty(events)
    @test !aux.visible[] && !only(aux.plots).visible[] && isempty(aux.index_map[])
    @test Tuple(Makie.widths(ax.finallimits[])) == (3, 4)
    aux.visible = true
    Makie.colorbuffer(fig)
    @test all(p -> matrixlayout(p) === L3, layers)
    @test all(p -> p.metadata[].values.rowweights === D3.rowweights &&
                   p.metadata[].values.colweights === D3.colweights, layers)
    @test stars.binding[].data.value === A3 && again.binding[].data.p === P3 && aux.binding[].data.value === N3
    @test all(p -> Makie.data_limits(p) == Makie.Rect3d(0, 0, 0, 3, 4, 0), layers)
    @test A3[L3.y.perm, L3.x.perm] == [6 5; 2 3; 1 4]
    @test L3.y.widths == [1, 1, 2] && L3.x.widths == [2, 1]
    check_markers(stars, ax, [(4, 1, 2.5, 2, 1, 0.32)], :black)
    check_markers(again, ax, [(3, 2.5, 3.5, 1, 1, 5/8), (1, 2.5, 2.5, 1, 1, 3/8),
                              (2, 2.5, 1, 1, 2, 4/8)], blue)
    check_markers(aux, ax, [(6, 1, 3.5, 2, 1, 5/8), (5, 1, 1, 2, 2, 2/8)], :darkorange)
    @test Set(first.(events)) == Set(keys(layers))
    @test all(e -> allequal(last(e)) && first(last(e)) in ((2, 3), (3, 2)), events)
    for name in keys(layers)
        @test last(filter(e -> first(e) == name, events))[2] == ntuple(_ -> (3, 2), 4)
    end
end

@testset "2.3b Released bindings, defaults and fixed limits" begin
    (; ax, stars, again, aux) = layered()
    A3, P3, N3, D3, L3 = resizedcells()
    delete!(ax, aux)
    updatedata!(stars => D3; layout=L3)
    @test matrixlayout(again) === L3 && stars.index_map[] == [4]

    A, D, L = sixcells()
    fig = Figure()
    fixed = Axis(fig[1, 1]; limits=(-1, 6, -2, 8))
    p = matrixplot!(fixed, A; glyph=Bubble())
    q = matrixplot!(p; glyph=Bubble())
    updatedata!(q, A3)
    Makie.colorbuffer(fig)
    @test matrixlayout(p).x.perm == [1, 2] && matrixlayout(q).y.perm == [1, 2, 3]
    @test Makie.data_limits(p) == Makie.Rect3d(0, 0, 0, 2, 3, 0)
    @test fixed.finallimits[] == Makie.Rect2d(-1, -2, 7, 10)
    updatedata!(p; value=A)
    @test matrixlayout(q).x.perm == [1, 2, 3]
    _, _, weighted = matrixplot(MatrixData(A; colweights=ones(3)); glyph=Bubble())
    @test_throws DimensionMismatch updatedata!(weighted, A3)
    _, _, ordered = matrixplot(A; layout=MatrixLayout(MatrixData(A); rowperm=[1, 2]), glyph=Bubble())
    @test_throws DimensionMismatch updatedata!(ordered, A3)
end
