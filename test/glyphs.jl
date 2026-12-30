function localdisk!(pen; diameter=0.8, color=:steelblue)
    d = MatrixMakie.resolve(diameter, pen, cs)
    Makie.scatter!(pen, 0, 0; marker=Makie.Circle, markersize=d, color)
end

@testset "1C.1 Public function glyphs, defaults and units" begin
    A, D, L = sixcells()
    fig, ax = glyph_axis((300, 120))
    baseline = subscriptions(ax)
    one = c -> c.value == 6
    p = matrixplot!(ax, D; layout=L, glyph=localdisk!, mask=one, encode=c -> (color=:red,))
    Makie.colorbuffer(fig)
    @test Tuple(Makie.widths(ax.scene.viewport[])) == (300, 120)
    @test p.index_map[] == [6] && only(only(p.plots).markersize[]) == Vec2f(48)
    @test only(only(p.plots).color[]) == Makie.to_color(:red)
    for (diameter, expected) in ((0.8, 48), (0.8cs, 48), (12px, 12), (0.8cs - 2px, 46))
        q = matrixplot!(p; glyph=localdisk!, mask=one, encode=(; diameter))
        @test q.binding[] === p.binding[] && q.index_map[] == [6]
        @test only(only(q.plots).markersize[]) == Vec2f(expected)
        @test only(only(q.plots).color[]) == Makie.to_color(blue)
    end
    called = Ref(0)
    function counted!(pen; diameter)
        called[] += 1
        localdisk!(pen; diameter)
    end
    for diameter in (missing, Inf)
        q = matrixplot!(p; glyph=counted!, encode=(; diameter), missingcolor=:gray85)
        @test isempty(q.index_map[]) && called[] == 0
    end
    alphas = Int[]
    function transparent!(pen; alpha)
        push!(alphas, alpha)
        localdisk!(pen; color=RGBAf(0, 0, 1, alpha))
    end
    B = copy(A)
    q = matrixplot!(p, B; glyph=transparent!, mask=one, encode=c -> (alpha=0,))
    @test q.binding[].data.value === B && q.index_map[] == [6]
    @test !isempty(alphas) && all(iszero, alphas) && only(only(q.plots).color[]).alpha == 0
    active, layers = subscriptions(ax), copy(ax.scene.plots)
    @test_throws "unknown" matrixplot!(p, B; glyph=localdisk!, encode=(unknown=1,))
    @test subscriptions(ax) == active && ax.scene.plots == layers
    deletematrix!(p)
    @test subscriptions(ax) == baseline
end

@testset "1C.2 Circle projection, pixels and original indices" begin
    _, D, L = sixcells()
    builtin, custom = Ref(0), Ref(0)
    f1, ax1 = glyph_axis((500, 320))
    f2, ax2 = glyph_axis((500, 320))
    p = matrixplot!(ax1, D; layout=L, glyph=Bubble(),
                    encode=(size=c -> (builtin[] += 1; c.value / 8), color=blue))
    q = matrixplot!(ax2, D; layout=L, glyph=localdisk!,
                    encode=(diameter=c -> (custom[] += 1; c.value / 8), color=blue))
    s1, s2 = only(p.plots), only(q.plots)
    ink(pixel) = RGBf(pixel).r < 0.65
    for (w, h, expected) in ((500, 320, [75 80 100; 37.5 20 40]),
                             (600, 160, [60 40 50; 30 10 20]))
        for (fig, ax, layer, s) in ((f1, ax1, p, s1), (f2, ax2, q, s2))
            Makie.resize!(fig, w, h)
            image = Makie.colorbuffer(fig; px_per_unit=1)
            @test Tuple(Makie.widths(ax.scene.viewport[])) == (w, h)
            @test Tuple(Makie.widths(ax.finallimits[])) == (5, 2)
            @test only(layer.plots) === s && s isa Makie.Scatter
            @test s.marker[] == Makie.to_spritemarker(Makie.Circle)
            @test sort(layer.index_map[]) == collect(1:6)
            for (k, idx) in enumerate(layer.index_map[])
                row, col = Tuple(findfirst(==(idx), [6 2 4; 5 1 3]))
                @test s[1][][k] == cellcenter(L, row, col)
                @test s.markersize[][k] ≈ Vec2f(expected[row, col])
                @test s.color[][k] == Makie.to_color(blue)
            end
            x, y = w ÷ 10, h ÷ 4
            @test abs(count(ink, image[y, 1:2x]) - expected[1, 1]) <= 2
            @test abs(count(ink, image[1:2y, x]) - expected[1, 1]) <= 2
        end
        @test builtin[] == custom[] == 6
    end
    deletematrix!(p)
    deletematrix!(q)
