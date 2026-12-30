# # 自定义映射
#en # Define custom mappings
#
# [上一页](glyphs.md)为三个格子算好了角度。回到八项水质指标，怎样保证任意一条弧和任意一根指针指到同一处时，表示的相关系数都相同？
#en The [previous page](glyphs.md) computed angles for three cells. With eight water measurements, how can we make sure an arc tip and a needle at the same position always mean the same correlation?
#
# ## 把三个系数留在原来的表里
#en ## Keep the three coefficients in their original tables
#
# 从头运行本页即可。`lake_water.jl` 提供[模拟数据](../custom.md)，`lake_dials.jl` 提供上一页的 `season_arc!`、`season_dial!` 和本例的底图函数 `lake_frame`。替换数据时，保持五张矩阵的行列顺序一致。
#en Start here in a fresh session. The file `lake_water.jl` supplies the [simulated data](../custom.md). The file `lake_dials.jl` provides the previous page’s `season_arc!` and `season_dial!` along with a helper, `lake_frame`, for the base layers. Keep all five matrices in the same order when substituting your own data.

using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "lake_water.jl"))
include(pkgdir(MatrixMakie, "examples", "lake_dials.jl"))
labels, data = lake_water()
D = MatrixData(data; rownames=labels, colnames=labels)
fig, ax, base = lake_frame(D)
c = cellat(base, cellcenter(base, 1, 2))
@assert (c.data.nd, c.data.nw) == (44, 46)
@assert c.value == data.value[1, 2]

# `lake_frame` 用 `Tile()` 区分三块背景，再用两层 `NumberGlyph()` 分别在 `Diag` 写指标缩写、在 `Lower` 写合并相关系数。沿对角线找到 Turb 和 Chl a，上三角第一行第二列留给表盘，下三角第二行第一列已经标出 **+0.60**。
#en The helper uses `Tile()` for three background colors and two `NumberGlyph()` layers for the abbreviations on `Diag` and the pooled correlations in `Lower`. Find Turb and Chl a on the diagonal. The dial goes in row 1, column 2, opposite **+0.60** in row 2, column 1.
#
# ## 先映射枯水期
#en ## Map the dry season first
#
# 固定输入域为相关系数的完整范围。`outside=:error` 让超出范围的数值报错。`Source(:dry)` 读取枯水期的系数，`angle` 对应单弧函数的同名关键字。
#en Fix the domain to the full correlation range. With `outside=:error` an out-of-range number raises an error. `Source(:dry)` reads the dry-season correlation and `angle` names the corresponding keyword of the single-arc glyph.

sweep = Scale(domain=(-1, 1), range=(-π/2, π/2), outside=:error)
dials = matrixplot!(base; glyph=season_arc!, mask=Upper,
    encode=(angle=Source(:dry) => sweep,))
ax.title = "Dry season above   /   Pooled r below"
fig
save("dry.png", fig); # hide

# ![上三角只画枯水期的橙弧，下三角是合并相关系数。第一行第二列的弧向左，对称位置标着 +0.60](dry.png)
#en ![Dry-season arcs above the diagonal and pooled correlations below. The first arc extends left, opposite a pooled value of +0.60.](../../../../generated/cases/custom/dry.png)
#
# 如果三张表分别从观测的最小值和最大值估计范围，零点就可能偏离正上方。共用这组固定端点，即使一张表里全是正数，零点也不移动。
#en Estimating endpoints separately from each table could move zero away from the top. These fixed endpoints keep zero in place even if all readings in one table are positive.
#
# ## 逐个指定图元参数
#en ## Map one keyword at a time
#
# 换上双弧图元，三个通道复用 `sweep`。`:wet => sweep` 是 `Source(:wet) => sweep` 的简写。原来的 `angle` 只适用于单弧，所以在同一次更新里换掉图元和整组映射。
#en Switch to the double arc and reuse `sweep` for all three channels. The rule `:wet => sweep` is shorthand for `Source(:wet) => sweep`. The old `angle` keyword belongs to the single arc, so replace the glyph and its entire encoding in one update.

rules = (outer=Source(:dry) => sweep, inner=:wet => sweep, needle=:value => sweep)
Makie.update!(dials; glyph=season_dial!, encode=rules)
ax.title = "Dry outer arc   /   Wet inner arc   /   Pooled needle"
fig
save("seasons.png", fig); # hide

# ![28 个双弧表盘位于上三角。浊度与叶绿素 a 两弧向左、指针向右，总磷与总氮三个读数都向右](seasons.png)
#en ![Twenty-eight dials in the upper triangle. Turb and Chl a have leftward arcs and a rightward needle. All three readings for TP and TN point right.](../../../../generated/cases/custom/seasons.png)
#
# ## 一次返回整组参数
#en ## Return the complete set of keywords
#
# 也可以把函数直接交给 `encode`。用公开的 `MatrixMakie.prepare` 在格子外准备一次尺度，返回的对象可以直接调用。这里两个端点都已固定，所以传入 `data.value` 就足够了。三个读数中有缺失值或非有限值时，让函数返回 `nothing` 跳过这个格子。
#en You can also pass a function directly to `encode`. Prepare the scale once outside the cell function with the public hook `MatrixMakie.prepare`. Its result is callable. Both endpoints are fixed, so supplying `data.value` is sufficient. Return `nothing` to skip a cell with a missing or nonfinite reading.

to_angle = MatrixMakie.prepare(sweep, data.value)
function dial_angles(c)
    dry, wet, pooled = c.data.dry, c.data.wet, c.value
    all(x -> !ismissing(x) && isfinite(x), (dry, wet, pooled)) || return nothing
    return (outer=to_angle(dry), inner=to_angle(wet), needle=to_angle(pooled))
end

angles = dial_angles(c)
@assert angles.outer ≈ c.data.dry * π/2
@assert angles.inner ≈ c.data.wet * π/2
@assert angles.needle ≈ c.value * π/2
Makie.update!(dials; encode=dial_angles)
fig
@assert !isempty(Makie.colorbuffer(fig)) # hide
nothing # hide
#md deletematrix!(base); # hide

# 两种写法在这组数据上得到相同的图。各通道独立时，逐项写能直接看出字段和参数的对应关系。如果几个参数共用中间计算，或整格要一起跳过，函数更方便。手工准备的 `to_angle` 使用固定范围。若范围要随数据更新，交给 `Source` 和 `Scale` 管理更合适。
#en Both encodings give the same plot here. Individual rules make independent source-to-keyword mappings easy to see. A function is convenient when keywords share a calculation or a cell needs to be skipped as a whole. The manually prepared `to_angle` uses a fixed range. For bounds that follow data updates, let `Source` and `Scale` manage preparation.
#
# [下一篇](legends.md)沿用逐项映射，先固定两条弧只改变指针，再放大真实格子读三个系数。
#en [Next](legends.md), use the individual rules to vary the needle with both arcs fixed, then enlarge actual cells to read all three coefficients.
#
# API 速查　[`Source`](@ref) · [`Scale`](@ref) · [`MatrixMakie.prepare`](@ref) · [`Upper`](@ref) · [`cellat`](@ref)
#en API reference　[`Source`](@ref) · [`Scale`](@ref) · [`MatrixMakie.prepare`](@ref) · [`Upper`](@ref) · [`cellat`](@ref)
