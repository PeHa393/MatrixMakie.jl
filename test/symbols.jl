@testset "4.1c Reusable layers, discrete colors and whole encodings" begin
    kinds = [:a :b :a; :b :a :b]
    D = MatrixData(value=ones(2,3), kind=kinds)
    levels = Levels(:a => (marker=:circle, size=0.5, color=:red),
                    :b => (marker=:rect, size=0.3, color=:blue))
    calls = Ref(0)
    spec = Layer(Marker(:star5); encode=Source(:kind, k -> (calls[] += 1; k)) => levels,
                 colormap=:plasma, style=(glyph=(size=0.1,),))
    fig, ax, p = matrixplot(D, spec)
    @test calls[] == 6
    q = matrixplot!(p, spec)
    r = matrixplot!(q, D, spec)
    @test calls[] == 18
    @test p.binding[] === q.binding[] && p.binding_key[] != r.binding_key[]
    fn = matrixplot!(r; glyph=Marker(:circle), encode=c -> levels(c.data.kind))
    @test p.encoded[].params == fn.encoded[].params == q.encoded[].params
    @test only(p.plots).color[] == Makie.to_color.([:red,:blue,:blue,:red,:red,:blue])
    key = matrixlegend(fig[1,2], p; source=:kind)
    @test [e.params for e in key.entries] == p.encoded[].params[1:2]
    delete!(key)
    Makie.update!(q; mask=Upper, visible=false, colormap=:viridis)
    @test isempty(q.index_map[]) && length(p.index_map[]) == length(r.index_map[]) == 6
    @test p.colormap[] == r.colormap[] == spec.options.colormap == :plasma
    @test !haskey(spec.options, :mask) && p.mask[] === nothing
    before = subscriptions(ax), copy(ax.scene.plots)
    @test_throws ArgumentError matrixplot!(p, spec; layout=matrixlayout(p))
    @test_throws "unknown category" matrixplot!(p, (value=ones(2,3),kind=fill(:c,2,3)), spec)
    @test (subscriptions(ax), ax.scene.plots) == before
    tile = matrixplot!(p, Layer(Tile()))
    @test isempty(tile.rules[]) && all(==(Makie.to_color(:steelblue)), tile.heat_z[])
    colors = :kind => Levels(:a => :red, :b => :blue)
    u = matrixplot!(p; glyph=Bubble(), encode=(color=colors,))
    @test u.marker_colors[] == p.marker_colors[]
    numeric = :kind => Levels(:a => 1, :b => 2)
    @test_throws "colorrange" matrixplot!(p; glyph=Bubble(), encode=(color=numeric,))
    v = matrixplot!(p; glyph=Bubble(), encode=(color=numeric,), colorrange=(1,2))
    @test length(unique(v.marker_colors[])) == 2
    bad = :kind => Levels(:a => (;), :b => (color=missing,))
    s = matrixplot!(p, Layer(Bubble(); encode=bad, missingcolor=:red))
    t = matrixplot!(p, Layer(Bubble(); encode=bad, missingcolor=nothing))
    @test length(s.index_map[]) == 6 && t.index_map[] == [1,4,5]
    optional = :kind => Levels(:a => missing, :b => (;), :c => nothing)
    Makie.update!(t; encode=optional)
    whole = matrixlegend(fig[1,2], t)
    @test only(whole.entries).label == "b" && t.index_map[] == [2,3,6]
    updatedata!(p; kind=Union{Missing,Symbol}[missing :a :b; :a :a :a])
    @test p.index_map[] == s.index_map[] == collect(2:6) && length(r.index_map[]) == 6
    deletematrix!(p)
    baseline = subscriptions(ax)
    p = matrixplot!(ax, D, spec)
    @test length(p.index_map[]) == 6 && p.visible[]
    delete!(ax,p)
    @test subscriptions(ax) == baseline
end

