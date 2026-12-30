# # 传输速率与双向图例
#en # Transfer rates and paired arrow legends
#
# J07 从 I03 读了 112 GiB，写回 18 GiB。为什么[上一张图](intervals.md)里较细的箭头反而应该画得更深？给两个方向分别填入传输期间的平均速率，再用图例把方向、量和速率分开说明。
#en J07 read 112 GiB from I03 and wrote back 18 GiB. Why should the thinner arrow in the [previous plot](intervals.md) be darker? Color each direction by its average rate while active, then give direction, volume and rate separate keys.
#
# ## 沿用同一对节点
#en ## Follow the same pair of nodes
#
# `Link.ij` 和 `Link.ji` 各自保存一条 `Transfer` 或 `nothing`。传输量按一天累计，单位是 GiB。速率的单位是 MiB/s。换成自己的日志时，同一方向的平均速率可以用 `1024 * gib / active_seconds` 计算，全天没有传输时保留 `nothing`。
#en Each field of a `Link`, `ij` or `ji`, holds either a `Transfer` or `nothing`. Daily volume is in GiB and rate in MiB/s. For your own logs, compute each direction’s average rate with `1024 * gib / active_seconds` and use `nothing` when no data moved that day.

using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "transfers.jl"))
A, rows, cols = transfer_example()
D = MatrixData(A; rownames=rows, colnames=cols)
L = MatrixLayout(D; rowgroups=repeat(1:3; inner=3), colgroups=repeat(1:3; inner=4),
    rowgap=0.25, colgap=0.25)
@assert (A[7, 3].ij.mib_per_s, A[7, 3].ji.mib_per_s) == (92, 435)

# ## 给单边箭头加圆角
#en ## Round the half arrows
#
# 两支粗箭头并排时，内侧的直边留出一条白缝，箭翼只向外伸。沿用上一页的轮廓，用[贝塞尔路径](../../guide/glyphs/custom_glyphs.md)把箭尾和箭翼转角修圆。`r` 是半个杆宽，`x` 是圆尾与直边的交点横坐标，`b` 决定箭翼从哪里开始。
#en When two thick arrows sit side by side, their straight inner edges leave a white gap and the barbs extend outward. Round the tail and corners of the previous outline with a [Bézier path](../../guide/glyphs/custom_glyphs.md). Here `r` is half the shaft width, `x` is where the tail meets the straight sides and `b` sets the start of the barb.

function arrow_path(point, w)
    move(x, y) = Makie.MoveTo(point(x, y)...)
    line(x, y) = Makie.LineTo(point(x, y)...)
    curve(a, b, c, d, e, f) = Makie.CurveTo(point(a, b)..., point(c, d)..., point(e, f)...)
    r = w / 2
    x = -0.36 + r
    b = 0.36 - (0.127 + 0.65w)
    Makie.BezierPath([
        move(x, r), curve(x - 4r/3, r, x - 4r/3, -r, x, -r),
        line(b + 0.021, -r),
        curve(b + 0.029, -r, b + 0.031, -r - 0.004, b + 0.028, -r - 0.013),
        line(b, -r - 0.09),
        curve(b - 0.004, -r - 0.102, b + 0.004, -r - 0.105, b + 0.014, -r - 0.097),
        line(0.355, r - 0.017), curve(0.368, r - 0.005, 0.365, r, 0.348, r),
        Makie.ClosePath()
    ])
end
nothing # hide

# 路径的坐标都是普通数值，交给 `poly!` 时通过 `scale=cs` 一次换成格内尺寸。画虚线时给每个端点乘上 `cs`。先判断传输量是否为零，只有画实心箭头时才读取 `t.mib_per_s`。
#en The path uses plain numbers. Pass `scale=cs` to `poly!` to scale the entire outline to the shorter side of a cell. For dashes, multiply each endpoint by `cs`. Test the width before accessing `t.mib_per_s` so that an idle direction needs no rate.

function transfer_arrow!(pen, t, w, s)
    point(x, y) = (s * (x - y + 0.122) / sqrt(2), s * (x + y - 0.122) / sqrt(2))
    if iszero(w)
        marks = [map(u -> u * cs, point(x + d, 0))
                 for x in (-0.24, 0, 0.24) for d in (-0.064, 0.064)]
        Makie.linesegments!(pen, marks; color="#B5C1CB", linewidth=0.019cs)
    else
        Makie.poly!(pen, arrow_path(point, w); scale=cs, color=t.mib_per_s)
    end
