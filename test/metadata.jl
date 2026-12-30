struct OffsetVector <: AbstractVector{Int} end
Base.size(::OffsetVector) = (3,)
Base.axes(::OffsetVector) = (0:2,)

struct ReadLog <: AbstractVector{Int}
    n::Int
    reads::Vector{Int}
end
Base.size(v::ReadLog) = (v.n,)
Base.getindex(v::ReadLog, i::Int) = (push!(v.reads, i); i)

function metacells()
    A = reshape(1:12, 3, 4)
    rows = (name=["甲", "乙", "丙"], group=[:B, :A, :A], importance=[1, 2, 1], area=[2, 1, 3])
    cols = (name=["a", "b", "c", "d"], group=[:Y, :X, :Y, :X])
    meta = (; rowdata=rows, coldata=cols, rownames=:name, colnames=:name,
            rowweights=:importance, colweights=[1.5, 1.0, 0.5, 2.0])
    D = MatrixData(A; meta...)
    L = MatrixLayout(D; rowperm=[3, 1, 2], colperm=[2, 4, 1, 3])
    Dg = MatrixData((value=A, group=reshape(101:112, 3, 4), rowdata=fill(7, 3, 4)); meta...)
    return (; A, rows, cols, meta, D, Dg, L)
end

function labeled_metacells()
    (; D, L, rows, meta) = metacells()
    ft = Makie.FreeTypeAbstraction
    family = Sys.iswindows() ? "Microsoft YaHei" : Sys.isapple() ? "PingFang SC" : "Noto Sans CJK SC"
    font = ft.findfont(family)
    if isnothing(font) || any(c -> ft.glyph_index(font, c) == 0, "甲乙丙")
        # Minimal installations may not have a CJK font for Makie's tick rendering.
        rows = merge(rows, (name=["A","B","C"],))
        D = MatrixData(D.value; meta..., rowdata=rows)
        font = :regular
    end
    return (; D, L, rows, axis=(yticklabelfont=font,))
end

