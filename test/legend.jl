function legend_pixels(fig, ax, p)
    img = Makie.colorbuffer(fig; px_per_unit=1)
    vp, limits = ax.scene.viewport[], ax.finallimits[]
    return map(CartesianIndices((2, 3))) do cell
        center = cellcenter(p, Tuple(cell)...)
        x, y = vp.origin .+ (center .- limits.origin) .* Makie.widths(vp) ./ Makie.widths(limits)
        img[end-round(Int, y)+1, round(Int, x)]
    end
end

@testset "3.3a Input labels, empty domains and reversed ranges" begin
    A, D, L = sixcells()
    fig, ax, p = matrixplot(D; layout=L, colormap=:viridis)
    bar = matrixlegend(fig[1, 2], p; source=:value)
    @test bar isa Makie.Colorbar
    @test bar.limits[] == (0, 1)
    @test bar.ticks[] == ([0, 0.2, 0.4, 0.6, 0.8, 1], string.(1:6))
    @test ax.xticks[] == ([0.5, 2, 4], ["3", "1", "2"])
    @test ax.yticks[] == ([0.5, 1.5], ["1", "2"])
    initial = legend_pixels(fig, ax, p)
    Makie.update!(p; mask=c -> c.value != 6)
    masked = legend_pixels(fig, ax, p)
    @test masked[1] != initial[1] && masked[2:end] == initial[2:end]
    Makie.update!(p; mask=c -> false)
    empty = legend_pixels(fig, ax, p)
    @test empty[1] == masked[1] && all(empty .!= initial)
    @test bar.blockscene.visible[] && bar.ticks[][2] == string.(1:6)
    @test isempty(p.index_map[]) && Tuple(cellcenter(p, 1, 1)) == (0.5, 1.5)
    @test ax.finallimits[] == Makie.Rect2f(0, 0, 5, 2)
    @test ax.xticks[][2] == ["3", "1", "2"] && ax.yticks[][2] == ["1", "2"]
    Makie.update!(p; mask=nothing)
    @test legend_pixels(fig, ax, p) == initial
    B = copy(A)
    updatedata!(p, B)
    B[2, 3] = 11
    notifydata!(p, :value)
    updated = legend_pixels(fig, ax, p)
    @test p.binding[].data.value === B && bar.limits[] == (0, 1)
    @test bar.ticks[][2] == string.(1:2:11)
    @test updated[1, 3] == initial[2, 1]
    A[2, 3] = 98
    notifydata!(p)
    @test last(bar.ticks[][2]) == "11"
    Makie.update!(p; colormap=:plasma)
    @test bar.colormap[] == p.colormap[]
    @test legend_pixels(fig, ax, p) != updated
    updatedata!(p, fill(4, 2, 3))
    @test bar.ticks[] == ([0.5], ["4"])
    updatedata!(p, fill(NaN, 2, 3))
    Makie.colorbuffer(fig)
    @test !bar.blockscene.visible[]
    updatedata!(p, B)
    @test bar.blockscene.visible[] && last(bar.ticks[][2]) == "11"
    Makie.update!(p; encode=(color=:value => Scale(domain=(1, 6), range=(1, -1)),),
                  lowclip=:orange, highclip=:green)
    updatedata!(p, fill(missing, 2, 3))
    Makie.colorbuffer(fig)
    @test bar.blockscene.visible[] && bar.limits[] == (-1, 1)
    @test bar.ticks[][2] == string.(6:-1:1)
    @test bar.ticks[][1] ≈ [-1, -0.6, -0.2, 0.2, 0.6, 1]
    @test bar.lowclip[] == p.lowclip[] && bar.highclip[] == p.highclip[]
    Makie.update!(p; encode=(color=:value => Scale(domain=(-1, 1)),))
    @test bar.ticks[][1] == [0, 0.25, 0.5, 0.75, 1]
    @test parse(Float64, bar.ticks[][2][3]) == 0
    @test_throws ArgumentError matrixlegend(fig[1, 3], p; source=:unknown)
    deletematrix!(p)
    @test isnothing(bar.parent)

    fig, ax, p = matrixplot(fill(missing, 2, 3); missingcolor=:gray85)
    bar = matrixlegend(fig[1, 2], p)
    @test !bar.blockscene.visible[] && length(p.index_map[]) == 6
    updatedata!(p, B)
    @test bar.blockscene.visible[]
    solid = matrixplot!(p; glyph=Tile(), encode=(color=:red,))
    @test isnothing(matrixlegend(fig[1, 3], solid))
    direct = matrixplot!(p; glyph=Tile(), encode=(color=c -> c.value,), colorrange=(0, 10))
    raw = matrixlegend(fig[1, 3], direct)
    @test raw.limits[] == (0, 10) && raw.ticks[][2] == string.(0:2:10)
    deletematrix!(p)
end

