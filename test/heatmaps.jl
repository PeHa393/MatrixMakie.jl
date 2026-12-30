@testset "3.4a Direction, edges and raw indices" begin
    A, D, L = sixcells()
    A3, _, _, D3, L3 = resizedcells()
    for (M, layout, x, y, z, indices) in (
        (A, L, [0,1,3,5], [0,1,2], [3 6; 1 4; 2 5], [5,1,3,6,2,4]),
        (A3, L3, [0,2,3], [0,2,3,4], [1 2 6; 4 3 5], [5,2,4,1,6,3]))
        rows, cols = reverse(layout.y.perm), layout.x.perm
        @test [layout.x.lo; last(layout.x.hi)] == x
        @test [reverse(layout.y.lo); first(layout.y.hi)] == y
        @test permutedims(M[rows, cols]) == z
        @test vec(permutedims(collect(LinearIndices(M))[rows, cols])) == indices
    end
end

function heat_children(p)
    return (only(filter(s -> s isa Makie.Scatter, p.plots)),
            only(filter(s -> s isa Makie.Heatmap, p.plots)))
end

@testset "3.4a Native matrix order, singleton axes and weighted cells" begin
    labels, R = correlation_example()
    order = sortperm(labels)
    @test order == [9, 11, 2, 3, 5, 10, 4, 1, 7, 8, 6]
    C = MatrixData(R; rownames=labels, colnames=labels)
    for D in (MatrixData(reshape(1:3, 1, 3)), MatrixData(reshape(1:3, 3, 1)),
              MatrixData(fill(4, 1, 1)),
              MatrixData([1 2 3; 4 5 6]; rowweights=[0.1,0.2], colweights=[0.2,0.8,0.5]), C)
        L = D === C ? MatrixLayout(D; rowperm=order, colperm=order) : MatrixLayout(D)
        fig, ax, p = matrixplot(D; layout=L)
        s, h = heat_children(p)
        Makie.colorbuffer(fig)
        @test p.use_heatmap[] && h.visible[] && !s.visible[]
        @test isempty(s[1][]) && isempty(s.color[]) && isempty(s.markersize[])
        @test h.interpolate[] == false
        @test collect(h[1][]) ≈ Float32.([L.x.lo; last(L.x.hi)])
        @test collect(h[2][]) ≈ Float32.([reverse(L.y.lo); first(L.y.hi)])
        rows, cols = reverse(L.y.perm), L.x.perm
        K = permutedims(collect(LinearIndices(D.value))[rows, cols])
        @test p.index_map[] == vec(K)
        @test h[3][] ≈ Float32.(p.rules[].color.prepared.(D.value[K]))
        if D === C
            @test length(p.index_map[]) == 121 && all(i -> h[3][][i,12-i] == 1, 1:11)
            @test ax.xticks[][2] == reverse(ax.yticks[][2]) == labels[order]
        end
        delete!(ax, p)
    end
end

@testset "3.4b Native heatmap and ordinary rectangles agree" begin
    A, D, L = sixcells()
    ref, refax = glyph_axis((500, 200))
    Z = [0.4 1; 0 0.6; 0.2 0.8]
    heatmap!(refax, [0,1,3,5], [0,1,2], Z; interpolate=false, colormap=:viridis,
             colorrange=(0,1), colorscale=identity)
    expected = copy(Makie.colorbuffer(ref; px_per_unit=1))
    fig, ax = glyph_axis((500, 200))
    baseline = subscriptions(ax)
    calls = Ref(0)
    p = matrixplot!(ax, D; layout=L, mask=c -> (calls[] += 1; true))
    s, h = heat_children(p)
    snapshot() = copy(Makie.colorbuffer(fig; px_per_unit=1))
    native = snapshot()
    @test size(native) == (200, 500)
    @test p.index_map[] == [5,1,3,6,2,4]
    @test h[3][] ≈ Float32.(Z)
    @test Tuple(h.colorrange[]) == (0,1) && h.colorscale[] === identity
    @test A[p.index_map[]] == [3,1,2,6,4,5]
    @test calls[] == 6
    ordinary!(p)
    rectangles = snapshot()
    @test calls[] == 6
    @test s.visible[] && !h.visible[] && isempty(p.heat_z[]) && size(h[3][]) == (1,1)
    for (k, idx) in enumerate(p.index_map[])
        r, c = Tuple(findfirst(==(idx), [6 2 4; 5 1 3]))
        @test s[1][][k] == cellcenter(L, r, c)
        @test s.color[][k] ≈ Float32(Z[c,3-r])
    end
    @test native == rectangles == expected
    for y in (50,99,102,150), x in (50,99,102,200,299,302,400)
        @test native[y,x] == rectangles[y,x] == expected[y,x]
    end
    delete!(ax, p)
    @test subscriptions(ax) == baseline