@testset "1A.1 Original indices and metadata" begin
    _, six, layout = sixcells()
    firstcell = MatrixMakie.CellContext(six, layout, 1, 1)
    @test (firstcell.i, firstcell.j, firstcell.value) == (2, 3, 6)
    @test Tuple(cellcenter(layout, 1, 1)) == (0.5, 1.5)
    (; A, rows, cols, meta, D, Dg, L) = metacells()
    c = MatrixMakie.CellContext(D, L, 1, 3)
    @test (c.i, c.j, c.value, c.rowname, c.colname) == (3, 1, 3, "丙", "a")
    @test Tuple(cellcenter(L, 1, 3)) == (3.75, 3.5)
    @test cellcenter(L, 3, 1; index=:original) == cellcenter(L, 1, 3)
    @test MatrixData(Dg) === Dg
    cg = MatrixMakie.CellContext(Dg, L, 1, 3)
    @test (cg.data.group, cg.rowdata.group, cg.coldata.group, cg.data.rowdata) == (103, :A, :Y, 7)
    for r in 1:3, s in 1:4
        i, j = (3,1,2)[r], (2,4,1,3)[s]
        cell = MatrixMakie.CellContext(Dg, L, r, s)
        @test (cell.i, cell.j, cell.value) == (i, j, A[i,j])
        @test (cell.rowname, cell.colname, cell.rowdata.group, cell.coldata.group) ==
              (rows.name[i], cols.name[j], rows.group[i], cols.group[j])
        x, y = (0.5,2,3.75,4.75)[s], (3.5,2.5,1)[r]
        w, h = (1,2,1.5,0.5)[s], (1,1,2)[r]
        @test (cell.width, cell.height, cell.colweight, cell.rowweight) == (w,h,w,h)
        @test Tuple(cellcenter(L, i, j; index=:original)) == (x,y)
        @test cellrect(L, r, s) == cellrect(L, i, j; index=:original) ==
              Makie.Rect2d(x-w/2, y-h/2, w, h)
    end
    @test MatrixData(value=A, rowdata=A).matrices.rowdata === A
    @test_throws ArgumentError MatrixData(value=A, rowdata=rows)
    defaults = MatrixData(A; rowweights=Makie.automatic)
    @test defaults.rowweights == ones(3) && !haskey(defaults.sources, :rowweights)
    defaults.rowweights[1] = 0
    @test_throws ArgumentError MatrixData(defaults)
    plain = MatrixData(A; rowdata=rows, coldata=cols)
    @test plain.rowweights == ones(3) && plain.colweights == ones(4)
    @test plain.rownames == 1:3 && plain.colnames == 1:4
    names = fill("a", 4)
    direct = MatrixData(A; rownames=rows.name, colnames=names, rowweights=rows.area,
                        coldata=(span=1:4,), colweights=:span)
    @test direct.rownames === rows.name && direct.colnames === names
    @test direct.rowweights === rows.area && direct.colweights === direct.coldata.span
    @test_throws ArgumentError MatrixData(A; rowdata=rows.name)
    @test_throws ArgumentError MatrixData(A; coldata=(x=A,))
    @test_throws ArgumentError MatrixData(A; rowdata=(x=OffsetVector(),))
    @test_throws ArgumentError MatrixData(A; rownames=OffsetVector())
    @test_throws r"absent.*rownames" MatrixData(A; rownames=:absent)
    @test_throws r"area.*colweights" MatrixData(A; rowdata=rows, colweights=:area)
    @test_throws DimensionMismatch MatrixData(A; colnames=rows.name)
    @test_throws DimensionMismatch MatrixData(A; rowdata=(unused=1:4,))
    for bad in (0, -1, missing, Inf, -Inf, NaN, "a")
        @test_throws ArgumentError MatrixData(A; rowdata=(x=[1,2,bad],), rowweights=:x)
    end
    rows.importance[1] = 0
    @test_throws ArgumentError MatrixData(Dg)
    pop!(cols.group)
    @test_throws DimensionMismatch MatrixData(plain)

    x, y = ReadLog(3, Int[]), ReadLog(4, Int[])
    lazy = MatrixData(A; rowdata=(x=x, extra=[missing, :a, x]), coldata=(y=y,))
    layout = MatrixLayout(lazy; rowperm=[3,1,2], colperm=[2,4,1,3])
    empty!(x.reads)
    empty!(y.reads)
    c = MatrixMakie.CellContext(lazy, layout, 1, 3)
    @test c.value == 3 && c.rowdata.extra === x && hasproperty(c.rowdata, :x)
    @test isempty(x.reads) && isempty(y.reads)
    @test c.rowdata.x == 3 && c.coldata.y == 1
    @test x.reads == [3] && y.reads == [1]
end

function metalayers(; observe=identity)
    data = metacells()
    (; Dg, L) = data
    calls = zeros(Int, 3)
    N = zeros(Int, 3, 4)
    N[3,2] = 1
    fig, ax, p = matrixplot(Dg; layout=L, glyph=Bubble(), matrixticks=false,
        encode=(size=0.75, color=c -> (calls[1] += 1; c.colname == "a" ? :teal : blue)))
    stars = matrixplot!(p; glyph=Marker(:star5),
        mask=c -> (observe(c); calls[2] += 1; c.rowdata.group === :A && c.coldata.group === :Y),
        encode=(size=0.32cs, color=:black))
    q = matrixplot!(stars, N; glyph=Bubble(), mask=c -> c.value > 0,
        encode=(size=0.32, color=c -> (calls[3] += 1; c.rowdata.group === :A ? :darkorange : :purple)))
    Makie.colorbuffer(fig)
    return (; data..., fig, ax, p, stars, q, N, calls)
end

