using Printf

function partition_data(q=[10, 9, 5, 1, 8, 7, 6, 3, 2, 4, 11])
    labels, R = correlation_example()
    D = MatrixData(R; rownames=labels, colnames=labels)
    L = MatrixLayout(D; rowperm=q, colperm=q)
    ids = [q[r] + 11*(q[c]-1) for r in 1:11, c in 1:11]
    centers = [Point2d(c-0.5, 11.5-r) for r in 1:11, c in 1:11]
    return (; D, L, R, ids, centers, labels=labels[q])
end

function partition_axis()
    fig = Figure(size=(760, 760))
    ax = Axis(fig[1, 1]; limits=(0, 11, 0, 11), width=616, height=616)
    hidedecorations!(ax)
    hidespines!(ax)
    return fig, ax
end

partition_image(fig) = copy(Makie.colorbuffer(fig; px_per_unit=1))
partition_text(c) = @sprintf("%.2f", c.value)
partition_area(color=:value => Scale(domain=(-1, 1))) =
    (size=Source(:value, abs) => Scale(sqrt; domain=(0, 1), range=(0, 0.8)), color=color)
partition_names(p) = matrixplot!(p; glyph=NumberGlyph(), mask=Diag,
                                 encode=(text=c -> c.rowname, color=:red, fontsize=15))

# Read only solid interiors. Cairo can round an 8-bit channel either way.
function partition_pixel(img, ax, r, c)
    x, y = ax.scene.viewport[].origin
    return RGBf(img[end-y-56*(11-r)-28, x+56*(c-1)+28])
end

function partition_color(pixel, r, palette=:RdBu)
    expected = Makie.sample_color(Makie.to_colormap(palette), Float32((1+r)/2), Vec2f(0, 1))
    return all(k -> abs(getproperty(pixel, k) - getproperty(expected, k)) <= 1/255, (:r, :g, :b))
end

function bar_strip(img, bar)
    box = bar.layoutobservables.computedbbox[]
    x, y = round.(Int, box.origin)
    w, h = round.(Int, Makie.widths(box))
    return bar.vertical[] ? img[end-y-2:-1:end-y-h+2, x+w÷2] : img[end-y-h÷2, x+3:x+w-2]
end

function reference_strip(palette; vertical=true)
    fig, ax = partition_axis()
    bar = Colorbar(vertical ? fig[1, 2] : fig[2, 1]; colormap=palette, limits=(-1, 1), vertical)
    return bar_strip(partition_image(fig), bar)
end

@testset "4.3b A1 original order, centered signed text" begin
    (; D, R, centers) = partition_data(1:11)
    fig, ax = partition_axis()
    p = matrixplot!(ax, D; glyph=NumberGlyph(), colormap=:RdBu,
                    encode=(text=partition_text, color=:value => Scale(domain=(-1, 1))))
    bar = matrixlegend(fig[1, 2], p; source=:value)
    img = partition_image(fig)
    @test Makie.colorbuffer(fig; px_per_unit=1, update=false) == img
    t = only(p.plots)
    @test t isa Makie.Text && p.index_map[] == 1:121
    @test t.positions[] == vec(centers)
    @test parse.(Float64, t.input_text[]) == vec(R)
    @test all(s -> occursin(r"^-?\d\.\d\d$", s), t.input_text[])
    @test findall(==("1.00"), t.input_text[]) == 1:12:121
    @test length(t.glyphindices[]) == length(only(p.batch_indices[])) == 544
    @test all(Makie.fast_string_boundingboxes(t)) do box
        all(abs.(box.origin[1:2] .+ Makie.widths(box)[1:2] ./ 2) .< 1)
    end
    @test all(1:121) do k
        block = t.text_blocks[][k]
        all(==(k), only(p.batch_indices[])[block]) && all(c -> partition_color(c, R[k]), t.text_color[][block])
    end
    @test parse.(Float64, replace.(bar.ticks[][2][1:2:5], '−' => '-')) == [-1, 0, 1]
    deletematrix!(p)
end

