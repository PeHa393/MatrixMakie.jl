# # 自定义掩膜规则
#en # Define custom masking rules
#
# 浊度与叶绿素 a 的两条弧都向左，指针却向右。其余 27 对指标里，还有哪些也出现了方向反转？把反转的格子涂成浅黄色，保留相邻表盘供比较。
#en Both arcs for Turb and Chl a go left while the needle points right. Which of the other 27 pairs also reverse direction? Highlight reversals in pale yellow and keep neighboring dials visible for comparison.
#
# ## 把筛选条件放在底色层
#en ## Apply the filter to a background layer
#
# 本页可独立运行。`lake_water.jl` 提供[模拟记录](../custom.md)，`lake_dials.jl` 提供[双弧图元](glyphs.md)、底图和[图例排版函数](legends.md)。`value` 表示合并相关，`dry`、`wet` 分别表示枯水期和丰水期相关，`nd`、`nw` 是两期的配对次数。
#en Run this page on its own. Load `lake_water.jl` for the [simulated records](../custom.md) and `lake_dials.jl` for the [double arc](glyphs.md), base layers and [legend layout](legends.md). Here `value` is the pooled correlation, `dry` and `wet` are seasonal correlations, and `nd` and `nw` count paired observations in the two seasons.

using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "lake_water.jl"))
include(pkgdir(MatrixMakie, "examples", "lake_dials.jl"))
labels, data = lake_water()
D = MatrixData(data; rownames=labels, colnames=labels)
sweep = Scale(domain=(-1, 1), range=(-π/2, π/2), outside=:error)
rules = (outer=Source(:dry) => sweep, inner=:wet => sweep, needle=:value => sweep)
fig, ax, base = lake_frame(D; size=(940, 690));

# 先看符号。两个数相乘小于零，说明它们异号。要求两期各自与合并值异号，恰好为零时不算反转。`Upper` 去掉对角线和对称的重复项。
#en Start with signs. Two numbers have opposite signs if their product is negative. Require each seasonal value to have the opposite sign to the pooled one. An exact zero does not qualify. `Upper` excludes the diagonal and the duplicate half.

function reversal(c)
    return (c.data.dry * c.value < 0) & (c.data.wet * c.value < 0)
end

opposite = Upper & Where(reversal)
highlight = matrixplot!(base; glyph=Tile(), mask=opposite, encode=(color="#FFF0BD",))
dials = matrixplot!(base; glyph=season_dial!, mask=Upper, encode=rules)
indices = [(1, 2), (3, 4), (1, 8)]
pairlabels = [labels[i] * " × " * labels[j] for (i, j) in indices]
realpairs = GlyphLegend(; cells=indices, index=:original, labels=pairlabels)
matrixlegend(fig[1, 2], dials, realpairs; layout=lake_key!, size=(220, 600), cellsize=150)
ax.title = "Yellow cells   /   Both seasonal signs reverse"
fig
save("signs.png", fig); # hide

# ![只按方向筛选，上三角有十三个浅黄色格子，其中一些弧端几乎落在零刻度上](signs.png)
#en ![Thirteen cells above the diagonal are yellow. Some arc tips nearly coincide with zero.](../../../../generated/cases/custom/signs.png)
#
# 创建顺序很重要。`highlight` 先画色块，`dials` 再画表盘。两层共用数据和布局，各有自己的 `mask`。更新色块层时，上三角的 28 个表盘、下三角的数值和右侧图例都留在原位。
#en Creation order matters. `highlight` draws tiles first, then `dials` draws the dials. The two layers share data and layout but each has its own `mask`. Updating the tiles leaves all 28 dials, the numbers below the diagonal and the key in place.
#
# ## 依次检查强度和配对次数
#en ## Check magnitude and sample counts
#
# 找总氮与电导率（TN × EC）。两期的相关系数都超过 +0.8，合并后却只有约 −0.03。微小的负值也通过了符号检查。这里要求三个相关系数的绝对值都至少为 0.35，再要求**每一期**都有足够的配对观测。
#en Find TN and EC. Both seasonal correlations exceed +0.8, but the pooled value is only about −0.03. Even that small negative value passes the sign check. Require all three absolute correlations to reach 0.35, then check the number of pairs in **each** season.

