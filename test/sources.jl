# Count actual preparation calls independently of observations and selected cells.
mutable struct CountPreparation
    calls::Int
    values::Int
end
(f::CountPreparation)(x) = (f.values += 1; x)

function MatrixMakie.prepare(scale::Scale, src::Source{CountPreparation}, A)
    src.transform.calls += 1
    return invoke(prepare, Tuple{Scale,Source,Any}, scale, src, A)
end

@testset "1B.1 Preparation, selection and marker colors" begin
    A, D, L = sixcells()
    fig = Figure()
    ax = Axis(fig[1, 1])
    baseline = subscriptions(ax)
    checks, encodes = Ref(0), Ref(0)
    mask = c -> (checks[] += 1; c.value == 6)
    red = c -> (encodes[] += 1; :red)
    p = matrixplot!(ax, D; layout=L, glyph=Bubble(), mask, encode=(color=red,))
    @test p.index_map[] == [6] && (checks[], encodes[]) == (6, 1)
    q = matrixplot!(p; glyph=Bubble(), encode=(color=:value => identity,))
    @test q.index_map[] == [6, 5, 2, 1, 4, 3]
    @test q.encoded[].colors ≈ [1, 0.4, 0.6, 0, 0.8, 0.2]
    scatter = only(q.plots)
    @test scatter.color[] ≈ q.encoded[].colors
    @test Tuple(scatter.colorrange[]) == (0, 1) && scatter.colorscale[] === identity
    @test domain(q.rules[].color.prepared) == (1, 6)
    @test q.rules[].color.source === Source(:value)
    before = subscriptions(ax)
    @test_throws "unknown matrix source" matrixplot!(p; glyph=Bubble(), mask=c -> false,
                                                     encode=(color=:absent => identity,))
    @test_throws "strictly increasing" matrixplot!(p; glyph=Bubble(),
        encode=(color=:value => Scale(range=(1, 1)),))
    @test subscriptions(ax) == before && ax.scene.plots == [p, q]

    count = CountPreparation(0, 0)
    checks[] = encodes[] = 0
    r = matrixplot!(p; glyph=Marker(:star5), mask, encode=(
        color=Source(:value, count) => Scale(range=(1, -1)),
        size=c -> (encodes[] += 1; 0.25)))
    Makie.colorbuffer(fig)
    @test r.index_map[] == [6] && r.marker_colors[] == [-1]
    @test (count.calls, checks[], encodes[]) == (1, 6, 1)
    @test Tuple(only(r.plots).colorrange[]) == (-1, 1)
    Makie.update!(r; mask=c -> false)
    @test isempty(r.index_map[]) && isempty(r.marker_colors[])
    @test domain(r.rules[].color.prepared) == (1, 6)
    Makie.update!(r; mask=nothing)
    @test r.marker_colors[] ≈ 1 .- 2 .* q.marker_colors[]
    @test (count.calls, encodes[]) == (1, 7)
    Makie.update!(r; colormap=:plasma)
    Makie.resize!(fig, 560, 320)
    Makie.colorbuffer(fig)
    @test (count.calls, encodes[]) == (1, 7)

    delete!(ax, p)
    updatedata!(q; value=fill(missing, 2, 3))
    @test isempty(q.index_map[]) && isnothing(domain(q.rules[].color.prepared))
    updatedata!(q; value=Float64.(A))
    @test q.index_map[] == [6, 5, 2, 1, 4, 3]
    Makie.colorbuffer(fig)
    deletematrix!(q)
    @test subscriptions(ax) == baseline
    @test all(layer -> !haskey(layer, :rules) && !haskey(layer, :encoded) &&
              !haskey(layer, :marker_colorrange), (p, q, r))
end