end

@testset "1C.2 Batch size, layering and lifetime" begin
    (; D, L) = metacells()
    fig = Figure()
    ax = Axis(fig[1, 1])
    t = matrixplot!(ax, D; layout=L, glyph=Tile(), encode=(color=:value => identity,))
    MatrixMakie.force_rectangles!(t)
    b = matrixplot!(t; glyph=Bubble())
    d = matrixplot!(t; glyph=localdisk!)
    Makie.colorbuffer(fig)
    for layer in (t, b, d)
        @test sort(layer.index_map[]) == collect(1:12)
        scatter = only(filter(s -> s isa Makie.Scatter, layer.plots))
        @test length(scatter[1][]) == length(scatter.markersize[]) == length(scatter.color[]) == 12
    end
    deletematrix!(t)

    _, D, L = sixcells()
    fig, ax = glyph_axis((500, 320))
    baseline = subscriptions(ax)
    tiles = matrixplot!(ax, D; layout=L, glyph=Tile(), encode=(color=:white,))
    MatrixMakie.force_rectangles!(tiles)
    disks = matrixplot!(tiles; glyph=localdisk!, encode=(diameter=c -> c.value / 8, color=blue))
    stars = matrixplot!(tiles; glyph=Marker(:star5), encode=(color=:black, size=0.3))
    layers = [tiles, disks, stars]
    children = [only(filter(s -> s isa Makie.Scatter, layer.plots)) for layer in layers]
    image = Makie.colorbuffer(fig; px_per_unit=1)
    @test ax.scene.plots == layers
    @test RGBf(image[80, 50]) == RGBf(0, 0, 0)
    top = findfirst(==(6), tiles.index_map[])
    @test children[1].markerspace[] == :data && children[1].markersize[][top] == Vec2f(1, 1)
    @test children[2].markersize[][findfirst(==(6), disks.index_map[])] ≈ Vec2f(75)
    for (mask, expected) in ((c -> c.value != 6, collect(1:5)), (c -> false, Int[]), (nothing, collect(1:6)))
        for layer in layers
            Makie.update!(layer; mask)
        end
        Makie.colorbuffer(fig)
        for (layer, child) in zip(layers, children)
            @test sort(layer.index_map[]) == expected
            @test length(child[1][]) == length(child.markersize[]) == length(child.color[]) == length(expected)
            @test child in layer.plots
        end
    end
    matrixvisible!(disks, false)
    @test all(layer -> isempty(layer.index_map[]), layers)
    @test all(child -> !child.visible[], children)
    matrixvisible!(stars, true)
    @test all(layer -> sort(layer.index_map[]) == collect(1:6), layers)
    @test all(child -> child.visible[], children)
    delete!(ax, tiles)
    @test isempty(tiles.index_map[]) && ax.scene.plots == [disks, stars]
    deletematrix!(stars)
    @test all(layer -> isempty(layer.index_map[]) && isempty(layer.plots), layers)
    @test isempty(ax.scene.plots) && subscriptions(ax) == baseline
end

struct MyDisk end
MatrixMakie.draw!(pen, ::MyDisk, params) = localdisk!(pen; params...)

function oblong!(pen; angle=0, ratio=1, major=0.86, color=:steelblue)
    d = MatrixMakie.resolve(major, pen, cs)
    Makie.scatter!(pen, 0, 0; marker=Makie.Circle, markersize=(d, d/ratio), rotation=angle, color)
end