@testset "4.3b / 4.4a A4 lower squares and horizontal colorbar" begin
    (; D, L, R, ids, centers) = partition_data([2, 3, 6, 4, 11, 7, 10, 9, 5, 8, 1])
    fig, ax = partition_axis()
    p = matrixplot!(ax, D; layout=L, glyph=Marker(Makie.Rect), mask=Lower,
                    encode=partition_area(), colormap=:RdBu)
    bar = matrixlegend(fig[2, 1], p; source=:value, vertical=false)
    img = partition_image(fig)
    s = only(p.plots)
    lower = [r > c for r in 1:11, c in 1:11]
    @test length(p.index_map[]) == 55 && p.index_map[] == ids[lower]
    @test R[p.index_map[][1]] == 0.90
    @test s[1][] == centers[lower] && s.marker[] == Makie.to_spritemarker(Makie.Rect)
    @test s.markersize[] ≈ Vec2f.(56 * 0.8 .* sqrt.(abs.(R[ids[lower]])))
    @test all(r -> all(c -> partition_pixel(img, ax, r, c) == RGBf(1, 1, 1), r:11), 1:11)
    @test !bar.vertical[] && parse.(Float64, replace.(bar.ticks[][2][1:2:5], '−' => '-')) == [-1, 0, 1]
    strip = bar_strip(img, bar)
    @test strip == reference_strip(:RdBu; vertical=false)
    low, high = RGBf(first(strip)), RGBf(last(strip))
    @test low.r > low.b && high.r < high.b
    Makie.update!(p; colormap=:viridis)
    @test bar_strip(partition_image(fig), bar) == reference_strip(:viridis; vertical=false) != strip
    delete!(bar)
    partition_image(fig)
    @test isnothing(bar.parent) && fig.content == [ax]
    @test Tuple(Makie.widths(ax.scene.viewport[])) == (616, 616)
    deletematrix!(p)
end

function partition_ellipse!(pen; angle, ratio, color)
    d = MatrixMakie.resolve(0.86, pen, cs)
    Makie.scatter!(pen, 0, 0; marker=Makie.Circle, markersize=(d, d/ratio), rotation=angle, color)
end

function partition_line!(pen; color)
    Makie.linesegments!(pen, [(-0.4cs, -0.4cs), (0.4cs, 0.4cs)]; color, linewidth=1.5)
end

@testset "4.3b / 4.3c A5 diagonal segments and B5 mirrored shapes" begin
    (; D, L, R, ids, labels, centers) = partition_data()
    upper = [r < c for r in 1:11, c in 1:11]
    diag = [r == c for r in 1:11, c in 1:11]
    corr = (angle=Source(:value, sign) => Levels(-1 => -π/4, 0 => 0, 1 => π/4),
            ratio=Source(:value, abs) => Scale(domain=(0, 1), range=(1, 5)),
            color=:value => Scale(domain=(-1, 1)))
    for case in (:A5, :B5)
        fig, ax = partition_axis()
        p = matrixplot!(ax, D; layout=L, glyph=partition_ellipse!, mask=Upper, encode=corr, colormap=:RdBu)
        bar = matrixlegend(fig[1, 2], p; source=:value)
        if case === :A5
            lines = matrixplot!(p; glyph=partition_line!, mask=Diag, encode=(color=corr.color,), colormap=:RdBu)
        else
            bubbles = matrixplot!(p; glyph=Bubble(), mask=Lower, encode=partition_area(), colormap=:RdBu)
            names = partition_names(p)
        end
        img = partition_image(fig)
        @test count(b -> b isa Colorbar, fig.content) == 1 && bar.vertical[]
        @test Tuple(Makie.widths(ax.scene.viewport[])) == (616, 616)
        @test p.index_map[] == ids[upper] && first(p.index_map[]) == 98
        s = only(p.plots)
        @test s[1][] == centers[upper]
        @test length(s.markersize[]) == 55
        @test extrema(abs.(R[ids[upper]])) == (0.06, 0.9)
        @test all(enumerate(p.index_map[])) do (k, idx)
            s.markersize[][k] ≈ Vec2f(0.86*56, 0.86*56/(1+4abs(R[idx])))
        end
        if case === :A5
            ls = only(lines.plots)
            @test ls isa Makie.LineSegments && length(ls[1][]) == 22
            @test lines.index_map[] == ids[diag]
            @test all(enumerate(centers[diag])) do (k, pt)
                ls[1][][2k-1] ≈ Point2f(pt .- 0.4) && ls[1][][2k] ≈ Point2f(pt .+ 0.4)
            end
            @test all(r -> all(c -> partition_pixel(img, ax, r, c) == RGBf(1, 1, 1), 1:r-1), 2:11)
        else
            @test bubbles.index_map[] == ids[transpose(upper)] && first(bubbles.index_map[]) == 108
            @test names.index_map[] == ids[diag] && only(names.plots).input_text[] == labels
            @test only(bubbles.plots).markersize[] ≈ Vec2f.(0.8*56 .* sqrt.(abs.(R[bubbles.index_map[]])))
            @test all(findall(upper)) do k
                r, c = Tuple(k)
                value = R[ids[r, c]]
                pixel = partition_pixel(img, ax, r, c)
                value == R[ids[c, r]] && partition_color(pixel, value) && pixel == partition_pixel(img, ax, c, r)
            end
        end
        deletematrix!(p)
    end
