# # 自定义图例
#en # Build a custom legend
#
# [双弧矩阵](mappings.md)里，指针会穿过两条弧。先让两条弧保持不动，看看指针怎样读。再把三个格子放到主图右侧，给每个表盘标出三个相关系数。
#en The needle crosses both arcs in the [double-arc matrix](mappings.md). Hold the arcs still to see how to read the needle. Then enlarge three cells beside the matrix and label each dial with its three correlations.
#
# ## 从表盘图层取样
#en ## Sample the dial layer
#
# 从本页开始时，直接载入包内的两个示例脚本。`lake_frame` 画底色、对角线缩写和下三角数值。把 `dials` 传给 `matrixlegend`，图例就能复用上三角的 `season_dial!` 和三个角度通道。
#en To start here, load the two bundled example scripts. `lake_frame` draws the background, diagonal abbreviations and numbers below the diagonal. Pass `dials` to `matrixlegend` to reuse the upper triangle’s `season_dial!` and its three angle channels.

using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "lake_water.jl"))
include(pkgdir(MatrixMakie, "examples", "lake_dials.jl"))
labels, data = lake_water()
D = MatrixData(data; rownames=labels, colnames=labels)
sweep = Scale(domain=(-1, 1), range=(-π/2, π/2), outside=:error)
rules = (outer=Source(:dry) => sweep, inner=:wet => sweep, needle=:value => sweep)
fig, ax, base = lake_frame(D; size=(940, 690))
dials = matrixplot!(base; glyph=season_dial!, mask=Upper, encode=rules)
ax.title = "Dry outer arc   /   Wet inner arc   /   Pooled needle"
nothing # hide

# ## 固定两个原始字段，只改变合并值
#en ## Fix two raw fields and vary the pooled value
#
# 取出浊度与叶绿素 a 的枯水期和丰水期系数，传给 `fixed`。让 `:value` 依次取 −0.60、0 和 +0.60。三个样本都要走一次 `rules`，因此这里填相关系数。前两个合并值只用于演示，第三个接近模拟数据中这一格的合并值。
#en Pass the dry and wet correlations for Turb and Chl a to `fixed`. Vary `:value` through −0.60, 0 and +0.60. Each sample goes through `rules`, so supply correlations. The first two pooled values are illustrative. The third approximates the pooled value in the simulated cell.

c = cellat(dials, cellcenter(dials, 1, 2))
fixed_seasons = (dry=c.data.dry, wet=c.data.wet)
needles = GlyphLegend(:value; values=[-0.6, 0, 0.6], fixed=fixed_seasons,
    labels=["−0.60", "0", "+0.60"], title="Pooled r")
guide = Figure(size=(560, 190))
key = matrixlegend(guide[1, 1], dials, needles;
    vertical=false, labelposition=:bottom, gap=24, cellsize=136)
guide
save("needles.png", guide); # hide

# ![三个样本的橙弧和蓝弧都保持向左，指针依次偏左、竖直、偏右](needles.png)
#en ![The orange and blue arcs stay to the left while the needle points left, straight up and right.](../../../../generated/cases/custom/needles.png)
#
# ## 用最终参数画示意符号
#en ## Draw reference symbols from final parameters
#
# 如果只想说明三种方向关系，可以跳过映射。`samples` 接收图元的关键字参数，`outer`、`inner`、`needle` 现在都用弧度。把新配置交给 `Makie.update!`，保留原来的横排和样本大小。
#en For a guide to three sign patterns, skip the encoding. `samples` accepts the glyph’s keyword arguments, so `outer`, `inner` and `needle` now take radians. Pass the new specification to `Makie.update!` to keep the horizontal arrangement and sample size.

patterns = GlyphLegend(; samples=[
    (outer=-π/3, inner=-π/4, needle=π/4),
    (outer=π/3, inner=π/4, needle=π/5),
    (outer=-π/3, inner=-π/4, needle=-π/5)],
    labels=["Reversal", "All positive", "All negative"], title="Sign patterns")
Makie.update!(key; spec=patterns)
guide
save("patterns.png", guide); # hide

# ![手工设置角度得到方向反转、全正、全负三种示意表盘](patterns.png)
#en ![Explicit angles illustrate a sign reversal, three positive values and three negative values.](../../../../generated/cases/custom/patterns.png)
#
# ## 让图例回到矩阵里的三对指标
#en ## Return to three pairs in the matrix
#
# 用 `cells` 指定[第一篇](glyphs.md)的三个格子。`index=:original` 让索引跟随原表里的指标。默认的 `:display` 则跟随显示位置。真实格子按当前数据和映射重算，普通图层掩膜不会把它们从图例里筛掉。
#en Use `cells` for the three pairs from the [first example](glyphs.md). With `index=:original` the indices stay with the original variables. The default `:display` follows display positions. Real samples use the current data and encoding, and the layer’s ordinary mask does not filter them out of the legend.