@testset "4.4a B4 signs and magnitude bins" begin
    _, R = correlation_example()
    symbols = (marker=Source(:value, sign) => Levels(-1 => :dtriangle, 0 => :circle, 1 => :utriangle),
               size=Source(:value, abs) => Bins([0.70,0.80],[0.35,0.60,0.85]))
    fig, ax, p = matrixplot(R; glyph=Marker(:circle), encode=symbols,
                             axis=(width=440,height=440), figure=(size=(820,530),))
    shape = matrixlegend(fig[1,2], p; channel=:marker)
    sizes = matrixlegend(fig[1,3], p; channel=:size)
    Makie.colorbuffer(fig; px_per_unit=1)
    @test [e.label for e in shape.entries] == ["-1","0","1"]
    @test [e.params.marker for e in shape.entries] == [:dtriangle,:circle,:utriangle]
    @test all(e -> e.params.size == 0.8, shape.entries)
    @test [e.params.size for e in sizes.entries] == [0.35,0.60,0.85]
    @test all(e -> e.params.marker === :circle, sizes.entries)
    @test [e.label for e in sizes.entries] == ["|value| < 0.7","0.7 ≤ |value| < 0.8","|value| ≥ 0.8"]
    @test length(shape.axis.scene.plots) == length(sizes.axis.scene.plots) == 3
    table = zeros(Int, 2,3)
    s = only(p.plots)
    for (k,id) in enumerate(p.index_map[])
        v = R[id]
        bin = abs(v) < 0.7 ? 1 : abs(v) < 0.8 ? 2 : 3
        direction = v > 0 ? :utriangle : :dtriangle
        @test s.marker[][k] == Makie.to_spritemarker(direction)
        @test s.markersize[][k] ≈ Vec2f((14,24,34)[bin])
        table[v > 0 ? 1 : 2,bin] += 1
    end
    @test table == [30 14 17;38 14 8]
    Makie.update!(p; mask=Diag)
    @test length(shape.entries) == length(sizes.entries) == 3
    Makie.update!(p; mask=nothing)
    A = [-0.80 -0.70 -0.0; 0.0 0.70 0.80]
    updatedata!(p,A)
    @test [v.marker for v in p.encoded[].params] == [:dtriangle,:circle,:dtriangle,:utriangle,:circle,:utriangle]
    @test p.encoded[].sizes == [0.85,0.35,0.6,0.6,0.35,0.85]
    updatedata!(p, [missing -0.7 missing; missing missing 0.8])
    Makie.colorbuffer(fig)
    @test p.index_map[] == [3,6] && length(only(p.plots).marker[]) == 2
    @test length(shape.entries) == 3
    Makie.update!(p; encode=(marker=:circle,))
    @test !shape.axis.scene.visible[] && !sizes.axis.scene.visible[]
    @test_throws ArgumentError matrixlegend(fig[1,4], p; channel=:marker)
    Makie.update!(p; encode=symbols)
    @test shape.axis.scene.visible[] && sizes.axis.scene.visible[] && length(shape.entries) == 3
    delete!(ax,p)
    @test isnothing(shape.axis.parent) && isnothing(sizes.axis.parent)
end

@testset "4.3b / 4.4a Rectangular significance and text legend" begin
    raw, L = significance_data()
    D = MatrixData((value=(raw.value .- 3.5) ./ 2.5, p=raw.matrices.p); colweights=raw.colweights)
    corr = (angle=Source(:value,sign) => Levels(-1 => -π/4,0 => 0,1 => π/4),
            ratio=Source(:value,abs) => Scale(domain=(0,1), range=(1,5)),
            color=:value => Scale(domain=(-1,1)))
    fig, ax, p = matrixplot(D; glyph=oblong!, mask=Upper, encode=corr)
    cuts = Bins([0.001,0.01,0.05], ["***","**","*",""])
    t = matrixplot!(p; glyph=NumberGlyph(), mask=Upper, encode=(text=:p => cuts,))
    key = matrixlegend(fig[1,2], t; channel=:text)
    @test [e.params.text for e in key.entries] == ["***","**","*",""]
    @test [e.label for e in key.entries] == ["p < 0.001","0.001 ≤ p < 0.01","0.01 ≤ p < 0.05","p ≥ 0.05"]
    @test length(key.axis.scene.plots) == 3
    @test t.index_map[] == [3,5,6] && only(t.plots).text[] == ["**","*","*"]
    updatedata!(p => D; layout=L)
    Makie.colorbuffer(fig)
    @test t.index_map[] == [4,3] && only(t.plots).text[] == ["***","**"]
    @test only(t.batch_indices[]) == [4,4,4,3,3]
    @test [v.angle for v in p.encoded[].params] == [π/4,π/4,-π/4]
    base = p.rules[].color
    P2 = fill(0.05, 2,3)
    updatedata!(t; p=P2)
    @test isempty(t.index_map[]) && isempty(only(t.batch_indices[])) && isempty(only(t.plots).text[])
    P2[2,1] = 0.01
    notifydata!(p,:p)
    Makie.colorbuffer(fig)
    @test t.index_map[] == [2] && only(t.batch_indices[]) == [2] && only(t.plots).text[] == ["*"]
    @test p.rules[].color === base && domain(base.prepared) == (-1,1)
    deletematrix!(p)
end
