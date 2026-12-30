---
---



# 相关强度标记与独立 p 值分档 {#相关强度标记与独立-p-值分档}

[阶梯图](staircase.md)用相关系数的绝对值决定哪些气泡留下。这次保留所有变量对，用上三角的三角形表示方向和强度，给达到指定强度的格子加圈。下三角留给另一张表的 p 值，星号只读这张表。

## 按原始变量顺序对齐两张表 {#按原始变量顺序对齐两张表}

继续用汽车指标的相关矩阵 `R`。下面的 `P` 是**模拟的检验结果**，用来演示制图。实际使用时，传入统计分析得到的 p 值，按 `labels` 的原始顺序排列两轴。MatrixMakie 负责绘制，不会从 `R` 推算 p 值或进行多重比较校正。

```julia
using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
P = [
       NaN 0.0002 0.0001 0.0008  0.004 0.0002   0.03  0.006  0.012  0.022  0.015
    0.0002    NaN 0.0001 0.0002  0.003 0.0005  0.009 0.0002  0.024  0.029  0.016
    0.0001 0.0001    NaN 0.0004  0.001 0.0001  0.041  0.002  0.009  0.011   0.05
    0.0008 0.0002 0.0004    NaN  0.034  0.006  0.002  0.004   0.21   0.51 0.0007
     0.004  0.003  0.001  0.034    NaN 0.0009   0.62  0.048  0.002   0.01   0.66
    0.0002 0.0005 0.0001  0.006 0.0009    NaN   0.39  0.014  0.005  0.009  0.035
      0.03  0.009  0.041  0.002   0.62   0.39    NaN 0.0006   0.22   0.32  0.004
     0.006 0.0002  0.002  0.004  0.048  0.014 0.0006    NaN   0.42   0.33  0.009
     0.012  0.024  0.009   0.21  0.002  0.005   0.22   0.42    NaN  0.002   0.81
     0.022  0.029  0.011   0.51   0.01  0.009   0.32   0.33  0.002    NaN   0.18
     0.015  0.016   0.05 0.0007   0.66  0.035  0.004  0.009   0.81   0.18    NaN
]
@assert size(P) == size(R) && isequal(P, transpose(P))
D = MatrixData((value=R, p=P); rownames=labels, colnames=labels)
order = [10, 9, 5, 1, 8, 7, 6, 3, 2, 4, 11]
L = MatrixLayout(D; rowperm=order, colperm=order);
```


`P` 的对角线用 `NaN` 占位，这些格子只显示变量名。把 `R` 和 `P` 放进同一个 `MatrixData` 后，`c.value` 读取相关系数，`c.data.p` 读取同一对变量的 p 值。两张表只需重排一次。

## 上三角用形状和大小分档 {#上三角用形状和大小分档}

`sign` 把系数变成 −1、0 或 1，`Levels` 再选向下三角、圆或向上三角。`abs` 把正负相关放到同一把尺上，`Bins` 按 0.70 和 0.80 划分三档。两个图例分别解释方向和大小。

```julia
direction = Levels(-1 => :dtriangle, 0 => :circle, 1 => :utriangle)
strength = Bins([0.70, 0.80], [0.32, 0.53, 0.73])
fig, ax, marks = matrixplot(D; layout=L, glyph=Marker(:circle), mask=Upper,
    encode=(marker=Source(:value, sign) => direction,
            size=Source(:value, abs) => strength),
    style=(glyph=(color=:steelblue4, size=0.64),),
    gridvisible=true, gridcolor=:gray85, gridwidth=1,
    axis=(aspect=DataAspect(),), figure=(size=(870, 680), figure_padding=24))
hidedecorations!(ax)
hidespines!(ax)
matrixplot!(marks; glyph=NumberGlyph(), mask=Diag,
    encode=(text=c -> c.rowname, color=:teal, fontsize=18))

legends = GridLayout(fig[1, 2]; tellheight=false)
matrixlegend(legends[1, 1], marks; channel=:marker, title="Sign", cellsize=40,
    labels=["Negative", "Zero", "Positive"])
matrixlegend(legends[2, 1], marks; channel=:size, title="Strength", cellsize=40,
    labels=["|r| < 0.70", "0.70 ≤ |r| < 0.80", "|r| ≥ 0.80"])
@assert strength(0.70) == 0.53 && strength(0.80) == 0.73
fig
```



