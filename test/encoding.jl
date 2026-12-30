function glyph_axis(size)
    fig = Figure(; size, figure_padding=0)
    ax = Axis(fig[1, 1]; limits=(0, 5, 0, 2), aspect=nothing)
    hidedecorations!(ax)
    hidespines!(ax)
    return fig, ax
end

@testset "1B.2 Selection, whole-cell encoding and defaults" begin
    _, D, L = sixcells()
    fig, ax = glyph_axis((300, 120))
    checks, seen = Ref(0), NTuple{4,Int}[]
    selected = c -> (checks[] += 1; c.value == 6)
    function encode_one(c)
        c.value == 6 || error("encoded an unselected cell")
        push!(seen, (c.row, c.col, c.i, c.j))
        return (size=0.8, color=:red)
    end
    p = matrixplot!(ax, D; layout=L, glyph=Bubble(), mask=selected, encode=encode_one,
                    style=(glyph=(color=:gray, size=12px),))
    Makie.colorbuffer(fig)
    @test Tuple(Makie.widths(ax.scene.viewport[])) == (300, 120)
    @test p.index_map[] == [6] && checks[] == 6 && seen == [(1, 1, 2, 3)]
    @test only(only(p.plots).color[]) == Makie.to_color(:red)
    @test only(only(p.plots).markersize[]) == Vec2f(48)
    Makie.update!(p; mask=c -> false)
    @test isempty(p.index_map[]) && length(seen) == 1
    one = c -> c.value == 6
    for (encode, color, size) in ((c -> (;), :gray, 12),
                                  (c -> (color=:red,), :red, 12),
                                  ((size=12px,), :gray, 12))
        q = matrixplot!(p; glyph=Marker(:star5), mask=one, encode,
                        style=encode isa NamedTuple ? (glyph=(size=0.8,),) : (;))
        @test q.index_map[] == [6]
        @test only(only(q.plots).color[]) == Makie.to_color(color)
        @test only(only(q.plots).markersize[]) == Vec2f(size)
    end
    skipped = matrixplot!(p; glyph=Bubble(), mask=one, encode=c -> nothing, missingcolor=:gray85)
    @test isempty(skipped.index_map[]) && isempty(only(skipped.plots)[1][])
    @test_throws "NamedTuple" matrixplot!(p; glyph=Bubble(), encode=c -> 1)
    for invalid in (missing, NaN, Inf, -Inf)
        q = matrixplot!(p; glyph=Bubble(), mask=one, encode=(color=invalid,), missingcolor=:gray85)
        @test q.index_map[] == [6] && only(only(q.plots).color[]) == Makie.to_color(:gray85)
        Makie.update!(q; missingcolor=nothing)
        @test isempty(q.index_map[])
        for encode in ((size=invalid,), c -> (size=invalid, color=missing))
            r = matrixplot!(p; glyph=Marker(:star5), mask=one, encode, missingcolor=:gray85)
            @test isempty(r.index_map[]) && isempty(only(r.plots).markersize[])
        end
    end
    z = matrixplot!(p; glyph=Bubble(), mask=one, encode=c -> (size=0, color=RGBAf(1, 0, 0, 0)))
    @test z.index_map[] == [6] && only(only(z.plots).markersize[]) == Vec2f(0)
    @test only(only(z.plots).color[]).alpha == 0
    deletematrix!(p)
end

@testset "1B.2 Tile selection and missing-value priority" begin
    _, D, L = sixcells()
    checks, calls = Ref(0), Ref(0)
    fig, ax, p = matrixplot(D; layout=L, glyph=Tile(),
        mask=c -> (checks[] += 1; c.value == 6),
        encode=c -> (calls[] += 1; (color=missing,)),
        style=(glyph=(color=:red,),))
    @test isempty(p.index_map[]) && (checks[], calls[]) == (6, 1)
    Makie.update!(p; missingcolor=:gray85)
    @test p.index_map[] == [6]
    @test only(only(filter(s -> s isa Makie.Scatter, p.plots)).color[]) == Makie.to_color(:gray85)
    for (channels, color) in ((nothing, nothing), ((;), :red), ((color=:blue,), :blue))
        q = matrixplot!(p; glyph=Tile(), mask=c -> c.value == 6, encode=c -> channels)
        if isnothing(color)
            @test isempty(q.index_map[])
        else
            @test q.index_map[] == [6]
            @test only(only(filter(s -> s isa Makie.Scatter, q.plots)).color[]) == Makie.to_color(color)
        end
    end
    deletematrix!(p)
end

