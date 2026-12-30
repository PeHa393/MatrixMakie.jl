using CairoMakie

const blue = :steelblue
const encoding = (size=c -> c.value / 8, color=blue)

@testset "1.2a Pen and projection" begin
    pen = (cw=100, ch=60, cs=60, px=1)
    @test MatrixMakie.resolve(0.8, pen, cs) == 48
    @test MatrixMakie.resolve(0.8cs, pen, cs) == 48
    @test MatrixMakie.resolve(12px, pen, cs) == 12
    @test MatrixMakie.resolve(0.8cs - 2px, pen, cs) == 46
    @test MatrixMakie.resolve((cw + ch) / 2, pen, cs) == 80

    A, D, L = sixcells()
    fig = Figure(size=(500, 320), figure_padding=0)
    ax = Axis(fig[1, 1]; limits=(0, 5, 0, 2), aspect=nothing)
    hidedecorations!(ax)
    hidespines!(ax)
    @test_throws DimensionMismatch matrixplot!(ax, ones(3, 2); layout=L, glyph=Bubble())
    @test_throws ArgumentError matrixplot!(ax, MatrixData(A); layout=L, glyph=Bubble())
    @test isempty(ax.scene.plots)

    calls = Ref(0)
    counted = c -> (calls[] += 1; c.value / 8)
    p = matrixplot!(ax, D; layout=L, glyph=Bubble(), encode=(size=counted, color=blue))
    @test p isa MatrixPlot
    @test matrixlayout(p) === L
    @test cellcenter(p, 2, 3; index=:original) == cellcenter(L, 1, 1)
    @test cellrect(p, 1, 1) == cellrect(L, 1, 1)
    s = only(p.plots)
    @test s isa Makie.Scatter
    @test s.markerspace[] == :pixel
    counts = Int[]
    for (w, h, expected) in ((500, 320, [75 80 100; 37.5 20 40]),
                             (600, 160, [60 40 50; 30 10 20]))
        Makie.resize!(fig, w, h)
        img = Makie.colorbuffer(fig; px_per_unit=1)
        @test Tuple(Makie.widths(ax.scene.viewport[])) == (w, h)
        @test Tuple(Makie.widths(ax.finallimits[])) == (5, 2)
        @test only(p.plots) === s
        @test sort(p.index_map[]) == collect(1:6)
        @test length(s[1][]) == length(s.markersize[]) == length(s.color[]) == 6
        for (k, idx) in enumerate(p.index_map[])
            row, col = Tuple(findfirst(==(idx), [6 2 4; 5 1 3]))
            @test s[1][][k] == cellcenter(L, row, col)
            @test s.markersize[][k] ≈ Vec2f(expected[row, col])
            @test s.color[][k] == Makie.to_color(blue)
        end
        # Check the rendered disk across both axes, allowing one pixel at each edge.
        x, y = w ÷ 10, h ÷ 4
        ink(pixel) = RGBf(pixel).r < 0.65
        @test abs(count(ink, img[y, 1:2x]) - expected[1, 1]) <= 2
        @test abs(count(ink, img[1:2y, x]) - expected[1, 1]) <= 2
        push!(counts, calls[])
    end
    @test counts[1] > 0 && counts[2] == counts[1]
end

