# # 双向箭头与共享宽度尺度
#en # Two directions on one width scale
#
# [上一张气泡图](flows.md)合计了两个方向的传输量。现在给每个方向留一条平行的斜线。**左下箭头**表示数据从列 I 流到行 J，**右上箭头**表示从行 J 写回列 I。灰色虚线表示该方向当天无传输。
#en The [bubble chart](flows.md) added the volumes in both directions. Now give each direction its own diagonal. An arrow **down and left** means a read from column I to row J. An arrow **up and right** means a write from row J back to column I. Gray dashes mark an idle direction.
#
# ## 先看左上角的四格
#en ## Start with the first four cells
#
# 取完整矩阵的前两行和前两列。第一行两格都有读写，第二行第一格只有写回，最后一格全天空闲。先用相同宽度画出所有有传输的方向。
#en Take the first two rows and columns. Both pairs in the first row have reads and writes. The lower left pair has writes only and the lower right pair was idle all day. Start with one width for every active direction.

using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "transfers.jl"))
A, rows, cols = transfer_example()
sample = MatrixData(A[1:2, 1:2]; rownames=rows[1:2], colnames=cols[1:2])
@assert A[2, 1].ij === nothing && volume(A[2, 1].ji) == 36

# 在[格内局部坐标](../../guide/glyphs/units.md)中，先沿水平轴画一支只有下侧箭翼的箭。令 `x` 沿箭杆，`y` 垂直于箭杆。`point` 将轮廓平移 0.122 个短边单位，再旋转 45°。`s = 1` 指向右上，`s = -1` 把整支箭绕格心转半圈，箭翼始终朝外。
#en In [local coordinates](../../guide/glyphs/units.md), start with a horizontal arrow with a barb on its lower side. Let `x` run along the shaft and `y` across it. The `point` function offsets the arrow by 0.122 of the shorter cell side, then rotates it 45°. Use `s = 1` for the upper right. With `s = -1` the whole arrow turns another half turn around the cell center. Both barbs face outward.
#
# `w` 是箭杆宽度占短边的比例。宽度为零时，沿原来的方向画三段短线。这个分支只结束当前一支箭的绘制，同格的反向数据仍会用到。
#en The width `w` is a fraction of the shorter side. At zero, draw three dashes along the same diagonal. Returning here finishes just this arrow and leaves the other direction available.

function half_arrow!(pen, s, w)
    point(x, y) = (s * (x - y + 0.122) / sqrt(2) * cs,
                   s * (x + y - 0.122) / sqrt(2) * cs)
    if iszero(w)
        marks = [point(x + d, 0) for x in (-0.24, 0, 0.24) for d in (-0.064, 0.064)]
        Makie.linesegments!(pen, marks; color="#B5C1CB", linewidth=0.019cs)
        return
    end
    r = w / 2
    b = 0.36 - (0.127 + 0.65w)
    outline = [point(-0.36, r), point(-0.36, -r), point(b + 0.028, -r),
               point(b, -r - 0.09), point(0.36, r)]
    Makie.poly!(pen, outline; color="#136AA7")
end

function pair!(pen; down, up)
    half_arrow!(pen, -1, down)
    half_arrow!(pen,  1, up)
end
nothing # hide

# 一次调用 `pair!` 就画完一个格子。即使两个方向都空闲也要画两条虚线，所以这里去掉气泡图的掩膜。画在图例里的箭头也会按各自格子的短边缩放。
#en A single call to `pair!` draws a cell. Drop the bubble mask so even a fully idle pair gets two dashed lines. Legend arrows will also scale to their own sample cells.

axes_style = (xaxisposition=:top, xticksvisible=false, yticksvisible=false)
width_if_active(t) = iszero(volume(t)) ? 0.0 : 0.065
fig, ax, small = matrixplot(sample; glyph=pair!,
    encode=(down=c -> width_if_active(c.value.ij), up=c -> width_if_active(c.value.ji)),
    gridvisible=true, gridcolor="#B5C1CB", gridwidth=1.4,
    axis=(; axes_style..., aspect=DataAspect()), figure=(size=(395, 380),))
hidespines!(ax)
fig
save("directions.png", fig); # hide
@assert length(small.encoded[].cells) == 4 # hide
@assert count(p -> p.down > 0, small.encoded[].params) == 2 # hide
@assert count(p -> p.up > 0, small.encoded[].params) == 3 # hide