function check_meta_plot(t, heights, centers, indices, dot, highlight)
    (; p, stars, q, fig, ax, N) = t
    # colorbuffer's default display pass resets interactive Axis limits.
    Makie.colorbuffer(fig; update=false)
    L = matrixlayout(p)
    @test matrixlayout(stars) === matrixlayout(q) === L
    @test L.y.perm == [3,1,2] && L.x.perm == [2,4,1,3]
    @test L.y.widths == heights && L.y.centers == centers
    @test L.y.limits == (0, sum(heights)) && L.x.limits == (0, 5)
    @test p.binding[] === stars.binding[] && q.binding[].data.value === N
    points = [(i+3*(j-1), x, centers[r], w, heights[r], 0.75)
              for (r,i) in enumerate((3,1,2)) for (j,x,w) in ((2,0.5,1), (4,2,2), (1,3.75,1.5), (3,4.75,0.5))]
    check_markers(p, ax, points, k -> highlight && k <= 3 ? :teal : blue)
    check_markers(stars, ax, [(pt[1:5]...,0.32) for pt in points if first(pt) in indices], :black)
    check_markers(q, ax, [(6,0.5,centers[1],1,heights[1],0.32)], dot)
end

function registrations(p)
    ctx = p.context[]
    graph = ctx.graph
    return (copy(ctx.axis.scene.plots), copy(ctx.layers), subscriptions(ctx.axis),
            Dict(k => length(graph[k].parent.dependents) for k in keys(graph.inputs)))
end

@testset "1A.2 Shared metadata and independent data" begin
    t = metalayers()
    (; fig, ax, p, stars, q, N, calls, meta, rows, L) = t
    @test matrixlayout(q) === L && p.binding[].data === t.Dg.matrices
    check_meta_plot(t, [1,1,2], [3.5,2.5,1], [2,3,8,9], :darkorange, true)
    @test calls == [12,12,1]
    Makie.resize!(fig, 620, 300)
    Makie.colorbuffer(fig)
    @test calls == [12,12,1]
    old = registrations(p)
    other = matrixplot!(q, MatrixData(N; deepcopy(meta)...); glyph=Bubble())
    @test other.metadata[].values.rowdata === rows
    delete!(ax, other)
    @test registrations(p) == old
    for bad in (MatrixData(N; rowdata=(group=fill(:B,3),)),
                MatrixData(N; coldata=(extra=1:4,)),
                MatrixData(N; rowdata=rows, rowweights=:area),
                MatrixData(N; rownames=rows.name))
        @test_throws ArgumentError matrixplot!(stars, bad; glyph=Bubble())
        @test registrations(p) == old
    end
    for data in ((), (N,))
        @test_throws ArgumentError matrixplot!(q, data...; glyph=Bubble(), rowdata=rows)
        @test_throws ArgumentError matrixplot!(q, data...; glyph=Bubble(), colnames=:name)
        @test_throws "user mask" matrixplot!(q, data...; glyph=Bubble(), mask=c -> error("user mask"))
        @test registrations(p) == old
    end
    _, _, emptyplot = matrixplot(N; glyph=Bubble())
    @test_throws ArgumentError matrixplot!(emptyplot, t.D; glyph=Bubble())
end

