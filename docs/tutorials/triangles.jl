# # 上三角气泡、下三角数值与对角线标签
#en # Bubbles above the diagonal, values below and labels on the diagonal
#
# 车重和燃油经济性的相关性有多强？先在上三角找 `mpg` 行、`wt` 列的气泡，再到下三角交换行列读系数。最后把重复的 11 个 `1.00` 换成变量名，沿对角线就能找到这两个格子。
#en How strongly is vehicle weight associated with fuel economy? Find the bubble in row `mpg`, column `wt`, then swap the row and column to read the coefficient. Finish by replacing the eleven copies of `1.00` on the diagonal with variable names.
#
# ## 让两轴按同一顺序排列
#en ## Put both axes in the same order
#
# 从包内示例读取[汽车指标](cases/correlation.md)的名称和相关矩阵。原表以 `mpg` 开头。为了把变速器相关的指标放到一起，先排 `gear`、`am` 和 `drat`。只把排列交给 `MatrixLayout`，保留 `R` 的原始顺序。
#en Load the [vehicle variables](cases/correlation.md) and their correlation matrix from the package examples. The table starts with `mpg`. Group the drivetrain variables `gear`, `am` and `drat` at the front by passing the permutation to `MatrixLayout`. This leaves `R` in its original order.

using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
D = MatrixData(R; rownames=labels, colnames=labels)
order = [10, 9, 5, 1, 8, 7, 6, 3, 2, 4, 11]
L = MatrixLayout(D; rowperm=order, colperm=order)
@assert labels[order[[4, 7]]] == ["mpg", "wt"]

# `Upper`、`Lower`、`Diag` 比较的是**显示位置**。两轴使用同一个排列，才能保证每个变量仍和自己在对角线上相遇。换用自己的数据时，可以先用 `order = 1:length(labels)` 保留原顺序。
#en `Upper`, `Lower` and `Diag` compare **display positions**. Using the same permutation on both axes keeps every variable paired with itself on the diagonal. For your own data, start with `order = 1:length(labels)` to preserve the original order.
#
# ## 上三角用气泡比较强弱
#en ## Compare magnitudes with bubbles above the diagonal
#
# `Upper` 选中显示行号小于列号的 55 格。气泡的 `size` 表示直径。用绝对值的平方根控制直径，等宽等高的格子里，面积就与 `abs(r)` 成正比。颜色读取带符号的原值，固定色域为 −1 到 1，零落在色板中央。
#en `Upper` selects the 55 cells whose display row precedes their column. A bubble’s `size` is its diameter. Taking the square root of the magnitude makes area proportional to `abs(r)` in equal cells. Color uses the signed coefficient on a fixed scale from −1 to 1, with zero at its midpoint.

diameter = Source(:value, abs) => Scale(sqrt; domain=(0, 1), range=(0, 0.90))
tint = :value => Scale(domain=(-1, 1))
fig, ax, bubbles = matrixplot(D; layout=L, glyph=Bubble(), mask=Upper,
    encode=(size=diameter, color=tint), colormap=:RdBu,
    gridvisible=true, gridcolor=:gray85, gridwidth=1,
    axis=(aspect=DataAspect(), xaxisposition=:top, xticksvisible=false, yticksvisible=false),
    figure=(size=(770, 680), figure_padding=22))
hidespines!(ax)
matrixlegend(fig[1, 2], bubbles; channel=:color, title="r", values=-1:0.25:1)
fig
save("upper.png", fig); # hide
@assert length(bubbles.index_map[]) == 55 # hide

# ![上三角的 55 个气泡中，mpg 与 wt 对应大红圆，gear 与 am 对应大蓝圆](upper.png)
#en ![Among the 55 upper bubbles, mpg and wt have a large red disk while gear and am have a large blue one.](../../generated/upper.png)
#
# 第 4 行第 7 列的大红圆表示负相关。第一行第二列的蓝圆表示 `gear` 和 `am` 正相关。右侧颜色条来自气泡层，刻度标的是原始相关系数。
#en The large red disk in row 4, column 7 indicates a negative correlation. The blue disk in row 1, column 2 shows that `gear` and `am` are positively correlated. The colorbar uses the bubble layer’s mapping and labels ticks in units of the original coefficient.
#
# ## 下三角写出两位小数
#en ## Print two decimal places below the diagonal
#
# 把气泡层传给 `matrixplot!`，新层沿用它的数据和布局。用 `Lower` 选中另外 55 格。`@sprintf` 保留末尾的零，深红和深蓝的文字在白底上也能看清接近零的系数。
#en Pass the bubble layer to `matrixplot!` to reuse its data and layout. Select the other 55 cells with `Lower`. The format string keeps trailing zeros. Dark red and dark blue text keep even small coefficients legible against white.

numbers = matrixplot!(bubbles; glyph=NumberGlyph(), mask=Lower,
    encode=(text=c -> @sprintf("%.2f", c.value), fontsize=16,
            color=c -> c.value < 0 ? :firebrick4 : :midnightblue))
a = cellat(bubbles, cellcenter(bubbles, 4, 7))
b = cellat(numbers, cellcenter(numbers, 7, 4))
@assert a.value == b.value == R[1, 6] == -0.87
fig
save("coefficients.png", fig); # hide
@assert length(numbers.index_map[]) == 55 # hide

# ![上三角气泡和下三角数字隔着空白对角线相互对应，wt 行 mpg 列为负 0.87](coefficients.png)
#en ![Bubbles and numbers mirror each other across the empty diagonal. Row wt, column mpg reads −0.87.](../../generated/coefficients.png)
#
# ## 对角线放变量名
#en ## Label the diagonal
#
# 用 `Diag` 选择剩下的 11 格。`c.rowname` 取当前行的标签，重排后仍和数据对应。变量名已经在图内，可以隐藏轴上的两套重复标签。
#en Select the remaining 11 cells with `Diag`. The row label `c.rowname` follows its data through reordering. With the names inside the plot, hide the duplicate labels on the two axes.

names_layer = matrixplot!(bubbles; glyph=NumberGlyph(), mask=Diag,
    encode=(text=c -> c.rowname, color=:teal, fontsize=19))
hidedecorations!(ax)
fig
save("triangles.png", fig); # hide
@assert length(names_layer.index_map[]) == length(labels) # hide

# ![青色变量名沿对角线排列，mpg 和 wt 所在两行两列的交点分别是红色气泡和负 0.87](triangles.png)
#en ![Teal variable names run down the diagonal. The mpg and wt rows and columns meet at a red bubble and the number −0.87.](../../generated/triangles.png)
#
# 从 `mpg` 向右、从 `wt` 向上，两条路径交在红圆上。把方向换成向下和向左，就读到 **−0.87**。如果希望在同一格里完成这两步，接着看[阶梯网格上的气泡叠字与相关椭圆](cases/correlation/staircase.md)。
#en Move right from `mpg` and up from `wt` to find the red bubble. Move down from `mpg` and left from `wt` to read **−0.87**. To read both in one cell, continue to [labeled bubbles and correlation ellipses](cases/correlation/staircase.md).
#
# API 速查　[`MatrixLayout`](@ref) · [`matrixplot`](@ref) · [`matrixplot!`](@ref) · [`Upper`](@ref) · [`Lower`](@ref) · [`Diag`](@ref) · [`Bubble`](@ref) · [`NumberGlyph`](@ref)
#en API reference　[`MatrixLayout`](@ref) · [`matrixplot`](@ref) · [`matrixplot!`](@ref) · [`Upper`](@ref) · [`Lower`](@ref) · [`Diag`](@ref) · [`Bubble`](@ref) · [`NumberGlyph`](@ref)
