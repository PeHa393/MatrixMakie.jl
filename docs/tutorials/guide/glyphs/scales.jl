# # 连续、分类与分箱尺度
#en # Continuous, categorical and binned scales
#
# 同一份门店销量表，可以比较件数、判断是否达标，也可以只看各店自己的旺季。先确定读者需要比较什么，再选尺度。
#en The same sales table can compare units sold, flag performance against targets or reveal each store’s peak season. Choose a scale for the comparison you need.
#
# ## 连续尺度的输入域和输出范围
#en ## Input domain and output range
#
# 模拟 8 家门店一年的目标和实际销量。小店与大店的基数相差近十倍。`domain` 用件数，`range` 用通道单位。直径和件数的平方根成正比，便于比较气泡面积。
#en Simulate monthly targets and sales for 8 stores. Their baseline volumes differ by almost a factor of ten. `domain` is in units sold and `range` is in channel units. Scaling diameter with the square root of sales makes bubble area comparable.

using CairoMakie, MatrixMakie, Random

rng = Xoshiro(410)
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
base = [90, 120, 155, 240, 370, 450, 620, 840]
season = [0.78, 0.72, 0.88, 0.91, 1.04, 1.16, 0.94, 0.86, 1.02, 1.17, 1.32, 1.55]
plan = round.(Int, base .* season')
sales = round.(Int, plan .* clamp.(1 .+ 0.18 .* randn(rng, 8, 12), 0.45, 1.5))
kind = repeat(["local", "hub"], inner=4)
D = MatrixData((value=sales, target=plan);
    rownames=string.("S", 1:8), colnames=months, rowdata=(kind=kind,))
L = MatrixLayout(D; rowgroups=:kind, rowgap=0.3)
volume = Scale(sqrt; domain=(0, nothing), range=(0, 0.86))
fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(),
    encode=(size=:value => volume, color=:teal),
    gridvisible=true, axis=(xaxisposition=:top,), figure=(size=(800, 470),))
fig
save("sales.png", fig); # hide

# ![按统一件数比较八家门店，底部大店的气泡明显更大](sales.png)
#en ![Bubble areas use a common sales scale. Larger stores dominate the lower rows.](../../../../generated/guide/glyphs/sales.png)
#
# 默认 `domain=(nothing, nothing)` 从有效观测取两端。这里固定下限 0，只估计上限。`Scale(f)` 对观测值和两个端点应用同一个函数 `f`，然后线性映射到 `range`。输出端点允许倒排。两个自动端点重合时取输出中点。
#en By default, `domain=(nothing, nothing)` infers both endpoints from valid observations. Here the lower bound is zero and only the upper bound is inferred. `Scale(f)` transforms observations and both endpoints with `f`, then interpolates linearly into `range`. Reverse the output endpoints to invert a mapping. Equal automatic endpoints map to the output midpoint.
#
# | `outside` | 输入越界时 |
# |:---|:---|
# | `:clamp` | 默认，映射到最近端点 |
# | `:extend` | 按变换后的斜率外推，可配合[截断色](styles.md) |
# | `:error` | 抛出 `DomainError` |
#en | `outside` | Out-of-domain behavior |
#en |:---|:---|
#en | `:clamp` | Default. Use the nearest endpoint |
#en | `:extend` | Extrapolate in transformed space, useful for [clip colors](styles.md) |
#en | `:error` | Throw a `DomainError` |
#
# 变换必须先能得到有限实数。即使选择截断，也要先处理负数的平方根、零的对数等无效输入。
#en Transforms must produce finite real numbers. Handle invalid inputs such as negative square roots or logarithms of zero before scaling, even when clamping.
#
# ## 按行、列或组准备尺度
#en ## Prepare scales per row, column or group
#
# 每家店各自确定上限。现在每行最大气泡的直径都占格子短边的 86%。适合找各店的销售高峰，跨行比较时要读作各自峰值的比例。
#en Let each store set its own upper bound. Each row’s largest diameter now spans 86% of the short side. Compare peak months within stores. Across stores, equal areas indicate equal fractions of their respective peaks.

within = Scale(sqrt; by=:row, domain=(0, nothing), range=(0, 0.86))
Makie.update!(p; encode=(size=:value => within, color=:teal))
fig
save("within.png", fig); # hide