indices = [(1, 2), (3, 4), (1, 8)]
pairlabels = [labels[i] * " × " * labels[j] for (i, j) in indices]
realpairs = GlyphLegend(; cells=indices, index=:original, labels=pairlabels)
Makie.update!(key; spec=realpairs)
guide
save("realpairs.png", guide); # hide

# ![图例换成 Turb 与 Chl a、TP 与 TN、Turb 与 SD 的真实单元格，最后一根指针接近左端](realpairs.png)
#en ![Actual cells for Turb and Chl a, TP and TN, and Turb and SD. The last needle nearly reaches the left end.](../../../../generated/cases/custom/realpairs.png)
#
# ## 在每个样本下方对齐三个读数
#en ## Align three readings under each sample
#
# 把同一份 `realpairs` 放到主图右侧。`size` 指定图例绘图区的宽和高，原点在中央，单位是逻辑像素。`cellsize=150` 让每个图元按边长 150 的格子重新绘制。用 `place!` 放置图元，文字和位置由回调负责。
#en Reuse `realpairs` to the right of the main matrix. `size` sets the width and height of the legend area in logical pixels with the origin at its center. Each glyph is redrawn in a cell of side `cellsize=150`. Use `place!` to position the glyph. The callback handles the text and spacing.
#
# `item.label` 是指标对的名字，`item.params` 存放传给图元的角度。因为本例的映射是 `θ = r × π/2`，用 `2θ / π` 就能还原读数。三列文字的颜色分别跟随外弧、内弧和指针。
#en `item.label` names the pair. `item.params` holds the angles passed to the glyph. This mapping uses `θ = r × π/2`, so `2θ / π` recovers the reading. Color the three text columns to match the outer arc, inner arc and needle.

matrixlegend(fig[1, 2], dials, realpairs; size=(220, 600), cellsize=150) do ax, items, place!
    label(x, y, s; color="#132C43", font=:regular) =
        text!(ax, x, y; text=s, align=(:center, :center), fontsize=16, color, font)
    colors = ("#D57113", "#087FBB", "#132C43")
    for (x, name, color) in zip((-70, 0, 70), ("Dry", "Wet", "Pooled"), colors)
        label(x, 270, name; color, font=:bold)
    end
    for (i, item) in enumerate(items)
        y = 165 - 178 * (i - 1)
        place!(item, 0, y)
        label(0, y + 66, item.label; font=:bold)
        label(-88, y - 29, "−1")
        label(88, y - 29, "+1")
        p = item.params
        for (x, θ, color) in zip((-70, 0, 70), (p.outer, p.inner, p.needle), colors)
            label(x, y - 64, @sprintf("%+.2f", 2θ / π); color, font=:bold)
        end
    end
end
fig
save("comparisons.png", fig); # hide
#md deletematrix!(base); # hide

# ![右侧图例放大三个格子，浊度与叶绿素 a 下方依次标出 −0.75、−0.77 和 +0.60](comparisons.png)
#en ![The key enlarges three cells. Turb and Chl a read −0.75, −0.77 and +0.60.](../../../../generated/cases/custom/comparisons.png)
#
# 这里为三个样本每隔 178 像素留一行。增加样本时相应调整 `size` 和行间距。回调可能随数据更新再次执行，`place!` 只在这次调用内使用。若只需要横排或竖排，沿用前面的自动布局即可。
#en This layout spaces three samples 178 pixels apart. Adjust `size` and the spacing for more samples. Updates can run the callback again, so use `place!` only within that call. For a simple row or column, use the automatic layout above.
#
# 第一对的两条弧与指针方向相反，另外两对方向一致。[最后一篇](masks.md)在全部 28 对指标中找出这样的反转，再按强度和配对次数筛选。
#en Only the first pair has both arcs pointing away from the needle. The [last example](masks.md) finds reversals among all 28 pairs and filters them by magnitude and sample count.
#
# API 速查　[`GlyphLegend`](@ref) · [`matrixlegend`](@ref) · [`cellcenter`](@ref) · [`cellat`](@ref)
#en API reference　[`GlyphLegend`](@ref) · [`matrixlegend`](@ref) · [`cellcenter`](@ref) · [`cellat`](@ref)