@testset "3.3a Managed and manual Axis ticks" begin
    (; D, L, rows, axis) = labeled_metacells()
    fig, ax, p = matrixplot(D; layout=L, axis)
    bar = matrixlegend(fig[1, 2], p)
    q = matrixplot!(p, copy(D.value); glyph=Bubble())
    @test ax.xticks[] == ([0.5, 2, 3.75, 4.75], ["b","d","a","c"])
    @test ax.yticks[] == ([1, 2.5, 3.5], rows.name[[2,1,3]])
    Makie.colorbuffer(fig)
    updatemeta!(q; rowweights=:area)
    @test ax.yticks[] == ([0.5, 2, 4.5], rows.name[[2,1,3]])
    names = ["w","x","y","z"]
    updatemeta!(q; coldata=(name=names,))
    @test ax.xticks[][2] == ["x","z","w","y"]
    names[1] = "A"
    notifymeta!(p; coldata=(:name,))
    @test ax.xticks[][2] == ["x","z","A","y"]
    @test bar.ticks[][2][[1, end]] == ["1.0", "12.0"]
    delete!(ax, p)
    updatemeta!(q; rowweights=:importance)
    @test ax.yticks[][1] == [1, 2.5, 3.5]
    ax.yticks = [1, 2]
    updatemeta!(q; rowweights=:area)
    @test ax.yticks[] == [1, 2]
    delete!(ax, q)
    @test ax.xticks[] === Makie.automatic && ax.yticks[] == [1, 2]

    custom = (xticks=[1.0], yticks=[2.0], limits=(0, 3, 1, 4))
    fig, ax, p = matrixplot(D; layout=L, axis=custom)
    updatemeta!(p; rowweights=:area)
    @test ax.xticks[] == custom.xticks && ax.yticks[] == custom.yticks
    @test ax.finallimits[] == Makie.Rect2f(0, 1, 3, 3)
    other = Axis(fig[1, 2]; xticks=[3.0])
    r = matrixplot!(other, D; layout=L)
    @test other.xticks[] == [3.0] && other.yticks[] === Makie.automatic
    deletematrix!(r)
    deletematrix!(p)
end

@testset "3.3b Shared scales, sparse storage and legend lifetime" begin
    A, D, L = sixcells()
    U = A .+ 1
    bounds = MatrixData((value=A, lower=A .- 1, upper=U); colweights=D.colweights)
    upper, lower = CountPreparation(0, 0), CountPreparation(0, 0)
    fig, ax, p = matrixplot(bounds; layout=L, encode=(color=Source(:upper, upper) => identity,))
    q = matrixplot!(p; glyph=Bubble(), encode=(color=Source(:lower, lower) => identity,))
    b1 = matrixlegend(fig[1, 2], p; source=:upper)
    b2 = matrixlegend(fig[1, 3], q; source=:lower)
    @test_throws ArgumentError matrixlegend(fig[1, 4], p; source=:lower)
    Makie.colorbuffer(fig)
    @test (upper.calls, lower.calls) == (1, 1)
    old = (upper.values, lower.values)
    Makie.update!(p; colormap=:plasma)
    Makie.resize!(fig, 790, 420)
    Makie.colorbuffer(fig)
    @test (upper.values, lower.values) == old
    @test b1.colormap[] == p.colormap[] != b2.colormap[]
    U2 = copy(U)
    updatedata!(q; upper=U2)
    @test (upper.calls, lower.calls) == (2, 1)
    U2[2, 3] = 12
    notifydata!(p, :upper)
    @test b1.ticks[][2] == string.(2:2:12)
    @test b2.ticks[][2] == string.(0:5)
    @test (upper.calls, lower.calls) == (3, 1)
    control = scatter!(ax, [Point2f(1, 1)])
    decoration = Label(fig[2, 1], "control")
    delete!(ax, p)
    @test isnothing(b1.parent) && b2.parent === fig
    @test_throws ArgumentError matrixlegend(fig[1, 2], p)
    updatedata!(q; lower=A)
    @test b2.ticks[][2] == string.(1:6)
    rules = Makie.ComputePipeline.get_observable!(q.rules)
    listeners() = length(Makie.Observables.listeners(rules))
    before = listeners()
    for i in 1:2
        delete!(b2)
        @test listeners() == before - 1
        b2 = matrixlegend(fig[1, 3], q)
        @test listeners() == before
    end
    r = matrixplot!(q; glyph=Marker(:star5))
    delete!(ax, r)
    delete!(ax, q)
    @test isnothing(b2.parent) && ax.scene.plots == [control] && decoration.parent === fig

    S, T = sparsecells()
    fig, ax, p = matrixplot(S; encode=(color=Source(:value; scope=:stored) => identity,))
    q = matrixplot!(p; glyph=Tile(), encode=(color=:value => identity,))
    stored = matrixlegend(fig[1, 2], p)
    full = matrixlegend(fig[1, 3], q)
    @test stored.ticks[][2] == full.ticks[][2] == string.(0:2:10)
    updatedata!(p, T)
    @test parse.(Float64, stored.ticks[][2][[1, end]]) == [2, 10]
    @test full.ticks[][2] == string.(0:2:10)
    @test length(p.index_map[]) == length(q.index_map[]) == 6
    deletematrix!(q)
end

@testset "3.3b Coordinated resize preserves ticks and colorbars" begin
    A, P, D, L = namedcells()
    A3, P3, N3, D3, L3 = resizedcells()
    fig, ax, p = matrixplot(D; layout=L)
    q = matrixplot!(p, copy(A); glyph=Tile(), encode=(color=:value => identity,), visible=false)
    bar = matrixlegend(fig[1, 2], p)
    aux = matrixlegend(fig[1, 3], q)
    snapshot() = (p.binding[], q.binding[], ax.xticks[], ax.yticks[], bar.ticks[], aux.ticks[],
                  copy(p.index_map[]), copy(q.index_map[]))
    old = snapshot()
    @test_throws DimensionMismatch updatedata!(p => D3; layout=L3)
    @test snapshot() == old
    updatedata!(p => D3, q => N3; layout=L3)
    Makie.colorbuffer(fig)
    @test p.binding[].data.value === A3 && q.binding[].data.value === N3
    @test ax.finallimits[] == Makie.Rect2f(0, 0, 3, 4)
    @test ax.xticks[] == ([1, 2.5], ["2","1"])
    @test ax.yticks[] == ([1, 2.5, 3.5], ["2","1","3"])
    @test bar.ticks[][2] == string.(1:6) && aux.ticks[][2] == string.(0:5)
    @test isempty(q.index_map[]) && sort(p.index_map[]) == collect(1:6)
    deletematrix!(p)
end