@testset "1B.1 Named sources and field versions" begin
    A, D, L = sixcells()
    U = A .+ 1
    bounds = MatrixData((value=A, lower=A .- 1, upper=U); colweights=D.colweights)
    lower, upper, independent = CountPreparation(0, 0), CountPreparation(0, 0), CountPreparation(0, 0)
    fig, ax, p = matrixplot(bounds; layout=L, glyph=Bubble(),
                            encode=(color=Source(:upper, upper) => identity,))
    q = matrixplot!(p; glyph=Bubble(), encode=(color=Source(:lower, lower) => identity,))
    other = matrixplot!(q, copy(A); glyph=Bubble(),
                        encode=(size=Source(:value, independent) => identity, color=:red))
    function counts()
        for layer in (p, q, other)
            layer.index_map[]
        end
        return (upper.calls, lower.calls, independent.calls)
    end
    @test counts() == (1, 1, 1)
    @test domain(p.rules[].color.prepared) == (2, 7)
    @test domain(q.rules[].color.prepared) == (0, 5)
    @test other.encoded[].sizes == [1, 0.4, 0.6, 0, 0.8, 0.2]
    c = MatrixMakie.CellContext(p.binding[].data, p.metadata[].values, L, 1, 1)
    @test (c.i, c.j, c.data.lower, c.data.upper) == (2, 3, 5, 7)
    @test p.marker_colors[] == q.marker_colors[]
    @test p.binding[].versions == (value=0, lower=0, upper=0)
    @test lower.values == 12
    U2 = copy(U)
    updatedata!(p; upper=U2)
    @test counts() == (2, 1, 1)
    @test q.binding[].data.upper === U2
    @test q.binding[].versions == (value=0, lower=0, upper=1)
    U2[2, 3] = 12
    notifydata!(q, :upper)
    @test counts() == (3, 1, 1)
    @test domain(p.rules[].color.prepared) == (2, 12)
    @test domain(q.rules[].color.prepared) == (0, 5)
    @test p.marker_colors[] ≈ [1, 0.2, 0.3, 0, 0.4, 0.1]
    @test q.binding[].versions == (value=0, lower=0, upper=2)
    U[2, 3] = 99
    notifydata!(p, :upper)
    @test counts() == (4, 1, 1) && domain(p.rules[].color.prepared) == (2, 12)
    updatemeta!(other; rownames=["one", "two"])
    @test counts() == (4, 1, 1)
    @test lower.values == 12
    old = p.binding[]
    @test_throws DimensionMismatch updatedata!(q; upper=zeros(3, 2))
    @test p.binding[] === old && counts() == (4, 1, 1)
    notifydata!(p)
    @test counts() == (5, 2, 1)
    updatedata!(q, bounds)
    @test counts() == (6, 3, 1)
    notifydata!(p, other)
    @test counts() == (7, 4, 2)
    @test p.binding[].versions == (value=6, lower=6, upper=6)
    Makie.update!(p; encode=(color=:lower => identity,))
    @test domain(p.rules[].color.prepared) == (0, 5)
    Makie.update!(p; encode=(color=:upper => Scale(range=(1, -1)),))
    @test domain(p.rules[].color.prepared) == (2, 99)
    @test p.marker_colorrange[] == (-1, 1) && first(p.marker_colors[]) == -1
    deletematrix!(p)

    S, T = sparsecells()
    fig, ax, stored = matrixplot(S; glyph=Bubble(), encode=(
        color=Source(:value; scope=:stored) => identity,))
    full = matrixplot!(stored; glyph=Bubble(), encode=(color=:value => identity,))
    @test domain(stored.rules[].color.prepared) == (0, 10)
    updatedata!(stored; value=T)
    @test stored.binding[].data.value === T
    @test domain(stored.rules[].color.prepared) == (2, 10)
    @test domain(full.rules[].color.prepared) == (0, 10)
    @test stored.index_map[] == full.index_map[] == collect(1:6)
    @test first(stored.marker_colors[]) == 0 && first(full.marker_colors[]) == 0.2
    deletematrix!(stored)
end