@testset "1A.3 Shared updates and projection" begin
    t = metalayers()
    (; p, stars, q, fig, ax, rows, L, calls) = t
    bindings = (p.binding[], q.binding[])
    geometry_events = Ref(0)
    on(_ -> geometry_events[] += 1, p.geometry)
    @test updatemeta!(q; rowdata=(group=[:A,:B,:B],), rowweights=:area) === q
    check_meta_plot(t, [3,2,1], [4.5,2,0.5], [1,7], :purple, true)
    current = matrixlayout(q)
    @test current.x === L.x && geometry_events[] == 1
    @test Tuple(Makie.widths(ax.finallimits[])) == (5,6)
    updatemeta!(stars; rowdata=(importance=[9,8,7],))
    Makie.colorbuffer(fig)
    @test p.metadata[].values.rowdata.importance == [9,8,7] && matrixlayout(q) === current
    ax.targetlimits[] = Makie.Rect2d(1,1,3,4)
    view = ax.finallimits[]
    Makie.colorbuffer(fig)
    @test ax.finallimits[] != view
    ax.targetlimits[] = view
    updatemeta!(p; coldata=(name=["A","B","C","D"],))
    @test ax.finallimits[] == view
    check_meta_plot(t, [3,2,1], [4.5,2,0.5], [1,7], :purple, false)
    @test view == ax.finallimits[] == Makie.Rect2d(1,1,3,4)
    @test matrixlayout(q) === current && geometry_events[] == 1

    v = copy(rows.area)
    before = copy(calls)
    updatemeta!(q; rowdata=(area=v,))
    Makie.colorbuffer(fig)
    @test all(calls .> before) && p.metadata[].values.rowweights === v
    @test matrixlayout(q) === current && geometry_events[] == 1
    rows.area[3] = 99
    notifymeta!(stars; rowdata=(:area,))
    Makie.colorbuffer(fig)
    @test matrixlayout(q) === current && stars.metadata[].values.rowweights === v
    v[3] = 4
    @test notifymeta!(stars; rowdata=(:area,)) === stars
    check_meta_plot(t, [4,2,1], [5,2,0.5], [1,7], :purple, false)
    @test Tuple(Makie.widths(ax.finallimits[])) == (5,7) && geometry_events[] == 2
    @test (p.binding[], q.binding[]) === bindings

    B2 = fill(8, 3, 4)
    old = p.metadata[]
    updatedata!(p; rowdata=B2)
    @test stars.binding[].data.rowdata === B2 && p.metadata[] === old
    B2[3,1] = 9
    notifydata!(stars, :rowdata)
    @test p.binding[].revision == bindings[1].revision + 2 && q.binding[] === bindings[2]
    @test p.metadata[] === old && p.binding[].data.rowdata[3,1] == 9
    @test_throws ArgumentError updatedata!(q; rowdata=B2)
    @test_throws ArgumentError notifymeta!(q; rowdata=(:bad,))
    @test_throws ArgumentError notifymeta!(p; coldata=(:area,))
    @test_throws ArgumentError updatemeta!(p; coldata=[:name])
    @test_throws ArgumentError updatemeta!(stars; coldata=(extra=1:4,))
    @test_throws ArgumentError updatemeta!(q; rowweights=:unknown)
    @test_throws DimensionMismatch updatemeta!(p; rowdata=(area=1:4,))
    @test_throws ArgumentError updatemeta!(p; rowdata=(area=[0,1,1],))
    v[3] = -1
    @test_throws ArgumentError notifymeta!(p; rowdata=(:area,))
    @test p.metadata[] === old
    v[3] = 4
    notifymeta!(q)
    @test stars.metadata[].revision == old.revision + 1 && p.binding[].data.rowdata === B2
end

