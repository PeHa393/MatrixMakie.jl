---
---



# 网格与坐标轴 {#网格与坐标轴}

用 8 个样本（S1–S8）在 10 个指标（F1–F10）上的偏差画一张气泡图。红色表示负值，蓝色表示正值，偏离零越远，气泡越大。点选下图，查看怎样叠层、分块、对齐边图或从图上找回原始数据。

每篇都能在[快速上手](../start/first_heatmap.md)的环境里独立运行，鼠标拾取另需 GLMakie 桌面窗口。
<div class="start-plots">
  <a href="./axes/layers.html"><img src="./axes/layers.png" alt="白星和菱形叠加在正负偏差较大的气泡上">建图与叠层</a>
  <a href="./axes/data.html"><img src="./axes/metadata.png" alt="加高的样本行和标有数值的气泡">矩阵与行列元数据</a>
  <a href="./axes/layout.html"><img src="./axes/layout.png" alt="按均值排序后的四个分块，S1 行加高，F10 列加宽">行列布局</a>
  <a href="./axes/grid.html"><img src="./axes/grid.png" alt="浅灰格线与四个深色块边框">坐标轴、刻度与网格</a>
  <a href="./axes/cells.html"><img src="./axes/cells.png" alt="S1 与 F10 交点的格心和右上角">单元格定位与反查</a>
  <a href="./axes/marginals.html"><img src="./axes/marginals.png" alt="列均值折线和逐行密度曲线与气泡图对齐">边缘坐标轴与外部图表</a>
  <a href="./axes/updates.html"><img src="./axes/resized.png" alt="调整阈值和行高后恢复全部八行的气泡图">更新、显隐与删除</a>
  <a href="./axes/picking.html"><img src="./axes/picking.png" alt="白星覆盖红色气泡，右侧有空格和块间隙">鼠标定位与图元拾取</a>
</div>


## 从一个格子开始 {#从一个格子开始}

用固定种子生成 `[-1, 1]` 内的随机数，保留两位小数。先算出每行和每列的均值，再把各自的升序排列交给 `MatrixLayout`。均值为负的行排在上方，均值为负的列排在左侧。两道间隙把图分成四块，`A` 本身保持原顺序。

```julia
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
```


`Bubble()` 的直径按绝对值的平方根缩放。等大的格子中，气泡面积与偏差的绝对值成正比。颜色始终按带符号的原值映射。左上角的 S5、F5 对应 `A[5, 5]`，可以在[单元格定位与反查](axes/cells.md)里继续追踪重排后的格子。