@testset "4.1b Area, transform changes and A3" begin
    count = CountPreparation(0, 0)
    source = Source(:value, count)
    fig, ax, p = matrixplot([1 4 9]; glyph=Bubble(), encode=(size=source => sqrt,),
        axis=(limits=(0,5,0,2),), figure=(size=(300,120), figure_padding=0))
    hidedecorations!(ax)
    hidespines!(ax)
    diameters() = first.(only(p.plots).markersize[])
    Makie.colorbuffer(fig; px_per_unit=1)
    @test diameters() ≈ [0, 30, 60] && count.calls == 1
    Makie.update!(p; encode=(size=source => identity,))
    @test diameters() ≈ [0, 22.5, 60] && count.calls == 2
    size_rule = source => Scale(sqrt; domain=(0, nothing), range=(0, 0.8))
    Makie.update!(p; encode=(size=size_rule,))
    @test diameters() ≈ [16, 32, 48] && count.calls == 3
    @test (diameters() ./ 16).^2 ≈ [1, 4, 9]
    calls = count.values
    Makie.resize!(fig, 600, 240)
    Makie.colorbuffer(fig; px_per_unit=1)
    @test diameters() ≈ [32, 64, 96] && (count.calls, count.values) == (3, calls)
    for (value, d) in ((0, 0), (4, 96))
        updatedata!(p, fill(value, 1, 3))
        @test diameters() ≈ fill(d, 3)
    end
    deletematrix!(p)

    _, R = correlation_example()
    fig, ax, p = matrixplot(R; glyph=Bubble(), colormap=:RdBu,
        encode=(size=Source(:value, abs) => Scale(sqrt; domain=(0,1), range=(0,0.8)),
                color=:value => Scale(domain=(-1,1))),
        figure=(size=(660,660), figure_padding=0))
    hidedecorations!(ax)
    hidespines!(ax)
    img = Makie.colorbuffer(fig; px_per_unit=1)
    s = only(p.plots)
    @test Makie.widths(ax.scene.viewport[]) == Vec2f(660)
    @test p.index_map[] == collect(1:121)
    @test s.markersize[] ≈ Vec2f.(48 .* sqrt.(abs.(vec(R))))
    @test s.color[] ≈ Float32.((vec(R) .+ 1) ./ 2)
    @test minimum(diameters()) ≈ 48sqrt(0.06)
    @test RGBf(img[30, 30]).b > RGBf(img[30, 30]).r
    @test RGBf(img[30, 90]).r > RGBf(img[30, 90]).b
    deletematrix!(p)
end

@testset "4.1b Logarithmic color, reversed ticks and notification" begin
    A = [1 10 100 1000 10000]
    fig, ax, p = matrixplot(A; encode=(color=:value => log10,))
    bar = matrixlegend(fig[1,2], p; source=:value)
    heat = only(filter(s -> s isa Makie.Heatmap, p.plots))
    Makie.colorbuffer(fig; px_per_unit=1)
    @test vec(heat[3][]) ≈ 0:0.25:1
    @test first(bar.ticks[]) ≈ 0:0.25:1
    @test parse.(Float64, last(bar.ticks[])) == vec(A)
    Makie.update!(p; encode=(color=:value => Scale(log10; range=(1,-1)),))
    Makie.colorbuffer(fig; px_per_unit=1)
    @test Tuple(heat.colorrange[]) == bar.limits[] == (-1,1)
    @test vec(heat[3][]) ≈ 1:-0.5:-1
    @test first(bar.ticks[]) ≈ -1:0.5:1
    @test parse.(Float64, last(bar.ticks[])) == reverse(vec(A))
    A[end] = 1000
    notifydata!(p, :value)
    Makie.colorbuffer(fig; px_per_unit=1)
    @test domain(p.rules[].color.prepared) == (1,1000)
    @test parse.(Float64, last(bar.ticks[])) == [1000,100,10,1]
    @test vec(heat[3][]) ≈ [1, 1/3, -1/3, -1, -1]
    deletematrix!(p)
end