# ![每家店单独归一化，较小门店的旺季变化也清晰可见](within.png)
#en ![Per-store normalization makes seasonal peaks visible in smaller stores.](../../../../generated/guide/glyphs/within.png)
#
# `by=:global` 使用全表。`:row`、`:col` 按原始行列号分组。`:rowgroup`、`:colgroup` 要求布局有对应分组，按组名合并统计。例如这里可用 `:rowgroup` 分别比较小店和枢纽店。也可用 `by=c -> c.rowdata.kind` 自定分组键。掩膜不会缩小统计范围。
#en `by=:global` uses the entire table. `:row` and `:col` group by original indices. `:rowgroup` and `:colgroup` require matching layout groups and pool equal group names. Here `:rowgroup` would compare stores within their format. A function such as `by=c -> c.rowdata.kind` supplies a custom key. Masks do not restrict statistics.
#
# ## 分类和分箱
#en ## Categories and bins
#
# 假设门店类型按 A、B、A 连续出现。两段 A 共用统计分组。只调间距不会改动分组或尺度。
#en Suppose store types form three runs A, B, A. Both A runs share a statistical group. Changing spacing alone leaves groups and scales intact.
#
# | 设置 | A、B、A 的含义 |
# |---|---|
# | `Scale(by=:rowgroup)` | 两个统计键 A 和 B |
# | `Levels` | 为两个类别各选一个输出 |
# | [`LevelGaps`](../axes/gaps.md) | 在三个连续块的两处边界决定距离 |
#en | Setting | Meaning for A, B, A |
#en |---|---|
#en | `Scale(by=:rowgroup)` | Two statistical keys A and B |
#en | `Levels` | Choose one output for each category |
#en | [`LevelGaps`](../axes/gaps.md) | Set distances at two boundaries between three runs |
#
# 用 `Levels` 把门店类型精确映射到形状，圆形是小店，菱形是枢纽店。`Bins` 按销量除以目标的比值着色。低于 90% 为橙色，90% 到不足 110% 为灰蓝色，达到 110% 为青色。
#en `Levels` maps exact categories to shapes. Circles indicate local stores and diamonds indicate hubs. `Bins` colors the ratio of sales to target. Orange is below 90%, blue-gray is 90% to below 110%, and teal starts at 110%.

shape = Levels("local" => :circle, "hub" => :diamond)
status = Bins([0.90, 1.10], [:darkorange, :lightslategray, :teal])
@assert status(0.90) == :lightslategray && status(1.10) == :teal
fig2, ax2, q = matrixplot(D; layout=L, glyph=Marker(:circle),
    encode=(marker=Source(c -> c.rowdata.kind) => shape, size=0.64cs,
            color=Source(c -> c.value / c.data.target) => status),
    gridvisible=true, axis=(xaxisposition=:top,), figure=(size=(800, 470),))
fig2
save("levels.png", fig2); # hide

# ![上四行为圆形，下四行为菱形，橙色和青色分别标记低于和高于目标区间的月份](levels.png)
#en ![Circles and diamonds distinguish store formats. Orange and teal flag sales outside the target band.](../../../../generated/guide/glyphs/levels.png)
#
# `Levels` 按定义顺序保存类别，类别必须唯一，未知类别会报错。`Bins` 的阈值必须是有限、严格递增的实数。`n` 个阈值需要 `n + 1` 个输出，恰好等于阈值时进入右边一档。
#en `Levels` preserves definition order, requires unique keys and rejects unknown categories. `Bins` requires finite, strictly increasing real thresholds. Supply `n + 1` outputs for `n` thresholds. A value equal to a threshold enters the bin on its right.
#
# ## 跨通道、跨图层共享输入域
#en ## Share domains across channels and layers
#
# 实心气泡代表实际销量，外圈代表目标。两层使用相同的直径换算，圆面超出圈时表示超额。颜色也用相同的件数范围，但采用线性变换。
#en Solid disks show sales and rings show targets. Both layers use the same diameter mapping. A disk extending beyond its ring means sales exceeded the target. Color uses the same input bounds with a linear transform.

diameter = Scale(sqrt; share=:units, domain=(0, nothing), range=(0, 0.84))
tint = Scale(; share=:units, domain=(0, nothing))
fig3, ax3, actual = matrixplot(D; layout=L, glyph=Bubble(),
    encode=(size=:value => diameter, color=:value => tint),
    legend=(values=0:250:max(maximum(sales), maximum(plan)), title="Units"),
    colormap=[:lightblue, :teal, :midnightblue], gridvisible=true,
    axis=(xaxisposition=:top,), figure=(size=(870, 480),))
target = matrixplot!(actual, plan; glyph=Bubble(),
    encode=(size=:value => diameter, color=:transparent,
            strokecolor=:darkorange, strokewidth=1.6))
@assert MatrixMakie.domain(actual.rules[].color.prepared) == MatrixMakie.domain(target.rules[].size.prepared) == (0, max(maximum(sales), maximum(plan))) # hide
fig3
save("shared.png", fig3); # hide

# ![蓝绿色实心气泡和橙色目标圈共用直径尺度，右侧颜色条表示实际销量](shared.png)
#en ![Solid blue-green disks and orange target rings share a diameter scale. Color shows actual sales.](../../../../generated/guide/glyphs/shared.png)
#
# 同一矩阵上下文中，`share=:units` 汇总各成员数据源的输入范围。这里上限为 `max(maximum(sales), maximum(plan))`。同名成员的 `by` 和 `domain` 声明必须一致，变换和 `range` 各自指定。分组函数要复用同一个函数对象。隐藏图层仍参与统计，删除图层后重新计算。
#en Within one matrix context, `share=:units` pools the input bounds of all participants. The upper bound here is `max(maximum(sales), maximum(plan))`. Members must declare identical `by` and `domain` settings. Each can choose its own transform and `range`. Reuse the same function object for custom grouping. Hidden layers still contribute and removal recomputes the domain.
#
# API 速查　[`Scale`](@ref) · [`Levels`](@ref) · [`Bins`](@ref) · [`Source`](@ref)
#en API reference　[`Scale`](@ref) · [`Levels`](@ref) · [`Bins`](@ref) · [`Source`](@ref)
