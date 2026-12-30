# # 快速上手
#en # Getting started
#
# 同一份季度订单数据，可以用色块看分布，也可以用气泡比较大小、用星号标出高值。第一次使用 MatrixMakie，先从热图开始。两篇教程都包含完整的数据和代码，可以单独运行。
#en Explore the same quarterly orders in two ways. Use a heatmap to see the distribution or compare bubble areas and mark high counts with asterisks. New to MatrixMakie? Start with the heatmap. Each tutorial includes its own data and runs independently.
#
# ```@raw html
# <div class="start-plots">
#   <a href="./start/first_heatmap.html"><img src="./start/heatmap.png" alt="第一行中间的色块为深紫色，右侧的色块为亮黄色">安装与第一张热图</a>
#   <a href="./bubbles.html"><img src="./bubbles.png" alt="North 的 Q2 留空，Q3 的大气泡中有白色星号">从计数到气泡图</a>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots">
#en   <a href="./start/first_heatmap.html"><img src="../../generated/start/heatmap.png" alt="The top middle tile is dark purple and the top right tile is bright yellow">Installation and your first heatmap</a>
#en   <a href="./bubbles.html"><img src="../../generated/bubbles.png" alt="North has an empty cell in Q2 and a large bubble with a white asterisk in Q3">From counts to bubbles</a>
#en </div>
#en ```
#
# 两张图的行都代表地区，列都代表季度。看第一行第二列，北区第二季度的订单数是 **0**。热图用深紫色表示它，气泡图则跳过零值。在第二篇中，把这个数改成 **5**，空格里就会同时出现一个圆和一个星号。
#en Rows represent regions and columns represent quarters. Look at the middle cell in the top row. North had **0** orders in Q2. The heatmap shows a dark purple tile, while the bubble chart skips zero counts. In the second tutorial, change the count to **5** and both a bubble and an asterisk appear.
#
# ## 最简热图
#en ## A minimal heatmap
#
# 已经装好 CairoMakie 和 MatrixMakie 的话，可以直接运行下面的代码，也可以把 `A` 换成自己的数值矩阵。
#en If CairoMakie and MatrixMakie are installed, run this example as written or replace `A` with your own numeric matrix.

using CairoMakie, MatrixMakie

A = [2 0 6
     1 4 3]
fig, ax, p = matrixplot(A)
fig
nothing # hide

# 想在热图右侧显示颜色条，把上面的 `matrixplot(A)` 改成 `matrixplot(A; legend=Makie.automatic)` 即可。[第一篇](start/first_heatmap.md)还会用 `legend` 指定刻度和标题。
#en To show a colorbar on the right, change `matrixplot(A)` to `matrixplot(A; legend=Makie.automatic)`. The [heatmap tutorial](start/first_heatmap.md) also shows how to set the ticks and title with `legend`.
#
# 如果已有 Makie 坐标轴 `ax`，可以像[第二篇](bubbles.md)那样用 `matrixplot!` 在上面绘制，再用 `matrixlegend(fig[1, 2], p)` 给图层 `p` 添加颜色条。
#en If you already have a Makie axis `ax`, follow the [bubble tutorial](bubbles.md) to draw on it with `matrixplot!`, then add a colorbar for layer `p` with `matrixlegend(fig[1, 2], p)`.