@testset "1A.3 Sources and targeted notifications" begin
    (; rows, cols, A, D, L) = metacells()
    rows.area .= rows.importance
    span = ReadLog(4, Int[])
    data = MatrixData(A; rowdata=rows, coldata=merge(cols, (; span)), rowweights=:importance)
    fig, ax, p = matrixplot(data; glyph=Bubble(), matrixticks=false, encode=(size=c -> c.rowweight/10,))
    q = matrixplot!(ax, data; glyph=Bubble())
    initial = matrixlayout(p)
    updatemeta!(p; rowweights=:area)
    @test matrixlayout(p) === initial && p.metadata[].values.rowweights === rows.area
    rows.importance[1] = 4
    notifymeta!(p; rowdata=(:importance,))
    @test matrixlayout(p) === initial && matrixlayout(q).y.widths == [1,2,1]
    notifymeta!(q)
    @test matrixlayout(q).y.widths == [4,2,1]
    rows.area[3] = 3
    notifymeta!(p; rowdata=(:area,))
    @test matrixlayout(p).y.widths == [1,2,3]
    updatemeta!(p; rowweights=rows.importance, rownames=rows.name)
    updatemeta!(p; rowdata=(importance=Float32[5,6,7], name=[:u,:v,:w]))
    @test p.metadata[].values.rowweights === rows.importance && p.metadata[].values.rownames === rows.name
    @test q.metadata[].values.rowdata.importance === rows.importance
    rows.importance[2] = 7
    notifymeta!(p)
    @test matrixlayout(p).y.widths == [4,7,1] && matrixlayout(q).y.widths == [4,2,1]
    notifymeta!(q)
    @test matrixlayout(q).y.widths == [4,7,1]
    updatemeta!(q; rowdata=(importance=Float32[4,7,1],), rowweights=:importance, rownames=:name)
    @test eltype(q.metadata[].values.rowweights) === Float32
    updatemeta!(p; rowdata=(area=[2,1,3],), rowweights=:area, rownames=:name)
    @test matrixlayout(p).y.widths == [2,1,3] && p.metadata[].values.rownames == [:u,:v,:w]

    _, _, r = matrixplot(data; glyph=Bubble(), layout=MatrixLayout(data; colperm=L.x.perm))
    updatemeta!(r; colweights=:span)
    @test matrixlayout(r).x.widths == [2,4,1,3] && !isempty(span.reads)
    empty!(span.reads)
    updatemeta!(r; colnames=:name, coldata=(name=[:a,:b,:c,:d],))
    @test isempty(span.reads) && r.metadata[].values.colnames == [:a,:b,:c,:d]

    t = metalayers()
    t.rows.group[1] = :A
    t.cols.group[2] = :Y
    notifymeta!(t.q; rowdata=(:group,), coldata=(:group,))
    @test Set(t.stars.index_map[]) == Set(1:9)
    old = t.q.metadata[].versions
    t.rows.group[3] = :B
    notifymeta!(t.stars; rowdata=(:group,))
    @test Set(t.stars.index_map[]) == Set([1,2,4,5,7,8])
    versions = t.p.metadata[].versions
    @test versions.rowdata.group > old.rowdata.group && versions.coldata === old.coldata
    @test versions.rowweights == old.rowweights && versions.rownames == old.rownames

    # The same field name on the two axes has separate geometry consumers.
    left, right = ReadLog(3, Int[]), ReadLog(4, Int[])
    both = MatrixData(A; rowdata=(group=left,), coldata=(group=right,),
                      rowweights=:group, colweights=:group)
    _, _, independent = matrixplot(both; glyph=Bubble())
    empty!(left.reads)
    empty!(right.reads)
    notifymeta!(independent; rowdata=(:group,))
    @test !isempty(left.reads) && isempty(right.reads)
end

function meta_snapshot(layers, ax)
    state = first(layers).metadata[]
    return (map(layer_snapshot, layers), state.sources, deepcopy(state.values), ax.finallimits[])
end