end

@testset "4.3c A6 overlapping squares and numbers" begin
    (; D, L, R, ids, labels, centers) = partition_data()
    fig, ax = partition_axis()
    palette = ["#AB763C", "#EAC793", "#FFFFFF", "#89CFC4", "#25877F"]
    squares = matrixplot!(ax, D; layout=L, glyph=Marker(Makie.Rect), mask=!Diag,
                          encode=partition_area(), colormap=palette)
    digits = matrixplot!(squares; glyph=NumberGlyph(), mask=!Diag, encode=(text=partition_text, color=:black))
    names = partition_names(digits)
    img = partition_image(fig)
    t = only(digits.plots)
    off = [r != c for r in 1:11, c in 1:11]
    @test ax.scene.plots == [squares, digits, names]
    @test squares.index_map[] == digits.index_map[] == ids[off]
    @test length(digits.index_map[]) == 110
    @test only(squares.plots)[1][] == t.positions[] == centers[off]
    @test parse.(Float64, t.input_text[]) == R[ids[off]]
    @test all(==(Makie.to_color(:black)), t.text_color[])
    @test names.index_map[] == ids[.!off] && only(names.plots).input_text[] == labels
    @test all(==(Makie.to_color(:red)), only(names.plots).text_color[])
    digits.visible = false
    plain = partition_image(fig)
    @test all(findall(off)) do k
        partition_color(partition_pixel(plain, ax, Tuple(k)...), R[ids[k]], palette)
    end
    @test img != plain
    @test count(==(RGBf(0, 0, 0)), RGBf.(img)) > count(==(RGBf(0, 0, 0)), RGBf.(plain))
    deletematrix!(squares)
end

function partition_a7!(fig, ax, D, L)
    calls = CountPreparation(0, 0)
    color = Source(:value, calls) => Scale(domain=(-1, 1))
    upper = Layer(Bubble(); mask=Upper, encode=partition_area(color), colormap=:RdBu)
    bubbles = matrixplot!(ax, D, upper; layout=L)
    digits = matrixplot!(bubbles; glyph=NumberGlyph(), mask=Lower, colormap=:RdBu,
                         encode=(text=partition_text, color=color), style=(glyph=(fontsize=12,),))
    names = partition_names(digits)
    bar = matrixlegend(fig[1, 2], digits; source=:value)
    return (; bubbles, digits, names, bar, upper, calls)
end

@testset "4.3c A7 disjoint regions and E4 deletion from an existing Axis" begin
    (; D, L, R, ids, labels, centers) = partition_data()
    above = [r < c for r in 1:11, c in 1:11]
    below = transpose(above)
    diag = .!(above .| below)
    for whole in (false, true)
        fig, ax = partition_axis()
        line = lines!(ax, [0, 11], [0, 11])
        baseline = subscriptions(ax)
        (; bubbles, digits, names, bar, upper) = partition_a7!(fig, ax, D, L)
        initial = partition_image(fig)
        @test ax.scene.plots == [line, bubbles, digits, names]
        @test map(p -> length(p.index_map[]), (bubbles, digits, names)) == (55, 55, 11)
        @test sort([bubbles.index_map[]; digits.index_map[]; names.index_map[]]) == 1:121
        @test bubbles.index_map[] == ids[above] && digits.index_map[] == ids[below] && names.index_map[] == ids[diag]
        @test first(bubbles.index_map[]) == 98 && first(digits.index_map[]) == 108
        @test first(only(digits.plots).input_text[]) == "0.79" && only(names.plots).input_text[] == labels
        @test count(b -> b isa Colorbar, fig.content) == 1
        if whole
            deletematrix!(names)
        else
            binding = bubbles.binding[]
            limits = ax.finallimits[]
            delete!(ax, bubbles)
            @test partition_image(fig) != initial
            @test digits.binding[] === names.binding[] === binding
            @test only(digits.plots).positions[] == centers[below] && only(names.plots).positions[] == centers[diag]
            @test ax.finallimits[] == limits && bar.parent === fig && bar.limits[] == (0, 1)
            @test_throws ArgumentError updatedata!(bubbles, R)
            @test_throws ArgumentError matrixplot!(bubbles, upper)
            for from in (digits, names)
                again = matrixplot!(from, upper)
                @test partition_image(fig) == initial
                @test again.binding[] === binding && again.index_map[] == ids[above]
                if from === names
                    changed = copy(R)
                    changed[98] = changed[108] = -0.79
                    updatedata!(digits, changed)
                    @test partition_image(fig) != initial
                    @test again.binding[].data.value === names.binding[].data.value === changed
                    @test first(only(digits.plots).input_text[]) == "-0.79"
                    @test only(again.plots)[1][] == centers[above] && only(digits.plots).positions[] == centers[below]
                end
                delete!(ax, again)
            end
            delete!(ax, digits)
            @test isnothing(bar.parent) && only(names.plots).input_text[] == labels
            delete!(ax, names)
        end
        partition_image(fig)
        @test ax.scene.plots == [line] && isnothing(bar.parent)
        @test subscriptions(ax) == baseline
    end