end

function duplex!(pen; link, down, up)
    transfer_arrow!(pen, link.ij, down, -1)
    transfer_arrow!(pen, link.ji, up, 1)
end
nothing # hide

# ## 两个方向共用一条颜色条
#en ## Share a colorbar between directions
#
# `link=c -> c.value` 把完整记录交给图元，另外两个通道只负责宽度。这里把宽度的输入范围固定在 0 到 120 GiB，方便跨天比较。超过上限会报错。若希望跟随当天最大值，可以换回[上一页](intervals.md)的 `domain=(0, nothing)`。
#en The rule `link=c -> c.value` passes the full record to the glyph. Two other channels control width. Fix the input range at 0 to 120 GiB for comparisons across days. Larger values raise an error. To adapt to the day’s maximum, return to `domain=(0, nothing)` from the [previous example](intervals.md).
#
# 两次 `poly!` 都传入原始速率，由同一层的 `colorrange` 和 `colormap` 着色。速率从 50 增至 550 MiB/s 时，蓝色逐渐加深。把竖向颜色条放在主图同一行，刻度每隔 50 MiB/s 标一次。
#en Both calls to `poly!` supply raw rates. The layer’s `colorrange` and `colormap` turn them into progressively darker blues from 50 to 550 MiB/s. Put a vertical colorbar in the same layout row as the matrix, with a tick every 50 MiB/s.

thickness = Scale(domain=(0, 120), range=(0, 0.115), share=:volume, outside=:error)
blues = ["#75BDE0", "#4CA3D3", "#2988C0", "#136AA7", "#0A4E88", "#082F5B"]
arrows = Layer(duplex!; colormap=blues, colorrange=(50, 550),
    encode=(link=c -> c.value,
            down=Source(:value, x -> volume(x.ij)) => thickness,
            up=Source(:value, x -> volume(x.ji)) => thickness))
fig, ax, p = matrixplot(D, arrows; layout=L, gridvisible=true,
    gridcolor="#DCE5ED", gridwidth=0.95, figure=(size=(978, 758),),
    axis=(xaxisposition=:top, xticksvisible=false, yticksvisible=false,
          xticklabelpad=10, yticklabelpad=12))
hidespines!(ax)
bar = matrixlegend(fig[1, 2], p; vertical=true, values=50:50:550,
    title="Transfer rate (MiB/s)")
bar.width = 19
bar.spinewidth = 0
bar.ticksize = 5
bar.tickwidth = 1
bar.ticklabelsize = 15
nothing # hide

# ## 固定速率，比较方向和传输量
#en ## Hold rate fixed to compare direction and volume
#
# 底部图例都用 350 MiB/s。左边三个样本只改变哪个方向有记录。右边三个样本让两支箭一样粗，标签表示**每个方向**的 GiB 数。每个样本都是完整的 `Link`，用 `GlyphLegend(:value; values=...)` 就可以重新执行同一套映射。
#en All samples below use 350 MiB/s. The first three vary which directions have records. The last three use equally thick arrows and label the GiB **per direction**. Each sample is a full `Link`, so `GlyphLegend(:value; values=...)` can replay the same mapping.

keys_row = GridLayout(fig[2, 1:2]; tellwidth=false, halign=:center)
Label(keys_row[1, 1], "Direction"; font=:bold)
Label(keys_row[1, 5], "GiB per day"; font=:bold)
t = Transfer(55, 350)
samples = [(Link(t, nothing), "Read I → J"), (Link(nothing, t), "Write J → I"),
           (Link(nothing, nothing), "Idle")]
for g in (20, 60, 120)
    both = Transfer(g, 350)
    push!(samples, (Link(both, both), string(g)))
end
for (slot, (link, label)) in zip((2, 3, 4, 6, 7, 8), samples)
    spec = GlyphLegend(:value; values=[link], labels=[label])
    key = matrixlegend(keys_row[1, slot], p, spec; cellsize=50)
    key.axis.yticklabelsize = 15
    key.axis.yticklabelpad = 2
    @assert only(key.entries).params.link == link # hide