@testset "1A.4 Full metadata replacement" begin
    observe = Ref{Function}(identity)
    (; p, stars, q, fig, ax, N, rows, cols, Dg, L) = metalayers(observe=c -> observe[](c))
    layers = (p, stars, q)
    events = []
    function record(source)
        m = q.metadata[]
        push!(events, (source, p.binding[].data.value[1], q.binding[].data.value[1],
                       stars.metadata[].values.rownames[1], m.values.colnames[1],
                       m.sources.rowweights, p.geometry[].y.widths[1]))
    end
    observe[] = c -> record(:mask)
    on(_ -> record(:output), q.marker_colors)
    on(_ -> record(:binding), p.binding)
    old = meta_snapshot(layers, ax)
    matrices = merge(Dg.matrices, (value=fill(42,3,4),))
    for bad in ((;), (name=rows.name,), merge(rows, (extra=rows.name,)),
                (; rows.name, rows.group, rows.area, replaced=rows.importance))
        @test_throws ArgumentError updatedata!(stars, MatrixData(matrices; rowdata=bad))
        @test meta_snapshot(layers, ax) == old && isempty(events)
    end
    names = ["new","乙","丙"]
    reordered = (; rows.area, rows.group, name=names, rows.importance)
    D2 = MatrixData(matrices; rowdata=reordered, rowweights=:area)
    other = MatrixData(N; rowdata=rows)
    @test_throws ArgumentError updatedata!(p => D2, q => other)
    @test_throws ArgumentError updatedata!(p => D2, q => MatrixData(N; rowdata=reordered, rowweights=rows.area))
    @test meta_snapshot(layers, ax) == old && isempty(events)
    M = fill(2,3,4)
    aux = MatrixData(M; rowdata=deepcopy(reordered), coldata=merge(cols, (name=collect("ABCD"),)))
    updatedata!(stars => D2, q => aux)
    Makie.colorbuffer(fig)
    @test Set(first.(events)) == Set([:mask,:output,:binding])
    @test all(e -> e[2:end] == (42,2,"new",'A',:area,3), events)
    @test p.metadata[].values.rownames === names && q.metadata[].values.rowweights === rows.area
    @test matrixlayout(q).x === L.x
    updatedata!(q, MatrixData(N; colnames=cols.name))
    @test p.metadata[].values.colnames === cols.name && stars.metadata[].values.rownames === names
    @test p.binding[].data === matrices
    bad_names = copy(names)
    damaged = MatrixData(matrices; rowdata=merge(reordered, (name=bad_names,)))
    pop!(bad_names)
    empty!(events)
    @test_throws DimensionMismatch updatedata!(p, damaged)
    @test isempty(events) && p.metadata[].values.rownames === names
end