end

@testset "3.4b Switching, coherent frames and cleanup" begin
    A, D, L = sixcells()
    fig, ax, p = matrixplot(D; layout=L, axis=(xgridvisible=false, ygridvisible=false))
    s, h = heat_children(p)
    bar = matrixlegend(fig[1,2], p)
    initial = legend_pixels(fig, ax, p)
    stars = matrixplot!(p; glyph=Marker(:star5), mask=c -> c.value == 6,
                        encode=(color=:black, size=0.3))
    frames = []
    on(p.indices) do ids
        push!(frames, (size(p.binding[].data.value), size(p.heat_z[]),
                       length(p.positions[]), length(p.encoded[].cells), length(ids)))
    end
    pixels() = legend_pixels(fig, ax, p)
    frame() = (size(p.heat_z[]), length(s[1][]), length(s.color[]), length(p.index_map[]))
    @test RGBf(pixels()[1]) == RGBf(0, 0, 0)
    @test p.index_map[] == [5,1,3,6,2,4] && frame() == ((3,2),0,0,6)
    @test p.heatmap_indices[] == p.index_map[] && isempty(p.rectangle_indices[])
    local blank
    for _ in 1:2
        Makie.update!(p; mask=c -> c.value != 6)
        masked = pixels()
        @test s.visible[] && !h.visible[] && isempty(p.heat_z[]) && size(h[3][]) == (1,1)
        @test frame() == ((0,0),5,5,5) && sort(p.index_map[]) == collect(1:5)
        @test p.rectangle_indices[] == p.index_map[] && isempty(p.heatmap_indices[])
        @test masked[2:end] == initial[2:end] && RGBf(masked[1]) == RGBf(0,0,0)
        Makie.update!(p; mask=c -> false)
        stars.visible = false
        blank = pixels()
        @test frame() == ((0,0),0,0,0) && !h.visible[] && size(h[3][]) == (1,1)
        @test isempty(p.rectangle_indices[]) && isempty(p.heatmap_indices[])
        @test all(==(RGBf(1,1,1)), RGBf.(blank)) && all(blank .!= initial)
        @test ax.xticks[][2] == ["3","1","2"] && ax.yticks[][2] == ["1","2"]
        @test ax.finallimits[] == Makie.Rect2f(0,0,5,2)
        @test bar.ticks[][2] == string.(1:6)
        Makie.update!(p; mask=nothing)
        @test pixels() == initial && h.visible[] && !s.visible[]
        stars.visible = true
        @test length(p.plots) == 2 && heat_children(p) == (s,h)
        @test ax.scene.plots == [p,stars] && count(b -> b isa Colorbar, fig.content) == 1
    end
    B = Matrix{Union{Missing,Int}}(A)
    B[2,3] = missing
    updatedata!(p, B)
    @test pixels()[1] == blank[1] && s.visible[] && sort(p.index_map[]) == collect(1:5)
    Makie.update!(p; missingcolor=:gray85)
    @test RGBf(pixels()[1]) ≈ RGBf(Makie.to_color(:gray85)) atol=1/255
    @test length(p.index_map[]) == 6 && bar.ticks[][2][end] in ("5", "5.0")
    Makie.update!(p; missingcolor=nothing)
    @test pixels()[1] == blank[1] && s.visible[]
    updatedata!(stars, A)
    @test RGBf(pixels()[1]) == RGBf(0,0,0) && h.visible[]
    for flag in (false, true)
        matrixvisible!(stars, flag)
        Makie.colorbuffer(fig)
        @test h.visible[] == flag && !s.visible[] && only(stars.plots).visible[] == flag
        @test length(p.index_map[]) == (flag ? 6 : 0)
        @test p.heatmap_indices[] == p.index_map[] && isempty(p.rectangle_indices[])
    end
    A3, _, _, D3, L3 = resizedcells()
    Dnew = MatrixData(A3; rowweights=D3.rowweights, colweights=D3.colweights)
    updatedata!(p => Dnew; layout=L3)
    Makie.colorbuffer(fig)
    @test h[3][] ≈ Float32[0 0.2 1; 0.6 0.4 0.8]
    @test collect(h[1][]) == [0,2,3] && collect(h[2][]) == [0,2,3,4]
    @test p.index_map[] == [5,2,4,1,6,3]
    @test !isempty(frames) && last(frames) == ((3,2),(2,3),0,6,6)
    @test_throws DimensionMismatch updatedata!(p => D; layout=L)
    updatedata!(p => MatrixData(A; rowweights=D.rowweights, colweights=D.colweights); layout=L)
    @test RGBf(pixels()[1]) == RGBf(0,0,0) && h.visible[]
    @test p.index_map[] == [5,1,3,6,2,4]
    @test all(frames) do (dims, z, scatter, valid, count)
        valid == count == prod(z) + scatter && (z == (0,0) || (scatter == 0 && z == reverse(dims)))
    end
    delete!(ax, p)
    @test isnothing(bar.parent) && isempty(p.index_map[]) && ax.scene.plots == [stars]
    @test stars.index_map[] == [6]
    delete!(ax, stars)
    @test isempty(ax.scene.plots)