end
colgap!(keys_row, 13)
colgap!(keys_row, 4, 32)
rowsize!(fig.layout, 2, 52)
fig
save("duplex.png", fig); # hide
@assert bar.vertical[] && bar.ticksvisible[] && first(bar.ticks[]) == collect(50:50:550) # hide
@assert all(abs(edge(bar.layoutobservables.computedbbox[])[2] - edge(ax.scene.viewport[])[2]) <= 1 for edge in (minimum, maximum)) # hide
@assert all(v -> v.down ≈ volume(v.link.ij) * 0.115 / 120 && v.up ≈ volume(v.link.ji) * 0.115 / 120, p.encoded[].params) # hide

# ![九行十二列的双向传输矩阵，J07 与 I03 的读取箭头粗而浅，写回箭头细而深。右侧速率颜色条与矩阵等高，下方是方向和传输量图例](duplex.png)
#en ![In the nine-by-twelve matrix, J07 and I03 have a thick pale read arrow and a thin dark write arrow. The full-height rate scale is at right and direction and volume keys are below.](../../../../generated/cases/data/duplex.png)
#
# ## 找出跨组的大流量慢传输
#en ## Find large slow transfers between groups
#
# 回到 J07 与 I03。左下箭头粗而浅，表示 **112 GiB、92 MiB/s**。右上箭头细而深，表示 **18 GiB、435 MiB/s**。还可以让 `Where` 找出分属不同组、任一方向达到 90 GiB 且该方向速率低于 150 MiB/s 的节点对。
#en At J07 and I03 the thick, pale arrow points down and left for **112 GiB at 92 MiB/s**. The thin, dark arrow points up and right for **18 GiB at 435 MiB/s**. Use `Where` to find pairs in different groups where one direction carries at least 90 GiB at less than 150 MiB/s.

slow(t) = !isnothing(t) && t.gib >= 90 && t.mib_per_s < 150
across = Where(c -> c.rowgroup != c.colgroup)
large_slow = Where(c -> slow(c.value.ij) || slow(c.value.ji))
Makie.update!(p; mask=across & large_slow)
@assert cellat(p, cellcenter(p, 7, 3)).value == A[7, 3]
@assert Set(p.encoded[].cells) == Set([CartesianIndex(7, 3), CartesianIndex(4, 9)]) # hide
fig
@assert count(b -> b.row != b.col, matrixblocks(p)) == 6 # hide
save("cross_group.png", fig); # hide
#md Makie.update!(p; mask=nothing) # hide
#md @assert length(p.encoded[].cells) == length(A) # hide
#md deletematrix!(p); # hide

# ![筛选后只有 J04 与 I09、J07 与 I03 两格保留，J04 只有写回，J07 仍能看到两个方向](cross_group.png)
#en ![Only J04 with I09 and J07 with I03 remain. J04 shows just a write and J07 still shows both directions.](../../../../generated/cases/data/cross_group.png)
#
# 每 3 行、4 列成一块。`mask=across & large_slow` 筛出两格。若要圈出全部六个非对角块，在图层仍有效时调用 `matrixgrid!(p; blockvisible=true, blockmask=!Diag)`。这只改变[块框](../../guide/axes/blocks.md)，数据筛选仍由 `mask` 控制。
#en Each block spans three rows and four columns. `mask=across & large_slow` keeps two cells. To outline all six off-diagonal blocks, call `matrixgrid!(p; blockvisible=true, blockmask=!Diag)` on the live layer. This changes [outlines](../../guide/axes/blocks.md) while `mask` still filters the data.
#
# 掩膜选择整格，所以 J07 那支快速写回的细箭头仍在。另一格 J04 与 I09 只有写回，左下的虚线表示读取量为零。用 `Makie.update!(p; mask=nothing)` 恢复全图，或回到[多类型数据](../data.md)对照最初的总量热图。
#en The mask selects whole cells, so the thin, fast write at J07 stays visible. J04 and I09 have only a write. Their dashed read means zero volume. Use `Makie.update!(p; mask=nothing)` to restore the matrix or return to [Different data types](../data.md) to compare it with the initial heatmap.
#
# API 速查　[`Layer`](@ref) · [`Scale`](@ref) · [`cs`](@ref) · [`GlyphLegend`](@ref) · [`matrixlegend`](@ref) · [`Where`](@ref) · [`cellcenter`](@ref) · [`cellat`](@ref)
#en API reference　[`Layer`](@ref) · [`Scale`](@ref) · [`cs`](@ref) · [`GlyphLegend`](@ref) · [`matrixlegend`](@ref) · [`Where`](@ref) · [`cellcenter`](@ref) · [`cellat`](@ref)