function positioned_axis(m, n; side=100)
    f = Figure(size=(n * side, m * side), figure_padding=0)
    ax = Axis(f[1, 1]; limits=(0, n, 0, m), aspect=nothing)
    hidedecorations!(ax)
    hidespines!(ax)
    return f, ax
end

@testset "4.3a Local units, offsets, object dispatch and styles" begin
    pen = MatrixMakie.legend_pen(100, 60)
    for (size, expected) in (((0.8, 0.8), Vec2f(48)), ((0.8cw, 0.8ch), Vec2f(80, 48)),
                             ((0.8cs - 2px, 12px), Vec2f(46, 12)))
        MatrixMakie.draw!(pen, Marker(Makie.Circle), (; size, marker=Makie.Circle, rotation=0, color=:red))
        @test only(last(pen.batches).diameters) == expected
    end
    Makie.scatter!(pen, 0, 0; color=:red, markersize=0.8)
    @test only(last(pen.batches).diameters) == Vec2f(0.8)
    @test_throws ArgumentError Makie.scatter!(pen, 0, 0; color=:blue, markersize=(-1e-50, 5))
    @test_throws MethodError Makie.scatter!(pen, 0, 0; color=:blue, markersize=2, badarg=1)
    @test_throws ArgumentError Makie.linesegments!(pen, [(0, 0)]; color=:red)
    @test_throws ArgumentError Makie.linesegments!(pen, [(0, 0),(1, 2)]; color=:red, linewidth=-1px)
    @test_throws ArgumentError Makie.text!(pen, 0, 0; color=:red, text="1", fontsize=-1)

    _, D, L = sixcells()
    fig, ax = glyph_axis((500, 320))
    baseline = subscriptions(ax)
    calls = Ref(0)
    one = c -> c.value == 6
    mark!(pen; marksize, markcolor) =
        Makie.scatter!(pen, 0.25cw, 0.25cs; markersize=marksize, color=markcolor)
    p = matrixplot!(ax, D; layout=L, glyph=mark!, mask=one, style=(glyph=(marksize=12px,),),
                    encode=(markcolor=c -> (calls[] += 1; :red),))
    for (w, h, y) in ((500, 320, 1.65625), (600, 160, 1.75))
        Makie.resize!(fig, w, h)
        Makie.colorbuffer(fig)
        @test only(only(p.plots)[1][]) ≈ Point2d(0.75, y)
        @test only(only(p.plots).markersize[]) == Vec2f(12)
        @test calls[] == 1
    end
    q = matrixplot!(p; glyph=MyDisk())
    r = matrixplot!(p; glyph=Bubble())
    @test q.index_map[] == r.index_map[]
    @test only(q.plots).markersize[] == only(r.plots).markersize[]
    @test only(q.plots).color[] == only(r.plots).color[]
    for (style, encode, expected) in (((;), (;), 0.86), ((glyph=(major=0.7,),), (;), 0.7),
            ((glyph=(major=0.7,),), (major=0.6,), 0.6), ((glyph=(major=0.7,),), (major=missing,), missing))
        a = matrixplot!(p; glyph=oblong!, mask=one, style, encode)
        if ismissing(expected)
            @test isempty(a.index_map[])
        else
            @test only(only(a.plots).markersize[]) ≈ Vec2f(expected * 80)
        end
    end
    ctx = p.context[]
    state() = (copy(ax.scene.plots), copy(ctx.layers), Set(keys(ctx.graph.inputs)), subscriptions(ax))
    active = state()
    @test_throws "majro" matrixplot!(p, D; glyph=oblong!, style=(glyph=(majro=0.6,),))
    @test_throws "majro" matrixplot!(p; glyph=Marker(Makie.Circle), encode=(majro=0.6,))
    @test state() == active
    deletematrix!(p)
    @test subscriptions(ax) == baseline

    kwargs_seen = Ref{NamedTuple}()
    inspect!(pen; kwargs...) = (kwargs_seen[] = (; kwargs...))
    firstlayer = matrixplot!(ax, D; layout=L, glyph=Bubble(), style=(glyph=(size=0.9, color=:red),))
    matrixplot!(firstlayer; glyph=inspect!, style=(glyph=(marksize=0.7,),), encode=(markcolor=:blue,))
    @test kwargs_seen[] == (marksize=0.7, markcolor=:blue)
    deletematrix!(firstlayer)
    custom = matrixplot!(ax, D; glyph=inspect!, style=(glyph=(marksize=0.7,markcolor=:blue),))
    matrixplot!(custom; glyph=localdisk!)
    @test isempty(matrixplot!(custom; glyph=oblong!).glyph_style[])
    deletematrix!(custom)