# ![放大的四格中，第一行各有两支等宽单边箭头。第二行左格只有右上箭头，右格只有两条虚线](directions.png)
#en ![Each top cell has two arrows of equal width. The lower left has only an upward arrow and the lower right has two dashed lines.](../../../../generated/cases/data/directions.png)
#
# ## 让两个方向共用宽度尺度
#en ## Share one width scale
#
# J01 从 I01 读了 28 GiB，也写回 28 GiB。从 I02 读取 120 GiB，却只写回 65 GiB。现在让箭杆宽度与各自的传输量成正比，第一格仍然等宽，第二格的读取箭头应当更粗。
#en J01 read 28 GiB from I01 and wrote 28 GiB back. It read 120 GiB from I02 and wrote back only 65 GiB. Make shaft width proportional to volume. The first pair should stay equal while the second read arrow becomes wider.
#
# `Source(:value, f)` 会把 `Link` 交给 `f`。两条规则声明相同的 `share=:volume`，让尺度在两组数据中一起找上限。单独复用同一个自动尺度配置时，各通道仍会各自准备范围。先用这四格检查差别。
#en `Source(:value, f)` passes a `Link` to `f`. Both rules declare `share=:volume` to find one upper bound across the two inputs. Reusing a scale specification without a shared name would still fit each channel separately. Check this on the four cells.

width_scale = Scale(domain=(0, nothing), range=(0, 0.115), share=:volume)
widths = (down=Source(:value, link -> volume(link.ij)) => width_scale,
          up=Source(:value, link -> volume(link.ji)) => width_scale)
Makie.update!(small; encode=widths)
fig
save("widths.png", fig); # hide
@assert MatrixMakie.domain(small.rules[].down.prepared) == MatrixMakie.domain(small.rules[].up.prepared) == (0, 120) # hide
@assert small.encoded[].params[3].up ≈ 0.115 * 65 / 120 # hide
#md deletematrix!(small); # hide

# ![同一组四格按传输量改变粗细，右上格的读取箭杆约为写回箭杆的 1.85 倍](widths.png)
#en ![After scaling, the read arrow in the upper right is about 1.85 times as thick as the write arrow.](../../../../generated/cases/data/widths.png)
#
# 四格中最大的写回量是 65 GiB。如果分开定上限，65 和 120 都会画到最粗。共享后，65 对应的宽度为 `0.115 × 65 / 120` 个短边单位。
#en The largest write here is 65 GiB. With separate upper bounds, 65 and 120 would both produce the widest shaft. Sharing gives 65 a width of `0.115 × 65 / 120` times the shorter side.
#
# ## 回到九行十二列
#en ## Return to all nine rows and twelve columns
#
# 每三行、每四列分成一组，组间留出四分之一个格子的间隙。用 `Layer` 把图元和两个取值规则放在一起。把三个读写量相同的 `Link` 交给 `GlyphLegend`，图例就能沿用主图的宽度尺度。
#en Group every three rows and four columns, leaving a quarter-cell gap. Use `Layer` to keep the glyph and its two rules together. Give `GlyphLegend` three records with equal reads and writes to replay the width mapping from the matrix.

D = MatrixData(A; rownames=rows, colnames=cols)
L = MatrixLayout(D; rowgroups=repeat(1:3; inner=3), colgroups=repeat(1:3; inner=4),
    rowgap=0.25, colgap=0.25)
arrows = Layer(pair!; encode=widths)
full, ax2, p = matrixplot(D, arrows; layout=L, axis=axes_style,
    gridvisible=true, gridcolor="#DCE5ED", figure=(size=(880, 595),))
hidespines!(ax2)
amounts = [20, 60, 120]
key_links = [Link(Transfer(g, 350), Transfer(g, 350)) for g in amounts]
matrixlegend(full[1, 2], p, GlyphLegend(:value; values=key_links,
    labels=string.(amounts), title="GiB per day"); cellsize=56)
full
save("volumes.png", full); # hide
@assert cellat(p, cellcenter(p, 7, 3)).value == A[7, 3] # hide
#md deletematrix!(p); # hide

# ![单色双向箭头按三个节点组排列。J07 行 I03 列的左下箭头粗，右上箭头细，右侧图例给出三种日传输量](volumes.png)
#en ![Three node groups with single-color arrows. J07 and I03 have a thick read arrow and a thin write arrow. Three daily volumes appear at right.](../../../../generated/cases/data/volumes.png)
#
# 第三组第一行的 J07 向第一组的 I03 写回 18 GiB，只相当于读取量 112 GiB 的约六分之一。[下一篇](relations.md)用速率给箭头上色，看看这支细箭头为何更深。
#en J07 in the third group writes 18 GiB to I03 in the first group, about one sixth of its 112 GiB of reads. [Next](relations.md), color each arrow by rate to see why the thin one is darker.
#
# API 速查　[`cs`](@ref) · [`Source`](@ref) · [`Scale`](@ref) · [`Layer`](@ref) · [`MatrixLayout`](@ref) · [`GlyphLegend`](@ref) · [`matrixlegend`](@ref)
#en API reference　[`cs`](@ref) · [`Source`](@ref) · [`Scale`](@ref) · [`Layer`](@ref) · [`MatrixLayout`](@ref) · [`GlyphLegend`](@ref) · [`matrixlegend`](@ref)
