# # 布局、网格与坐标轴
#en # Layout, grids and axes
#
# 用 8 个样本（S1–S8）在 10 个指标（F1–F10）上的偏差画一张气泡图。红色表示负值，蓝色表示正值，偏离零越远，气泡越大。点选下图，查看怎样叠层、分块、对齐边图或从图上找回原始数据。
#en Plot deviations for 8 samples (S1–S8) across 10 features (F1–F10). Red marks negative values and blue marks positive ones. Larger bubbles indicate greater deviations from zero. Choose a plot to explore layers, blocks, marginal plots or data lookup.
#
# 每篇都能在[快速上手](../start/first_heatmap.md)的环境里独立运行，鼠标拾取另需 GLMakie 桌面窗口。
#en Each page runs independently in the [getting started environment](../start/first_heatmap.md). Mouse picking also needs a GLMakie desktop window.
#
# ```@raw html
# <div class="start-plots">
#   <a href="./axes/layers.html"><img src="./axes/layers.png" alt="白星和菱形叠加在正负偏差较大的气泡上">建图与叠层</a>
#   <a href="./axes/data.html"><img src="./axes/metadata.png" alt="加高的样本行和标有数值的气泡">矩阵与行列元数据</a>
#   <a href="./axes/layout.html"><img src="./axes/layout.png" alt="按均值排序后的四个分块，S1 行加高，F10 列加宽">行列布局</a>
#   <a href="./axes/grid.html"><img src="./axes/grid.png" alt="浅灰格线与四个深色块边框">坐标轴、刻度与网格</a>
#   <a href="./axes/blocks.html"><img src="./axes/diagonal-blocks.png" alt="只框出两个对角块，保留跨组气泡">分块查询与条件式边框</a>
#   <a href="./axes/gaps.html"><img src="./axes/gap-levels.png" alt="按地区、校区和班级的首个变化设置六处间距">块间距与间隙区域</a>
#   <a href="./axes/cells.html"><img src="./axes/cells.png" alt="S1 与 F10 交点的格心和右上角">单元格定位与反查</a>
#   <a href="./axes/marginals.html"><img src="./axes/marginals.png" alt="列均值折线和逐行密度曲线与气泡图对齐">边缘坐标轴与外部图表</a>
#   <a href="./axes/updates.html"><img src="./axes/resized.png" alt="调整阈值和行高后恢复全部八行的气泡图">更新、显隐与删除</a>
#   <a href="./axes/picking.html"><img src="./axes/picking.png" alt="白星覆盖红色气泡，右侧有空格和块间隙">鼠标定位与图元拾取</a>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots">
#en   <a href="./axes/layers.html"><img src="../../../generated/guide/axes/layers.png" alt="Stars and diamonds mark large positive and negative deviations">Creating plots and adding layers</a>
#en   <a href="./axes/data.html"><img src="../../../generated/guide/axes/metadata.png" alt="A taller sample row and labeled bubbles">Matrices and row and column metadata</a>
#en   <a href="./axes/layout.html"><img src="../../../generated/guide/axes/layout.png" alt="Four blocks ordered by mean with a taller S1 and wider F10">Row and column layout</a>
#en   <a href="./axes/grid.html"><img src="../../../generated/guide/axes/grid.png" alt="Light cell borders and four dark block outlines">Axes, ticks and grids</a>
#en   <a href="./axes/blocks.html"><img src="../../../generated/guide/axes/diagonal-blocks.png" alt="Two diagonal outlines with cross-group bubbles still visible">Block queries and conditional outlines</a>
#en   <a href="./axes/gaps.html"><img src="../../../generated/guide/axes/gap-levels.png" alt="First changes of region, campus or team set six distances">Block spacing and gap regions</a>
#en   <a href="./axes/cells.html"><img src="../../../generated/guide/axes/cells.png" alt="Center and top right corner of the cell at S1 and F10">Cell positions and coordinate lookup</a>
#en   <a href="./axes/marginals.html"><img src="../../../generated/guide/axes/marginals.png" alt="Column means and row densities aligned with the bubbles">Marginal axes and external plots</a>
#en   <a href="./axes/updates.html"><img src="../../../generated/guide/axes/resized.png" alt="All eight rows restored with updated thresholds and row heights">Updates, visibility and removal</a>
#en   <a href="./axes/picking.html"><img src="../../../generated/guide/axes/picking.png" alt="A star on a red bubble, an empty cell and a gap">Mouse position and glyph picking</a>
#en </div>
#en ```
#
# ## 从一个格子开始
#en ## Start with one cell
#
# 用固定种子生成 `[-1, 1]` 内的随机数，保留两位小数。先算出每行和每列的均值，再把各自的升序排列交给 `MatrixLayout`。均值为负的行排在上方，均值为负的列排在左侧。行列各分两组，得到四块，再在组间留缝，`A` 本身保持原顺序。
#en Generate random values in `[-1, 1]` with a fixed seed and round to two decimal places. Give `MatrixLayout` the ascending order of the row and column means. Rows with negative means move to the top and columns with negative means to the left. Two groups per axis form four blocks. Add gaps between the groups, leaving `A` in its original order.

using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
r = mean.(eachrow(A))
s = mean.(eachcol(A))
D = MatrixData(A; rownames=string.("S", 1:8), colnames=string.("F", 1:10))
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=r .< 0, colgroups=s .< 0, rowgap=0.25, colgap=0.25)

fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    gridvisible=true, gridcolor=:gray85, gridwidth=1, figure=(size=(680, 550),))
c = cellat(p, cellcenter(p, 1, 1))
@assert (c.i, c.j, c.value) == (5, 5, -0.38)
fig
nothing # hide

# `Bubble()` 的直径按绝对值的平方根缩放。等大的格子中，气泡面积与偏差的绝对值成正比。颜色始终按带符号的原值映射。左上角的 S5、F5 对应 `A[5, 5]`，可以在[单元格定位与反查](axes/cells.md)里继续追踪重排后的格子。
#en `Bubble()` scales diameter with the square root of the absolute value, making area proportional to magnitude in equal-sized cells. Color always uses the signed value. The top left shows S5 and F5, or `A[5, 5]`. See [Cell positions and coordinate lookup](axes/cells.md) to trace a reordered entry.