end

@testset "4.3a Signed ellipse projection and marker equivalence" begin
    A = [-1.0 -0.5 0.0 0.5 1.0]
    fig, ax = positioned_axis(1, 5)
    p = matrixplot!(ax, A; glyph=oblong!, encode=(
        angle=Source(:value, sign) => Levels(-1 => -π/4, 0 => 0, 1 => π/4),
        ratio=Source(:value, abs) => Scale(domain=(0,1), range=(1,5)), color=:black))
    img = Makie.colorbuffer(fig; px_per_unit=1)
    fig2, ax2 = positioned_axis(1, 5)
    q = matrixplot!(ax2, A; glyph=Marker(Makie.Circle), encode=(
        rotation=c -> sign(c.value) * π/4, size=c -> (0.86, 0.86 / (1+4abs(c.value))), color=:black))
    @test img == Makie.colorbuffer(fig2; px_per_unit=1)
    @test only(p.plots).markersize[] ≈ [Vec2f(86, 86/r) for r in (5,3,1,3,5)]
    @test only(q.plots).markersize[] == only(p.plots).markersize[]
    @test only(p.batches[]).rotations ≈ [-π/4, -π/4, 0, π/4, π/4]
    for i in 1:5
        x = 100i - 50
        for d in (-22, 22)
            @test (RGBf(img[50+d, x+d]).r < 0.1) == (i <= 3)
            @test (RGBf(img[50-d, x+d]).r < 0.1) == (i >= 3)
        end
    end
    deletematrix!(p)
    deletematrix!(q)
end

function fringed!(pen; label=false)
    Makie.scatter!(pen, 0, 0; markersize=0.8cs, color=:navy)
    if label
        Makie.text!(pen, 0, 0; text="A", fontsize=12, color=:white)
    else
        Makie.linesegments!(pen, [(-0.4cs, 0), (0.4cs, 0)]; linewidth=4, color=:yellow)
        Makie.scatter!(pen, 0, 0; markersize=0.2cs, color=:red)
    end
end

@testset "4.3b Command order, batch counts and endpoint picks" begin
    counts = []
    for (m, n) in ((2, 3), (3, 4), (11, 11))
        fig, ax = positioned_axis(m, n; side=50)
        before = subscriptions(ax)
        p = matrixplot!(ax, ones(m,n); glyph=fringed!)
        image = Makie.colorbuffer(fig; px_per_unit=1)
        push!(counts, subscriptions(ax) .- before)
        @test length(p.plots) == 3
        a, b, c = p.plots
        @test a isa Makie.Scatter && b isa Makie.LineSegments && c isa Makie.Scatter
        @test length(a[1][]) == length(c[1][]) == m * n
        @test length(b[1][]) == length(b.linewidth[]) == 2m * n
        @test p.batch_indices[][1] == p.batch_indices[][2][2:2:end] == p.batch_indices[][3] == 1:m*n
        @test RGBf(image[25, 25]) == RGBf(1, 0, 0)
        @test RGBf(image[25, 35]) == RGBf(1, 1, 0)
        @test RGBf(image[35, 25]).b > 0.45
        Makie.update!(p; encode=(label=true,))
        Makie.colorbuffer(fig)
        @test length(p.plots) == 2 && p.plots[1] === a && p.plots[2] isa Makie.Text
        @test p.batch_indices[] == [collect(1:m*n), collect(1:m*n)]
        deletematrix!(p)
        @test isempty(p.batch_indices[]) && subscriptions(ax) == before
    end
    @test all(==(first(counts)), counts)
end

