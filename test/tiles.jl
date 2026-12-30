using MatrixMakie: domain

function ordinary!(p)
    haskey(p, :use_heatmap) && MatrixMakie.force_rectangles!(p)
    return only(filter(s -> s isa Makie.Scatter, p.plots))
end

@testset "3.2a Tile defaults, styles and validation" begin
    A, D, L = sixcells()
    fig = Figure()
    ax = Axis(fig[1, 1])
    baseline = subscriptions(ax)
    for input in (A, (value=A,), MatrixData(A))
        p = matrixplot!(ax, input)
        @test p.glyph[] isa Tile
        @test p.rules[].color.source === Source(:value)
        @test p.encoded[].colors ≈ [0, 0.6, 0.2, 0.8, 0.4, 1]
        delete!(ax, p)
    end
    @test subscriptions(ax) == baseline

    B = [1.0 2 missing; 2 3 1]
    p = matrixplot!(ax, B; glyph=Tile(), style=(glyph=(color=:gray,),))
    @test length(p.index_map[]) == 6
    @test all(==(Makie.to_color(:gray)), ordinary!(p).color[])
    for glyph in (Bubble(), Tile(), Marker(:star5))
        q = matrixplot!(p; glyph, encode=(color=:red,), style=(glyph=(color=:green,),))
        @test length(q.index_map[]) == 6
        @test all(==(Makie.to_color(:red)), ordinary!(q).color[])
        skipped = matrixplot!(q; glyph, encode=(color=missing,))
        @test isempty(skipped.index_map[])
        @test isempty(ordinary!(skipped)[1][])
    end
    @test all(==(Makie.to_color(:gray)), ordinary!(matrixplot!(p; glyph=Tile())).color[])
    independent = matrixplot!(p, A; glyph=Tile(), encode=(color=:value => identity,))
    @test domain(independent.rules[].color.prepared) == (1, 6)
    @test independent.binding[] !== p.binding[]
    @test length(independent.index_map[]) == 6
    ctx = p.context[]
    state() = (copy(ax.scene.plots), length(ctx.layers), Set(keys(ctx.graph.inputs)), subscriptions(ax))
    active = state()
    for cr in ((1,6), (1,0), (1,1), (0,Inf), (-Inf,0))
        @test_throws "color" matrixplot!(p, A; colorrange=cr)
        @test state() == active
    end
    @test_throws "size" matrixplot!(p; glyph=Tile(), encode=(size=1,))
    @test_throws "Tile" matrixplot!(p; glyph=Tile(), style=(glyph=(size=1,),))
    @test_throws "color" matrixplot!(p, fill("x", 2, 3))
    @test_throws "value" matrixplot!(p, fill("x", 2, 3))
    @test_throws "colorrange" matrixplot!(p; glyph=Tile(), encode=(color=1,), mask=c -> false)
    @test_throws "colorrange" matrixplot!(p; glyph=Tile(), encode=(color=c -> 1,))
    @test state() == active
    calls = Ref(0)
    direct = matrixplot!(p, A; glyph=Tile(), encode=(color=c -> (calls[] += 1; c.value),),
                         colorrange=(2, 5), lowclip=:black, highclip=:red)
    @test direct.encoded[].colors == vec(A)
    colors = ordinary!(direct).color[]
    @test colors[1] == Makie.to_color(:black) && colors[6] == Makie.to_color(:red)
    Makie.update!(direct; colorrange=(0, 8))
    @test ordinary!(direct).color[] != colors && calls[] == 6
    deletematrix!(p)
    @test baseline == subscriptions(ax)
    with_theme(Theme(MatrixPlot=(style=(glyph=(color=:gold,),),))) do
        f, a, layer = matrixplot(A; glyph=Tile())
        @test all(==(Makie.to_color(:gold)), ordinary!(layer).color[])
        delete!(a, layer)
        f, a, layer = matrixplot(A; glyph=Tile(), style=(glyph=(color=:red,),))
        q = matrixplot!(layer; glyph=Bubble())
        @test all(==(Makie.to_color(:red)), only(q.plots).color[])
        deletematrix!(layer)
    end
end

@testset "3.2b Effective rectangles and original indices" begin
    A, D, L = sixcells()
    fig, ax, p = matrixplot(D; layout=L, colormap=:viridis)
    s = ordinary!(p)
    q = matrixplot!(p; glyph=Tile(), encode=(color=:value => identity,))
    @test ordinary!(q).color[] == s.color[]
    @test q.index_map[] == p.index_map[]
    delete!(ax, q)
    centers = [(2, 0.5), (2, 1.5), (4, 0.5), (4, 1.5), (0.5, 0.5), (0.5, 1.5)]
    for (mask, n) in ((nothing, 6), (c -> c.value != 6, 5), (c -> false, 0), (nothing, 6))
        Makie.update!(p; mask)
        Makie.colorbuffer(fig)
        @test s.markerspace[] == :data && s.strokewidth[] == 0
        @test length(s[1][]) == length(s.markersize[]) == length(s.color[]) == n
        @test sort(p.index_map[]) == collect(1:n)
        @test Makie.data_limits(p) == Makie.Rect3d(0, 0, 0, 5, 2, 0)
        @test Tuple(s.colorrange[]) == (0, 1)
        for (k, idx) in enumerate(p.index_map[])
            @test s[1][][k] == Point2d(centers[idx])
            @test s.markersize[][k] == Vec2f(idx > 4 ? 1 : 2, 1)
            @test s.color[][k] ≈ Float32((A[idx] - 1) / 5)
        end
    end
    deletematrix!(p)

    for bad in (missing, NaN, Inf, -Inf)
        B = [1.0 2 bad; 2 3 1]
        fig, ax, p = matrixplot(B)
        s = ordinary!(p)
        for substitute in (nothing, :gray85, nothing)
            Makie.update!(p; missingcolor=substitute)
            Makie.colorbuffer(fig)
            @test domain(p.rules[].color.prepared) == (1,3)
            @test p.index_map[] == (isnothing(substitute) ? [1,2,3,4,6] : collect(1:6))
            @test length(s[1][]) == length(p.index_map[])
            if !isnothing(substitute)
                @test s.computed_color[][5] == Makie.to_color(:gray85)
            end
        end
        Makie.update!(p; mask=c -> c.j != 3, missingcolor=:gray85)
        @test p.index_map[] == collect(1:4)
        updatedata!(p, fill(bad, 2, 3))
        Makie.update!(p; mask=nothing, missingcolor=nothing)
        @test isempty(p.index_map[]) && isnothing(domain(p.rules[].color.prepared))
        delete!(ax, p)
    end
end
