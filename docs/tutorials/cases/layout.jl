# # 布局与对齐
#en # Layout and alignment
#
# 在[汽车相关矩阵](correlation.md)里，每加仑行驶里程 `mpg` 与车重 `wt` 的相关系数是 **−0.87**。把这两项加宽、挪到同一个块，再按聚类树重新排列，怎样让旁边的色带、柱子和树枝一直对准它们？
#en In the [vehicle correlation matrix](correlation.md), miles per gallon (`mpg`) and weight (`wt`) have a correlation of **−0.87**. How can the strips, bars and tree branches stay aligned as we widen these two variables, group them together and then reorder them by a dendrogram?
#
# 三篇都用同一份 11 × 11 矩阵。点击成图进入相应步骤。每篇都能在[快速上手](../start/first_heatmap.md)的环境里独立运行，篇内的代码块请从上到下依次执行。
#en All three examples use the same 11 × 11 matrix. Select a plot to jump to a step. Each page runs independently in the [getting started environment](../start/first_heatmap.md). Run the blocks on each page from top to bottom.
#
# ```@raw html
# <div class="start-plots glyph-plots">
#   <a href="./layout/blocks.html"><img src="./layout/within.png" alt="非等宽热图分成九块，只有同组且强相关的指标对标了数值">非等宽矩阵、分块间隙与区域筛选</a>
#   <a href="./layout/annotations.html"><img src="./layout/strips.png" alt="两层色带在列上方和行左侧标出类别和变量类型">为行列添加分类色带</a>
#   <a href="./layout/annotations.html#比较平均强度与强相关项数"><img src="./layout/annotations.png" alt="上方柱高表示平均绝对相关系数，右侧横柱表示强相关项数">用边缘柱状图比较均值和计数</a>
#   <a href="./layout/trees.html"><img src="./layout/trees.png" alt="上方和左侧的聚类树叶子对准非等宽热图的列中心和行中心">矩阵与外部聚类树对齐</a>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots glyph-plots">
#en   <a href="./layout/blocks.html"><img src="../../../generated/cases/layout/within.png" alt="Nine blocks of unequal cells with labels on strong pairs within each family">Unequal cell sizes, block gaps and region masks</a>
#en   <a href="./layout/annotations.html"><img src="../../../generated/cases/layout/strips.png" alt="Two strips above and to the left encode family and variable type">Add categorical strips to both axes</a>
#en   <a href="./layout/annotations.html#Compare-means-above-and-count-strong-pairs-on-the-right"><img src="../../../generated/cases/layout/annotations.png" alt="Bars above show mean absolute correlations and bars on the right count strong pairs">Compare means and counts in the margins</a>
#en   <a href="./layout/trees.html"><img src="../../../generated/cases/layout/trees.png" alt="Trees above and to the left align with cells of unequal sizes">Aligning matrices with external dendrograms</a>
#en </div>
#en ```
#
# ## 先沿着一行读数
#en ## Start with a single row
#
# 用 `R[1:1, :]` 保留矩阵的两个维度，只看 `mpg` 与各项的关系。原表第六列是 `wt`。除了对角线上的 1，这一行绝对值最大的系数就在这里。
#en Use `R[1:1, :]` to keep both matrix dimensions while looking at the correlations of `mpg` alone. The sixth column, `wt`, has the strongest correlation in this row apart from the diagonal 1.

using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
D = MatrixData(R[1:1, :]; rownames=labels[1:1], colnames=labels)
fig, ax, heat = matrixplot(D; encode=(color=:value => Scale(domain=(-1, 1)),),
    colormap=:RdBu, gridvisible=true, gridcolor=:white, gridwidth=1,
    axis=(xaxisposition=:top, xticksvisible=false, yticksvisible=false),
    figure=(size=(810, 110),))
hidespines!(ax)
matrixplot!(heat; glyph=NumberGlyph(),
    encode=(text=c -> @sprintf("%.2f", c.value), fontsize=16,
            color=c -> abs(c.value) >= 0.65 ? :white : :black))
fig
save("mpg.png", fig); # hide
@assert cellat(heat, cellcenter(heat, 1, 6)).value == -0.87 # hide

# ![mpg 的十一项相关系数按原表顺序排列，第六格 wt 为深红色，标着负 0.87](mpg.png)
#en ![Eleven correlations for mpg in original order. The sixth cell, wt, is dark red and labeled −0.87.](../../../generated/cases/mpg.png)
#
# 后面回到完整矩阵。沿着 `mpg` 行找 `wt` 列，原表位置始终是 `(1, 6)`，显示位置却会变化。
#en Return to the full matrix for the examples. Follow the `mpg` row to the `wt` column. Its original indices stay at `(1, 6)` while the display position changes.
#
# | 排列方式 | `mpg` 行 | `wt` 列 | 看哪里 |
# |:---|---:|---:|:---|
# | 原表顺序 | 1 | 6 | 两条加宽的行列相交处 |
# | 按用途分块 | 9 | 10 | 右下块的红色格子 |
# | 按聚类叶序 | 8 | 7 | 中间块的下三角，上三角的对称格标出数值 |
#en | Order | `mpg` row | `wt` column | Where to look |
#en |:---|---:|---:|:---|
#en | Original | 1 | 6 | Intersection of the enlarged row and column |
#en | By family | 9 | 10 | Red cell in the bottom right block |
#en | By leaf order | 8 | 7 | Lower half of the middle block, with a label on its mirror above the diagonal |
#
# 从[调整行高和列宽](layout/blocks.md)开始。换用自己的数据时，把名称、类别和权重都按原表顺序保存，显示顺序交给 `MatrixLayout`。
#en Start by [adjusting row heights and column widths](layout/blocks.md). For your own data, store names, families and weights in original order and let `MatrixLayout` control display order.