end

@testset "4.1a A2 signed heatmap, labels, centers and seams" begin
    labels, R = correlation_example()
    _, a, auto = matrixplot(R)
    @test domain(auto.rules[].color.prepared) == (-0.87, 1)
    delete!(a, auto)
    q = [9,11,2,3,5,10,4,1,7,8,6]
    D = MatrixData(R; rownames=labels, colnames=labels)
    L = MatrixLayout(D; rowperm=q, colperm=q)
    fig, ax, p = matrixplot(D; layout=L, colormap=:RdBu,
        encode=(color=:value => Scale(domain=(-1,1)),),
        figure=(size=(660,600),),
        axis=(width=440, height=440, xaxisposition=:top, xticklabelrotation=π/2,
              xticklabelcolor=:red, yticklabelcolor=:red, xticksvisible=false, yticksvisible=false,
              xgridvisible=false, ygridvisible=false))
    hidespines!(ax)
    bar = matrixlegend(fig[1,2], p; source=:value)
    img = Makie.colorbuffer(fig; px_per_unit=1)
    @test p.index_map[][[112,100]] == [119,99]
    @test ax.xticks[][2] == reverse(ax.yticks[][2]) == split("am carb cyl disp drat gear hp mpg qsec vs wt")
    @test parse.(Float64, replace.(bar.ticks[][2][1:2:5], '−' => '-')) == [-1,0,1]
    expected = Float32[(R[q[12-y],q[x]]+1)/2 for x in 1:11, y in 1:11]
    @test last(heat_children(p))[3][] ≈ expected
    @test p.index_map[] == vec([q[12-y]+11*(q[x]-1) for x in 1:11, y in 1:11])
    @test all(i -> expected[i,12-i] == 1, 1:11)
    ref = Figure(size=(440,440), figure_padding=0)
    ra = Axis(ref[1,1]; limits=(0,11,0,11))
    hidedecorations!(ra)
    hidespines!(ra)
    heatmap!(ra, 0:11, 0:11, expected; interpolate=false, colormap=:RdBu, colorrange=(0,1))
    x, y = Int.(ax.scene.viewport[].origin)
    crop = img[end-y-439:end-y, x+1:x+440]
    @test crop == Makie.colorbuffer(ref; px_per_unit=1)
    @test all(!=(RGBf(1,1,1)), crop)
    delete!(ax, p)
end
