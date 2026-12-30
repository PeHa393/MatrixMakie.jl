---
---



# 阶梯网格上的气泡叠字与相关椭圆 {#阶梯网格上的气泡叠字与相关椭圆}

在[上一张图](../../triangles.md)里，要隔着对角线找气泡对应的数字。这次把数字移到气泡中心，只画下三角。再用同一份汽车数据画上三角椭圆，看看怎样把弱相关也保留下来。

## 给下三角留出阶梯边界 {#给下三角留出阶梯边界}

继续用同一个排列调整两轴。`gridmask=Lower` 给 55 个格子画边框。`mask` 在此基础上加一道筛选，只画绝对值至少为 0.35 的气泡。这个阈值是为了给数字留空间。

```julia
using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
D = MatrixData(R; rownames=labels, colnames=labels)
order = [10, 9, 5, 1, 8, 7, 6, 3, 2, 4, 11]
L = MatrixLayout(D; rowperm=order, colperm=order)
vars = labels[order]
n = length(vars)

shown = Lower & Where(c -> abs(c.value) >= 0.35)
diameter = Source(:value, abs) => Scale(sqrt; domain=(0, 1), range=(0, 0.92))
tint = :value => Scale(domain=(-1, 1))
fig, ax, bubbles = matrixplot(D; layout=L, glyph=Bubble(), mask=shown,
    encode=(size=diameter, color=tint), colormap=:RdBu,
    gridvisible=true, gridmask=Lower, gridcolor=:gray80, gridwidth=1,
    axis=(aspect=DataAspect(), limits=(-1, n - 1 + 0.02, -0.02, n)),
    figure=(size=(700, 750), figure_padding=20))
hidedecorations!(ax)
hidespines!(ax)
```


去掉对角线后，第一行和最后一列都没有格子。第 `i` 行的左端是 `(i, 1)`，第 `j` 列的第一个格子是 `(j + 1, j)`。用 `cellanchor` 取左边和上边的中点，再把文字往外挪几个像素。轴范围给左边和上边各空出一格。

```julia
left = [cellanchor(bubbles, i, 1, :left) for i in 2:n]
tops = [cellanchor(bubbles, j + 1, j, :top) for j in 1:n-1]
text!(ax, left; text=vars[2:end], align=(:right, :center), offset=(-6, 0),
      color=:firebrick, fontsize=17)
text!(ax, tops; text=vars[1:end-1], align=(:center, :bottom), offset=(0, 4),
      color=:firebrick, fontsize=17)
matrixlegend(fig[2, 1], bubbles; vertical=false, title="r", values=-1:0.25:1)
fig
```



![变量名沿左边和每级台阶的上沿排列，下三角的 55 格中有 11 格只留边框](lower.png)


`hp` 行、`am` 列只有格线。这个格子里仍有数据，按显示位置查得到 **−0.24**。换成 `carb` 行、`disp` 列，**0.39** 刚好能留下一个小气泡。

```julia
@assert cellat(bubbles, cellcenter(bubbles, 10, 2)).value == -0.24
@assert cellat(bubbles, cellcenter(bubbles, 11, 8)).value == 0.39
```


## 让数字和气泡一起出现 {#让数字和气泡一起出现}

追加 `NumberGlyph()` 时再传一次 `shown`。两层共享数据和布局，各有自己的掩膜。深色气泡上用白字，浅色气泡上用黑字。

```julia
numbers = matrixplot!(bubbles; glyph=NumberGlyph(), mask=shown,
    encode=(text=c -> @sprintf("%.2f", c.value), fontsize=14,
            color=c -> abs(c.value) >= 0.65 ? :white : :black))
fig
```



![44 个气泡都叠加了两位小数，wt 行 mpg 列的深红气泡中央写着白色的负 0.87](lower_values.png)


现在 `wt` 行、`mpg` 列的 **−0.87** 可以直接读出。若只给数字层传 `mask=Lower`，另外 11 个空格也会显示数字。若改变了排序或权重，请重新计算上面的文字锚点。

## 让弱相关也有形状 {#让弱相关也有形状}

沿用本页第一个代码块中的数据、布局和颜色映射，把同一批变量放到上三角，去掉 0.35 的筛选。气泡在零附近会缩成一个点。改用 `Marker(Makie.Circle)`，给它两个直径，再旋转 45°。接近零的系数会画成近似圆形。

旋转前，宽和高分别取 `0.88√(1+r)` 和 `0.88√(1−r)`，单位是格子短边。两个直径的平方和固定，旋转后水平和竖直跨度都占格宽的 88%。正相关向右上倾斜，负相关向右下倾斜，绝对值越大越细长。

```julia
diameters(r) = (0.88 * sqrt(1 + r), 0.88 * sqrt(1 - r))
fig2, ax2, ellipses = matrixplot(D; layout=L, glyph=Marker(Makie.Circle), mask=Upper,
    encode=(size=c -> diameters(c.value), rotation=π/4, color=tint), colormap=:RdBu,
    gridvisible=true, gridmask=Upper | Diag, gridcolor=:gray80, gridwidth=1,
    axis=(aspect=DataAspect(), limits=(-1, n + 0.02, -0.02, n + 0.02),
          xaxisposition=:top, xticklabelcolor=:firebrick, xticksvisible=false,
          yticklabelsvisible=false, yticksvisible=false),
    figure=(size=(800, 680), figure_padding=22))
hidespines!(ax2)
steps = [cellanchor(ellipses, i, i, :left) for i in 1:n]
text!(ax2, steps; text=vars, align=(:right, :center), offset=(-6, 0),
      color=:firebrick, fontsize=17)
matrixlegend(fig2[1, 2], ellipses; title="r", values=-1:0.25:1)
```


## 用斜线补上对角线 {#用斜线补上对角线}

`gridmask=Upper | Diag` 提前留好了对角格。`r = 1` 时第二个直径为零，直接在格内画一条从左下到右上的线。端点相对格心各偏移 `0.44cs`，与椭圆的跨度一致。

```julia
function diagonal!(pen; color)
    linesegments!(pen, [(-0.44cs, -0.44cs), (0.44cs, 0.44cs)]; color, linewidth=2)
end

diagonal = matrixplot!(ellipses; glyph=diagonal!, mask=Diag,
    encode=(color=tint,), colormap=:RdBu)
fig2
```



![上三角的蓝色椭圆向右上倾斜，红色椭圆向右下倾斜，沿对角线有 11 条蓝色斜线](upper_ellipses.png)


现在 `am` 与 `hp` 的 −0.24 是浅红色椭圆，`mpg` 与 `wt` 的 −0.87 则细得多。下一篇把[相关强度和 p 值](significance.md)分别放在对角线两侧。

API 速查　[`Where`](/api#MatrixMakie.Where) · [`matrixgrid!`](/api#MatrixMakie.matrixgrid!-Tuple{Makie.Plot{MatrixMakie.matrixplot}}) · [`cellanchor`](/api#MatrixMakie.cellanchor-Tuple{MatrixLayout,%20Integer,%20Integer,%20Any}) · [`Marker`](/api#MatrixMakie.Marker) · [`cs`](/api#MatrixMakie.cs) · [`matrixlegend`](/api#MatrixMakie.matrixlegend-Tuple{Any,%20Makie.Plot{MatrixMakie.matrixplot}})
