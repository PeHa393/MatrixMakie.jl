---
---



# 上三角气泡、下三角数值与对角线标签 {#上三角气泡、下三角数值与对角线标签}

车重和燃油经济性的相关性有多强？先在上三角找 `mpg` 行、`wt` 列的气泡，再到下三角交换行列读系数。最后把重复的 11 个 `1.00` 换成变量名，沿对角线就能找到这两个格子。

## 让两轴按同一顺序排列 {#让两轴按同一顺序排列}

从包内示例读取[汽车指标](cases/correlation.md)的名称和相关矩阵。原表以 `mpg` 开头。为了把变速器相关的指标放到一起，先排 `gear`、`am` 和 `drat`。只把排列交给 `MatrixLayout`，保留 `R` 的原始顺序。

```julia
using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
D = MatrixData(R; rownames=labels, colnames=labels)
order = [10, 9, 5, 1, 8, 7, 6, 3, 2, 4, 11]
L = MatrixLayout(D; rowperm=order, colperm=order)
@assert labels[order[[4, 7]]] == ["mpg", "wt"]
```


`Upper`、`Lower`、`Diag` 比较的是**显示位置**。两轴使用同一个排列，才能保证每个变量仍和自己在对角线上相遇。换用自己的数据时，可以先用 `order = 1:length(labels)` 保留原顺序。

## 上三角用气泡比较强弱 {#上三角用气泡比较强弱}

`Upper` 选中显示行号小于列号的 55 格。气泡的 `size` 表示直径。用绝对值的平方根控制直径，等宽等高的格子里，面积就与 `abs(r)` 成正比。颜色读取带符号的原值，固定色域为 −1 到 1，零落在色板中央。

```julia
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
```



![上三角的 55 个气泡中，mpg 与 wt 对应大红圆，gear 与 am 对应大蓝圆](upper.png)


第 4 行第 7 列的大红圆表示负相关。第一行第二列的蓝圆表示 `gear` 和 `am` 正相关。右侧颜色条来自气泡层，刻度标的是原始相关系数。

## 下三角写出两位小数 {#下三角写出两位小数}

把气泡层传给 `matrixplot!`，新层沿用它的数据和布局。用 `Lower` 选中另外 55 格。`@sprintf` 保留末尾的零，深红和深蓝的文字在白底上也能看清接近零的系数。

```julia
numbers = matrixplot!(bubbles; glyph=NumberGlyph(), mask=Lower,
    encode=(text=c -> @sprintf("%.2f", c.value), fontsize=16,
            color=c -> c.value < 0 ? :firebrick4 : :midnightblue))
a = cellat(bubbles, cellcenter(bubbles, 4, 7))
b = cellat(numbers, cellcenter(numbers, 7, 4))
@assert a.value == b.value == R[1, 6] == -0.87
fig
```



![上三角气泡和下三角数字隔着空白对角线相互对应，wt 行 mpg 列为负 0.87](coefficients.png)


## 对角线放变量名 {#对角线放变量名}

用 `Diag` 选择剩下的 11 格。`c.rowname` 取当前行的标签，重排后仍和数据对应。变量名已经在图内，可以隐藏轴上的两套重复标签。

```julia
names_layer = matrixplot!(bubbles; glyph=NumberGlyph(), mask=Diag,
    encode=(text=c -> c.rowname, color=:teal, fontsize=19))
hidedecorations!(ax)
fig
```



![青色变量名沿对角线排列，mpg 和 wt 所在两行两列的交点分别是红色气泡和负 0.87](triangles.png)


从 `mpg` 向右、从 `wt` 向上，两条路径交在红圆上。把方向换成向下和向左，就读到 **−0.87**。如果希望在同一格里完成这两步，接着看[阶梯网格上的气泡叠字与相关椭圆](cases/correlation/staircase.md)。

API 速查　[`MatrixLayout`](/api#MatrixMakie.MatrixLayout) · [`matrixplot`](/api#MatrixMakie.matrixplot) · [`matrixplot!`](/api#MatrixMakie.matrixplot!) · [`Upper`](/api#MatrixMakie.Upper) · [`Lower`](/api#MatrixMakie.Lower) · [`Diag`](/api#MatrixMakie.Diag) · [`Bubble`](/api#MatrixMakie.Bubble) · [`NumberGlyph`](/api#MatrixMakie.NumberGlyph)