@testset "1.2b Automatic bounds and missing channels" begin
    A, D, L = sixcells()
    fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), encode=encoding,
                            axis=(title="Matrix", aspect=DataAspect()), figure=(size=(540, 350),))
    Makie.colorbuffer(fig)
    @test Makie.data_limits(p) == Makie.Rect3d(0, 0, 0, 5, 2, 0)
    @test Makie.boundingbox(p) == Makie.data_limits(p)
    @test Tuple(Makie.widths(ax.finallimits[])) == (5, 2)
    w, h = Makie.widths(ax.scene.viewport[])
    @test w < 540 && h < 350
    k = findfirst(==(6), p.index_map[])
    @test only(p.plots).markersize[][k] ≈ Vec2f(0.75 * min(w/5, h/2))

    f, a, q = matrixplot(D; layout=L, glyph=Bubble(),
        encode=(size=c -> c.value == 6 ? missing : 12px, color=c -> c.col == 1 ? :red : blue))
    Makie.colorbuffer(f)
    @test sort(q.index_map[]) == collect(1:5)
    @test length(only(q.plots)[1][]) == 5
    @test all(==(Vec2f(12)), only(q.plots).markersize[])
    @test only(q.plots).color[][findfirst(==(5), q.index_map[])] == Makie.to_color(:red)

    f, a, emptyplot = matrixplot(D; layout=L, glyph=Bubble(), encode=(size=NaN,))
    Makie.colorbuffer(f)
    @test isempty(only(emptyplot.plots)[1][]) && isempty(emptyplot.index_map[])
    @test Makie.data_limits(emptyplot) == Makie.data_limits(p)
    @test Tuple(Makie.widths(a.finallimits[])) == (5, 2)
    _, _, zero = matrixplot(fill(missing, 1, 1); glyph=Bubble(), encode=(size=0,))
    @test zero.index_map[] == [1]
    @test only(zero.plots).markersize[] == [Vec2f(0)]
    _, _, skipped = matrixplot(A; glyph=Bubble(), encode=(color=c -> c.i == 2 ? missing : :red,))
    @test sort(skipped.index_map[]) == [1, 3, 5]
    @test_throws "invalid bubble diameter" matrixplot(A; glyph=Bubble(), encode=(size=-1,))
end

@testset "1.3 Single binding updates" begin
    A, D, L = sixcells()
    calls = Ref(0)
    counted = c -> (calls[] += 1; c.value / 8)
    fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), encode=(size=counted, color=blue))
    Makie.colorbuffer(fig)
    s = only(p.plots)
    centers = copy(s[1][])
    indices = copy(p.index_map[])
    original = copy(s.markersize[])
    top = findfirst(==(6), indices)
    w, h = Makie.widths(ax.scene.viewport[])
    short = min(w / 5, h / 2)
    function check_frame(matrix, fraction)
        Makie.colorbuffer(fig)
        @test p.binding[].data.value === matrix
        @test matrixlayout(p) === L
        @test only(p.plots) === s
        @test p.index_map[] == indices
        @test s[1][] == centers
        expected = copy(original)
        expected[top] = Vec2f(short * fraction)
        @test s.markersize[] ≈ expected
    end

    check_frame(A, 0.75)
    A[2, 3] = 2
    notifydata!(p)
    check_frame(A, 0.25)

    B = copy(A)
    @test isequal(A, B) && A !== B
    before = calls[]
    updatedata!(p, B)
    check_frame(B, 0.25)
    @test calls[] > before
    B[2, 3] = 4
    notifydata!(p)
    check_frame(B, 0.5)
    A[2, 3] = 7
    notifydata!(p)
    check_frame(B, 0.5)
    before = calls[]
    notifydata!(p)
    check_frame(B, 0.5)
    @test calls[] > before

    before = calls[]
    @test_throws DimensionMismatch updatedata!(p, zeros(3, 2))
    @test_throws ArgumentError updatedata!(p, OffsetRows())
    check_frame(B, 0.5)
    @test calls[] == before
    B[2, 3] = 1
    notifydata!(p)
    check_frame(B, 0.125)

    C = Float64.(B)
    C[2, 3] = NaN
    updatedata!(p, C)
    Makie.colorbuffer(fig)
    @test sort(p.index_map[]) == collect(1:5)
    @test length(s[1][]) == length(s.markersize[]) == length(s.color[]) == 5
    C[2, 3] = 6
    notifydata!(p)
    check_frame(C, 0.75)

    delete!(ax, p)
    @test_throws ArgumentError matrixlayout(p)
    @test_throws ArgumentError notifydata!(p)
    @test_throws ArgumentError updatedata!(p, B)
end