@testset "4.3b Empty, conditional and visible text commands" begin
    f, ax = positioned_axis(1, 2)
    before = subscriptions(ax)
    p = matrixplot!(ax, ["-0.85" "am"]; glyph=NumberGlyph(), encode=(text=c -> c.value,))
    child = only(p.plots)
    for (labels, picks) in ((["-0.85" "am"], [1,1,1,1,1,2,2]), (["" "π"], [2]),
                            (["0.79" "gear"], [1,1,1,1,2,2,2,2]))
        updatedata!(p, labels)
        Makie.colorbuffer(f)
        @test only(p.plots) === child && child.text[] == filter(!isempty, vec(labels))
        @test length(child.glyphindices[]) == length(picks)
        @test only(p.batch_indices[]) == picks
        @test p.index_map[] == unique(picks)
        Makie.update!(p; visible=false)
        @test isempty(p.batch_indices[]) && isempty(p.index_map[])
        Makie.update!(p; visible=true)
        @test only(p.batch_indices[]) == picks
    end
    delete!(ax, p)
    @test subscriptions(ax) == before && isempty(p.batch_indices[])

    function maybe!(pen; n)
        n <= 0 && return
        Makie.scatter!(pen, 0, 0; markersize=0.7cs, color=:black)
        n > 1 && Makie.text!(pen, 0, 0; text="π", color=:white)
    end
    q = matrixplot!(ax, [0 0]; glyph=maybe!, encode=(n=c -> c.value,))
    @test isempty(q.index_map[])
    for (A, expected) in (([0 2], [[2], [2]]), ([2 1], [[1, 2], [1]]),
                          ([1 1], [[1, 2]]), ([0 0], [Int[]]), ([2 2], [[1, 2], [1, 2]]))
        updatedata!(q, A)
        Makie.colorbuffer(f)
        @test q.batch_indices[] == expected
        @test length(q.plots) == length(expected)
    end
    deletematrix!(q)
    @test subscriptions(ax) == before
end

@testset "4.3b Overlapping transparent commands retain cell order" begin
    function overlapping!(pen; first)
        if first
            Makie.scatter!(pen, 0, 0; markersize=20, color=:black)
            Makie.linesegments!(pen, [(-5, 0), (5, 0)]; linewidth=2, color=:red)
            Makie.scatter!(pen, 0.5cw, 0; markersize=40, color=(:blue, 0.5))
        else
            Makie.scatter!(pen, -0.5cw, 0; markersize=40, color=(:red, 0.5))
        end
    end
    f, ax = positioned_axis(1, 2)
    p = matrixplot!(ax, [0 1]; glyph=overlapping!, encode=(first=c -> c.j == 1,))
    f2, ax2 = positioned_axis(1, 2)
    for color in (:blue, :red)
        Makie.scatter!(ax2, [Point2d(1,0.5)]; marker=Makie.Circle, markersize=40,
                       color=(color, 0.5), strokewidth=0)
    end
    pixel(fig) = Makie.colorbuffer(fig; px_per_unit=1)[50,100]
    @test pixel(f) == pixel(f2)
    @test p.batch_indices[][3] == [1, 2]
    deletematrix!(p)
end

@testset "4.3b Per-segment widths and multiple endpoints" begin
    function caps!(pen; width)
        Makie.linesegments!(pen, [(-0.3cw, -0.2ch), (0.3cw, -0.2ch),
                                  (-0.3cw, 0.2ch), (0.3cw, 0.2ch)]; linewidth=width, color=:black)
    end
    f, ax = positioned_axis(1, 2)
    p = matrixplot!(ax, [2 6]; glyph=caps!, encode=(width=c -> c.value,))
    Makie.colorbuffer(f)
    child = only(p.plots)
    @test child.linewidth[] == [2,2,2,2,6,6,6,6]
    @test only(p.batch_indices[])[2:2:end] == p.index_map[] == [1,1,2,2]
    @test first(child[1][]) ≈ Point2d(0.2,0.3)
    @test last(child[1][]) ≈ Point2d(1.8,0.7)
    deletematrix!(p)
end