end

@testset "4.4c E6 shared palette and independent text size" begin
    (; D, L, R) = partition_data()
    fig, ax = partition_axis()
    (; bubbles, digits, names, bar, calls) = partition_a7!(fig, ax, D, L)
    initial = partition_image(fig)
    viewport = ax.scene.viewport[]
    ids = map(p -> copy(p.index_map[]), (bubbles, digits, names))
    t = only(digits.plots)
    original = copy(t.input_text[])
    labels = copy(only(names.plots).input_text[])
    range = bar.limits[]
    ticks = bar.ticks[]
    @test (calls.calls, calls.values) == (2, 110)
    for (palette, img) in ((:RdBu, initial), (:viridis, nothing))
        if isnothing(img)
            Makie.update!(bubbles; colormap=palette)
            Makie.update!(digits; colormap=palette)
            img = partition_image(fig)
            @test img != initial
        end
        @test ax.scene.viewport[] == viewport && length(ax.scene.plots) == 3
        @test map(p -> p.index_map[], (bubbles, digits, names)) == ids
        @test bar.limits[] == range && bar.ticks[] == ticks
        @test bar_strip(img, bar) == reference_strip(palette)
        @test original == t.input_text[] && only(names.plots).input_text[] == labels
        @test all(==(Makie.to_color(:red)), only(names.plots).text_color[])
        @test partition_color(partition_pixel(img, ax, 1, 2), R[98], palette)
        @test all(c -> partition_color(c, R[108], palette), t.text_color[][first(t.text_blocks[])])
    end
    palette_image = partition_image(fig)
    @test length(t.text_blocks[]) == 55 && all(==(Vec2f(12)), t.text_scales[])
    extents() = Makie.widths.(Makie.fast_string_boundingboxes(t))
    small = extents()
    Makie.update!(digits; style=(glyph=(fontsize=16,),))
    larger = partition_image(fig)
    @test larger != palette_image && isapprox(extents(), small .* (16/12); rtol=1e-6)
    @test all(==(Vec2f(16)), t.text_scales[])
    @test bar_strip(larger, bar) == bar_strip(palette_image, bar)
    @test all(==(Vec2f(15)), only(names.plots).text_scales[])
    @test all(findall([r <= c for r in 1:11, c in 1:11])) do k
        r, c = Tuple(k)
        partition_pixel(larger, ax, r, c) == partition_pixel(palette_image, ax, r, c)
    end
    @test (calls.calls, calls.values) == (2, 110)
    Makie.update!(bubbles; colormap=:RdBu)
    Makie.update!(digits; colormap=:RdBu, style=(glyph=(fontsize=12,),))
    @test partition_image(fig) == initial && (calls.calls, calls.values) == (2, 110)
    Makie.update!(digits; encode=(text=partition_text, color=:value => Scale(domain=(-1, 1)), fontsize=18))
    Makie.update!(digits; style=(glyph=(fontsize=16,),))
    partition_image(fig)
    @test all(==(Vec2f(18)), only(digits.plots).text_scales[])
    delete!(ax, digits)
    @test isnothing(bar.parent)
    deletematrix!(names)

    fig, ax = partition_axis()
    (; bubbles, digits, names, bar) = partition_a7!(fig, ax, D, L)
    img = partition_image(fig)
    colors = copy(only(digits.plots).text_color[])
    Makie.update!(bubbles; colormap=:viridis)
    changed = partition_image(fig)
    @test changed != img && only(digits.plots).text_color[] == colors
    @test bar_strip(changed, bar) == bar_strip(img, bar)
    deletematrix!(bubbles)
end