@testset "1B.3 Tile, marker and independent binding dependencies" begin
    A, D, L = sixcells()
    U = A .+ 1
    bounds = MatrixData((value=A, lower=A .- 1, upper=U); colweights=D.colweights)
    upper, lower, other = CountPreparation(0, 0), CountPreparation(0, 0), CountPreparation(0, 0)
    checks, gap = Ref(0), Ref(0)
    fig, ax, p = matrixplot(bounds; layout=L, glyph=Tile(), mask=c -> (checks[] += 1; true),
                            encode=(color=Source(:upper, upper) => identity,))
    q = matrixplot!(p; glyph=Bubble(), encode=(color=Source(:lower, lower) => identity,))
    r = matrixplot!(p, copy(A); glyph=Tile(), encode=(color=Source(:value, other) => identity,))
    delta = matrixplot!(p; glyph=Marker(:star5), mask=c -> c.value == 6,
                        encode=c -> (size=(gap[] = c.data.upper - c.data.lower) * px,))
    function preparations()
        Makie.colorbuffer(fig)
        return (upper.calls, lower.calls, other.calls)
    end
    @test preparations() == (1, 1, 1)
    @test (checks[], upper.values, gap[]) == (6, 12, 2)
    @test only(only(delta.plots).markersize[]) == Vec2f(2)
    for (select, expected) in ((c -> c.value == 6, [6]), (c -> false, Int[]), (c -> true, collect(1:6)))
        before = (checks[], upper.values)
        Makie.update!(p; mask=c -> (checks[] += 1; select(c)))
        @test preparations() == (1, 1, 1)
        @test (checks[], upper.values) .- before == (6, length(expected))
        @test sort(p.index_map[]) == expected
        @test domain(p.rules[].color.prepared) == (2, 7)
        @test domain(q.rules[].color.prepared) == (0, 5)
    end
    U2 = copy(U)
    updatedata!(q; upper=U2)
    @test preparations() == (2, 1, 1) && p.binding[].data.upper === U2
    U2[2, 3] = 12
    notifydata!(p, :upper)
    @test preparations() == (3, 1, 1) && gap[] == 7
    @test only(only(delta.plots).markersize[]) == Vec2f(7)
    @test domain(p.rules[].color.prepared) == (2, 12)
    @test domain(q.rules[].color.prepared) == (0, 5)
    U[2, 3] = 99
    notifydata!(p, :upper)
    @test preparations() == (4, 1, 1) && domain(p.rules[].color.prepared) == (2, 12)
    notifydata!(p)
    @test preparations() == (5, 2, 1)
    updatedata!(q, q.binding[].data)
    @test preparations() == (6, 3, 1)
    notifydata!(p, r)
    @test preparations() == (7, 4, 2)
    counts = (checks[], upper.values, lower.values, other.values)
    Makie.resize!(fig, 560, 330)
    Makie.update!(p; colormap=:plasma)
    @test preparations() == (7, 4, 2)
    @test counts == (checks[], upper.values, lower.values, other.values)
    deletematrix!(p)
end

@testset "1B.3 Matrix names, shared metadata and layout dependencies" begin
    (; A, Dg, L, rows, cols) = metacells()
    group = CountPreparation(0, 0)
    fig = Figure()
    ax = Axis(fig[1, 1])
    p = matrixplot!(ax, Dg; layout=L, glyph=Tile(), encode=(color=Source(:group, group) => identity,))
    seen = []
    function read_group(c)
        push!(seen, (c.data.group, c.rowdata.group, c.coldata.group, c.data.rowdata, c.rowname, c.height))
        return (color=:blue,)
    end
    q = matrixplot!(p; glyph=Bubble(), mask=c -> (c.row, c.col) == (1, 3), encode=read_group)
    r = matrixplot!(p, A; glyph=Tile(), encode=(color=:value => identity,))
    geometry_events = Ref(0)
    on(_ -> geometry_events[] += 1, p.geometry)
    function observed()
        Makie.colorbuffer(fig)
        @test group.calls == 1 && domain(p.rules[].color.prepared) == (101, 112)
        @test q.index_map[] == [3]
        return last(seen)
    end
    @test observed() == (103, :A, :Y, 7, "丙", 1)
    updatemeta!(r; rowdata=(group=[:A, :A, :B],))
    @test observed() == (103, :B, :Y, 7, "丙", 1)
    cols.group[1] = :Z
    notifymeta!(q; coldata=(:group,))
    @test observed() == (103, :B, :Z, 7, "丙", 1)
    old = p.metadata[]
    B = fill(8, 3, 4)
    updatedata!(p; rowdata=B)
    @test observed() == (103, :B, :Z, 8, "丙", 1)
    @test q.binding[].data.rowdata === B && q.metadata[] === old
    updatemeta!(r; rowdata=(name=["a", "b", "c"],))
    @test observed() == (103, :B, :Z, 8, "c", 1)
    @test geometry_events[] == 0
    updatemeta!(r; rowweights=:area)
    @test observed() == (103, :B, :Z, 8, "c", 3)
    @test geometry_events[] == 1 && matrixlayout(p).y.centers == [4.5, 2, 0.5]
    area = copy(rows.area)
    before = length(seen)
    updatemeta!(r; rowdata=(; area))
    @test observed()[end] == 3 && length(seen) > before
    @test q.metadata[].values.rowweights === area && geometry_events[] == 1
    rows.area[3] = 99
    notifymeta!(r; rowdata=(:area,))
    @test observed()[end] == 3 && geometry_events[] == 1
    area[3] = 4
    notifymeta!(q; rowdata=(:area,))
    @test observed()[end] == 4 && geometry_events[] == 2
    @test matrixlayout(p).y.centers == [5, 2, 0.5]
    deletematrix!(q)
end