![上三角用三角形朝向区分正负，用三档尺寸表示强度，右边各有一个图例](strength.png)


`gear` 与 `am` 的 0.79 是中号向上三角，`mpg` 与 `wt` 的 −0.87 是大号向下三角。形状图例用 `style` 中的统一尺寸，大小图例用 `Marker(:circle)` 的默认圆形。

## 用独立图层圈出强相关 {#用独立图层圈出强相关}

给上三角中绝对值达到 0.70 的 21 对变量套上空心圆。圆环只读 `c.value`，`Where` 和 `Upper` 一起保证正负相关都能入选、每对只标一次。

```julia
strong(t) = Upper & Where(c -> abs(c.value) >= t)
rings = matrixplot!(marks; glyph=Bubble(), mask=strong(0.70),
    encode=(size=0.90, color=:transparent, strokecolor=:darkorange2, strokewidth=2))
ax.title = "Rings highlight |r| ≥ 0.70"
fig
```



![21 个橙色圆环围住中号和大号三角形，gear 与 am 以及 mpg 与 wt 都入选](rings.png)


现在把阈值提高到 0.80。只更新圆环层的掩膜，原来的 55 个三角形和两套图例都保留。`gear` 与 `am` 的圆环消失，`mpg` 与 `wt` 的仍在。

```julia
Makie.update!(rings; mask=strong(0.80))
ax.title = "Rings highlight |r| ≥ 0.80"
```


## 下三角按 p 值标星 {#下三角按-p-值标星}

`text=:p => stars` 指定用 `P` 分档。把文字层传给 `matrixlegend`，它会按同一组分界点列出四个区间。恰好等于分界点时进入右侧一档，所以 0.001 得两颗星，0.01 得一颗，0.05 留空。

```julia
stars = Bins([0.001, 0.01, 0.05], ["***", "**", "*", ""])
tests = matrixplot!(marks; glyph=NumberGlyph(), mask=Lower,
    encode=(text=:p => stars,), style=(glyph=(fontsize=22, color=:firebrick4),))
key = matrixlegend(legends[3, 1], tests; channel=:text, title="Simulated p", cellsize=40)
@assert stars.([0.001, 0.01, 0.05]) == ["**", "*", ""]
fig
```



![上三角有 7 个橙色圆环，下三角按模拟 p 值标零到三颗星，右侧图例列出四个区间](significance.png)


对照 `mpg` 这一行。它和 `wt` 的相关系数为 **−0.87**，有圆环，对面的 `p = 0.0002` 有三颗星。它和 `qsec` 的系数只有 **0.42**，没有圆环，对面的 `p = 0.03` 仍有一颗星。用 `cellat` 可以同时核对两项输入。

```julia
c = cellat(tests, cellcenter(tests, 6, 4))
@assert (c.rowname, c.colname) == ("qsec", "mpg")
@assert (c.value, c.data.p, stars(c.data.p)) == (0.42, 0.03, "*")
```


只有相关系数时，可以直接用 `MatrixData(R; rownames=labels, colnames=labels)`，画到圆环那一步。回到[相关矩阵](../correlation.md)比较三种画法。

API 速查　[`MatrixData`](/api#MatrixMakie.MatrixData) · [`Source`](/api#MatrixMakie.Source) · [`Levels`](/api#MatrixMakie.Levels) · [`Bins`](/api#MatrixMakie.Bins) · [`Where`](/api#MatrixMakie.Where) · [`matrixlegend`](/api#MatrixMakie.matrixlegend-Tuple{Any,%20Makie.Plot{MatrixMakie.matrixplot}})