strong(c) = min(abs(c.data.dry), abs(c.data.wet), abs(c.value)) >= 0.35
enough(c, n) = min(c.data.nd, c.data.nw) >= n
selected_pairs(n) = opposite & Where(strong) & Where(c -> enough(c, n))

Makie.update!(highlight; mask=selected_pairs(20))
ax.title = "Sign reversals   /   All |r| ≥ 0.35,  n ≥ 20 per season"
fig
save("reversals.png", fig); # hide

# ![每期至少二十次配对观测时，浅黄色标出 Turb 与 Chl a、Turb 与 EC、Chl a 与 DO、Chl a 与 SD、EC 与 SD 五对指标](reversals.png)
#en ![At least twenty pairs per season leave five highlighted cells. They are Turb with Chl a, Turb with EC, Chl a with DO, Chl a with SD, and EC with SD.](../../../../generated/cases/custom/reversals.png)
#
# 可以直接对照原始读数核对数量。下面按显示位置取上三角的 28 个单元格，用同一批谓词分别计数。`cellat` 查的是格子，即使色块被筛掉，也能读到数据。
#en Check the counts against the original readings. Query all 28 upper-triangle cells in display order and count them with the same predicates. `cellat` still returns the cell data when its highlight is absent.

cells = [cellat(base, cellcenter(base, i, j))
         for j in eachindex(labels) for i in 1:(j - 1)]
hits(n) = count(c -> reversal(c) && strong(c) && enough(c, n), cells)
@assert length(cells) == 28 && count(reversal, cells) == 13
@assert count(c -> reversal(c) && strong(c), cells) == 6
@assert hits(20) == 5

# 只检查方向时有 13 对，加上强度条件剩 6 对。总磷与电导率（TP × EC）在两期分别只有 15 和 13 次配对观测，因而被 20 次的门槛排除。这些阈值仅供演示筛选，不能据此判定统计显著性。
#en Thirteen pairs reverse sign and six also meet the magnitude threshold. TP and EC have only 15 and 13 paired observations, so the cutoff of 20 excludes them. These illustrative cutoffs do not establish statistical significance.
#
# ## 把每期的下限提高到 30
#en ## Raise the minimum to 30 per season
#
# 调用 `selected_pairs(30)` 构造带有新下限的掩膜，再交给 `Makie.update!`。比较第一行第二列和第七行第八列，看看哪个背景保留下来。
#en Call `selected_pairs(30)` to build a mask with the new minimum and pass it to `Makie.update!`. Compare row 1, column 2 with row 7, column 8 to see which highlight remains.

Makie.update!(highlight; mask=selected_pairs(30))
ax.title = "Sign reversals   /   All |r| ≥ 0.35,  n ≥ 30 per season"
turb = cellat(highlight, cellcenter(base, 1, 2))
ec = cellat(highlight, cellcenter(base, 7, 8))
@assert (turb.data.nd, turb.data.nw) == (44, 46)
@assert (ec.data.nd, ec.data.nw) == (22, 21)
@assert enough(turb, 30) && !enough(ec, 30) && hits(30) == 3
fig
save("stricter.png", fig); # hide
#md deletematrix!(base); # hide

# ![提高到每期三十次后只剩三个浅黄色格子，浊度与叶绿素 a 仍高亮，涉及电导率的两格恢复白底](stricter.png)
#en ![Three highlights remain at thirty pairs per season. Turb with Chl a stays yellow while the two EC cells return to white.](../../../../generated/cases/custom/stricter.png)
#
# 电导率与透明度（EC × SD）合计有 43 次，但每期都不到 30 次。回到[最初的热图](../custom.md)，浊度与叶绿素 a 的 **+0.60** 仍然成立。现在还能读出枯水期的 **−0.75** 和丰水期的 **−0.77**，并确认两个时期分别有 44 和 46 次配对观测。
#en EC and SD have 43 pairs in total, yet neither season reaches 30. The **+0.60** for Turb and Chl a in the [original heatmap](../custom.md) still describes the pooled data. The dial also shows **−0.75** in the dry season and **−0.77** in the wet season, based on 44 and 46 pairs respectively.
#
# API 速查　[`Upper`](@ref) · [`Where`](@ref) · [`Tile`](@ref) · [`matrixplot!`](@ref) · [`cellat`](@ref)
#en API reference　[`Upper`](@ref) · [`Where`](@ref) · [`Tile`](@ref) · [`matrixplot!`](@ref) · [`cellat`](@ref)