@testset "1A.4 Atomic resize with shared metadata" begin
    A, P, _, L = namedcells()
    D = MatrixData((value=A,p=P); rowdata=(name=["甲","乙"], area=[1,1]),
                   coldata=(name=["a","b","c"],), rownames=:name, colnames=:name,
                   rowweights=:area, colweights=[2,2,1])
    observe = Ref{Function}(identity)
    fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), matrixticks=false)
    stars = matrixplot!(p; glyph=Marker(:star5), mask=c -> (observe[](:stars); c.data.p < 0.05))
    q = matrixplot!(stars, [0 0 4; 0 0 0]; glyph=Bubble(), mask=c -> (observe[](:q); c.value > 0))
    q.visible = false
    temp = matrixplot!(p; glyph=Bubble())
    delete!(ax, temp)
    _, _, foreign = matrixplot(D; glyph=Bubble(), matrixticks=false)
    Makie.colorbuffer(fig)
    layers = (p,stars,q)
    old = meta_snapshot(layers, ax)
    events = []
    function record(source)
        m = stars.metadata[]
        v = q.metadata[].values
        push!(events, (source, shapes(p.binding[].data, q.binding[].data.value, stars.geometry[]),
                       length(v.rowdata.area), length(v.coldata.name), last(v.rownames), last(v.colnames),
                       m.sources.rowweights, v.rowweights === v.rowdata.area, p.geometry[].y.limits))
    end
    observe[] = record
    for layer in layers
        on(_ -> record(:output), layer.positions)
    end
    A3, P3, N3, _, L3 = resizedcells()
    matrices = (value=A3, p=P3)
    D3 = MatrixData(matrices; rowdata=(name=["甲","乙","丙"], area=[1,2,1]),
                    coldata=(name=["a","b"],), rownames=:name, colnames=:name,
                    rowweights=:area, colweights=[1,2])
    @test_throws DimensionMismatch updatedata!(stars => D3; layout=L3)
    @test_throws DimensionMismatch updatedata!(stars => matrices, q => N3; layout=L3)
    @test_throws DimensionMismatch updatedata!(stars => MatrixData(matrices; rowdata=D3.rowdata, colweights=[1,2]),
                                              q => N3; layout=L3)
    @test_throws DimensionMismatch updatedata!(stars => D3, q => N3; layout=L)
    @test_throws ArgumentError updatedata!(stars => D3, q => MatrixData(N3; rowweights=[1,2,1]); layout=L3)
    for invalid in (foreign, p, temp)
        @test_throws ArgumentError updatedata!(stars => D3, q => N3, invalid => D3; layout=L3)
        @test meta_snapshot(layers, ax) == old && isempty(events)
    end
    @test p.metadata[].values.rowdata === D.rowdata && q.metadata[].values.coldata === D.coldata
    @test p.binding[].data.value === A && matrixlayout(stars) === L
    updatedata!(stars => D3, q => N3; layout=L3)
    @test !isempty(events)
    @test all(e -> e[2:end] == (ntuple(_ -> (3,2), 4), 3, 2, "丙", "b", :area, true, (0,4)), events)
    @test Set(first.(events)) == Set([:stars,:q,:output])
    @test all(layer -> matrixlayout(layer) === L3, layers)
    @test ax.finallimits[] == Makie.Rect2d(0,0,3,4)
    c = MatrixMakie.CellContext(p.binding[].data, q.metadata[].values, L3, 1, 1)
    @test (c.i,c.j,c.value,c.rowname,c.colname) == (3,2,6,"丙","b")
    @test cellcenter(p,1,1) == Point2d(1,3.5)
    @test stars.index_map[] == [4] && isempty(q.index_map[])
    q.visible = true
    Makie.colorbuffer(fig)
    @test sort(q.index_map[]) == findall(>(0), vec(N3)) == [5,6]
    for layer in (stars,q), (k,index) in enumerate(layer.index_map[])
        @test only(layer.plots)[1][][k] == only(p.plots)[1][][findfirst(==(index), p.index_map[])]
    end
end

@testset "1A.4 Metadata lifetime" begin
    for together in (true, false)
        (; Dg, L) = metacells()
        fig = Figure()
        ax = Axis(fig[1,1])
        control = lines!(ax, [0,1], [0,1])
        baseline = subscriptions(ax)
        p = matrixplot!(ax, Dg; layout=L, glyph=Bubble())
        stars = matrixplot!(p; glyph=Marker(:star5), mask=c -> c.rowname == "X")
        q = matrixplot!(stars, zeros(3,4); glyph=Bubble())
        ctx = p.context[]
        node = ctx.graph.metadata
        delete!(ax, p)
        @test_throws ArgumentError updatemeta!(p; rownames=:name)
        @test_throws ArgumentError notifymeta!(p)
        names = ["X","Y","Z"]
        updatemeta!(q; rowdata=(name=names,))
        @test sort(stars.index_map[]) == [1,4,7,10]
        names[3] = "X"
        notifymeta!(stars; rowdata=(:name,))
        again = matrixplot!(q; glyph=Bubble(), mask=c -> c.rowname == "X")
        @test sort(again.index_map[]) == sort(stars.index_map[]) == [1,3,4,6,7,9,10,12]
        if together
            deletematrix!(q)
        else
            foreach(layer -> delete!(ax, layer), (stars, q, again))
        end
        @test isempty(ctx.layers) && isempty(ctx.graph.observerfunctions)
        @test isempty(node.parent.dependents) && !haskey(ctx.graph, :metadata)
        @test all(layer -> !haskey(layer, :metadata), (p,stars,q,again))
        @test subscriptions(ax) == baseline && ax.scene.plots == [control]
        @test all(layer -> isempty(layer.index_map[]), (p,stars,q,again))
    end
end
