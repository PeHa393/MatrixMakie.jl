---
---



# 布局与对齐 {#布局与对齐}

在[汽车相关矩阵](correlation.md)里，每加仑行驶里程 `mpg` 与车重 `wt` 的相关系数是 **−0.87**。把这两项加宽、挪到同一个块，再按聚类树重新排列，怎样让旁边的色带、柱子和树枝一直对准它们？

三篇都用同一份 11 × 11 矩阵。点击成图进入相应步骤。每篇都能在[快速上手](../start/first_heatmap.md)的环境里独立运行，篇内的代码块请从上到下依次执行。
<div class="start-plots glyph-plots">
  <a href="./layout/blocks.html"><img src="./layout/within.png" alt="非等宽热图分成九块，只有同组且强相关的指标对标了数值">非等宽矩阵、分块间隙与区域筛选</a>
  <a href="./layout/annotations.html"><img src="./layout/strips.png" alt="两层色带在列上方和行左侧标出类别和变量类型">为行列添加分类色带</a>
  <a href="./layout/annotations.html#比较平均强度与强相关项数"><img src="./layout/annotations.png" alt="上方柱高表示平均绝对相关系数，右侧横柱表示强相关项数">用边缘柱状图比较均值和计数</a>
  <a href="./layout/trees.html"><img src="./layout/trees.png" alt="上方和左侧的聚类树叶子对准非等宽热图的列中心和行中心">矩阵与外部聚类树对齐</a>
</div>


## 先沿着一行读数 {#先沿着一行读数}

用 `R[1:1, :]` 保留矩阵的两个维度，只看 `mpg` 与各项的关系。原表第六列是 `wt`。除了对角线上的 1，这一行绝对值最大的系数就在这里。

```julia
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
```



![mpg 的十一项相关系数按原表顺序排列，第六格 wt 为深红色，标着负 0.87](mpg.png)


后面回到完整矩阵。沿着 `mpg` 行找 `wt` 列，原表位置始终是 `(1, 6)`，显示位置却会变化。

| 排列方式  | `mpg` 行 | `wt` 列 | 看哪里                 |
|:----- | -------:| ------:|:------------------- |
| 原表顺序  |       1 |      6 | 两条加宽的行列相交处          |
| 按用途分块 |       9 |     10 | 右下块的红色格子            |
| 按聚类叶序 |       8 |      7 | 中间块的下三角，上三角的对称格标出数值 |


从[调整行高和列宽](layout/blocks.md)开始。换用自己的数据时，把名称、类别和权重都按原表顺序保存，显示顺序交给 `MatrixLayout`。
