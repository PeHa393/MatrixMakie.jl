---
---



# 内置图元预设图鉴 {#内置图元预设图鉴}

每行读同一图层。左边是三个矩阵单元格，中间用默认预设，右边只改图例参数。看第一行，蓝色气泡有三个，图例却有四个圆。预设可以在两次观测之间取样。

```julia
using CairoMakie, MatrixMakie

bands = [1 3 6]
percent = [0 50 100]
change = [-1 0 1]
fig = Figure()
for (col, name) in enumerate(("Glyph", "Cells", "Preset", "Override"))
    Label(fig[1, col], name; font=:bold, color="#285471")
end

function compare!(row, glyph, data, encode, preset; options...)
    Label(fig[row, 1], string(nameof(typeof(glyph))); halign=:left, fontsize=15)
    ax = Axis(fig[row, 2]; width=96, height=32,
        xautolimitmargin=(0, 0), yautolimitmargin=(0, 0))
    hidedecorations!(ax)
    hidespines!(ax)
    p = matrixplot!(ax, data; glyph, encode)
    original = matrixlegend(fig[row, 3], p; preset)
    changed = matrixlegend(fig[row, 4], p; preset, options...)
    return p
end
```


## 从映射读出图例 {#从映射读出图例}

`compare!` 把同一个 `preset` 传给两个图例，只有右边收到 `options...`。色块和形状按 `Levels` 的声明顺序排列，等级按 `Bins` 的阈值划分。2 属于 B，5 属于 C。柱形和棒棒糖共用一条跨零尺度。

```julia
compare!(2, Bubble(), [25 50 100], (size=:value => Scale(range=(0.2, 0.9)),),
    :size_range; color=:transparent, strokecolor=:teal, strokewidth=1.5)
colors = Levels(1 => "#255677", 3 => "#34998c", 6 => "#ecab43")
compare!(3, Tile(), bands, (color=:value => colors,), :swatches; gap=8)
shapes = Levels(1 => :circle, 3 => :rect, 6 => :utriangle)
markers = compare!(4, Marker(:circle), bands, (marker=:value => shapes,),
    :shapes; markersize=0.5, color=:teal)
grades = Bins([2, 5], ["A", "B", "C"])
compare!(5, NumberGlyph(), bands, (text=:value => grades,),
    :grades; fontsize=21, labelmode=:none)
compare!(6, Sector(), percent, (fraction=:value => Scale(),),
    :fractions; radius=0.46, startangle=0, labels=["0%", "50%", "100%"])
heights = (height=:value => Scale(range=(-0.4, 0.4)),)
compare!(7, Bar(), change, heights, :signed; direction=:x, baselinewidth=2)
compare!(8, Lollipop(), change, heights, :signed; direction=:x, dotsize=0.24)
compare!(9, Dial(), percent, (angle=:value => Scale(range=(π, 0)),),
    :angles; startangle=-π/4, endangle=5π/4, radius=0.46)
rowgap!(fig.layout, 14)
resize_to_layout!(fig)
fig
```

<figure class="legend-detail" tabindex="0">
  <figcaption>横向滚动查看全图</figcaption>
  <img src="./gallery.png" alt="八行从气泡到仪表盘。右列依次改为空心圆、分隔色块、小标记、大字母、从右侧起画的扇形、横柱、横向大端点棒棒糖和加长表盘弧">
</figure>


所有预设默认横排，样本格边长 `cellsize=32` 个逻辑像素。除气泡外，默认 `gap=0`、`labelmode=:all`，普通连续尺度取三项。下面列出图层没有额外样式时的读法。

| 图元与预设                   | 映射通道和默认效果                        | 右列改动                                           |
|:----------------------- |:-------------------------------- |:---------------------------------------------- |
| Bubble · `:size_range`  | 连续 `:size`，四个黑色实心圆，无描边，间距 5，只标首尾 | `color` 设透明，用 `strokecolor` 和 `strokewidth` 描边 |
| Tile · `:swatches`      | 离散 `:color`，类别或分箱色块相连            | `gap=8` 分开色块，填色仍由映射决定                          |
| Marker · `:shapes`      | `:marker`，默认尺寸 0.8               | `markersize=0.5` 缩小符号，`color` 改颜色              |
| NumberGlyph · `:grades` | `:text`，字号 14，分箱标签列出条件           | `fontsize=21` 放大字母，`:none` 只隐藏区间条件             |
| Sector · `:fractions`   | `:fraction`，半径 0.4，从上方顺时针画       | 增大 `radius`，`startangle=0` 从右侧起画，零值保留轮廓        |
| Bar · `:signed`         | `:height`，沿 y 轴，实线零线             | `direction=:x` 横画，`baselinewidth=2` 加粗零线       |
| Lollipop · `:signed`    | `:height`，沿 y 轴，虚线零线，端点直径 0.14   | 横画并用 `dotsize=0.24` 放大端点                       |
| Dial · `:angles`        | `:angle`，半径 0.4，表盘从 0 到 π        | 改 `startangle`、`endangle` 和 `radius`，指针仍指左、上、右 |


`:signed` 在普通跨零域上取下界、零和上界，单侧域不会补出另一侧。表盘上 0、50、100 是输入，指针用的角度分别为 π、π/2、0。调整标记大小用 `markersize`，`size` 留给自定义布局的宽和高。

## 横纵排列与四侧标签 {#横纵排列与四侧标签}

再用上面的形状图层。先看横排，再看纵排。每列分别把标签放在符号的左、右、上、下。`labelgap` 控制文字与符号格的间隔，`gap` 分开相邻项，二者都要给有限非负值。

```julia
sides = Figure()
for (col, pos) in enumerate((:left, :right, :top, :bottom))
    Label(sides[1, col], string(pos); font=:bold)
    for (row, vertical) in ((2, false), (3, true))
        k = matrixlegend(sides[row, col], markers; preset=:shapes,
            vertical, labelposition=pos, labels=["A", "B", "C"],
            markersize=0.55, color=:teal, gap=6, labelgap=3)
    end
end
resize_to_layout!(sides)
sides
```

<figure class="legend-detail" tabindex="0">
  <figcaption>横向滚动查看全图</figcaption>
  <img src="./sides.png" alt="同一组圆、方块、三角形横排和纵排各一次，四列的 A、B、C 分别在符号左、右、上、下">
</figure>


## 找不到对应通道时 {#找不到对应通道时}

预设只读取表中的通道，额外指定的 `channel` 或 `source` 必须匹配。例如连续填色用[颜色条](../legends/colorbars.md)。若 `encode` 是读取整格的函数，去掉 `preset`，按手头的信息选一种方式。
- 要重放某个格子，传 `cells=[(1, 2)]`。要直接画一个示意三角，传 `samples=[(marker=:utriangle, color=:teal)]`。
    
- 要按坐标放置样本，用 `layout` 或 `do` 块、`size=(宽, 高)` 并自己画文字。见[多通道与自定义图元图例](../legends/samples.md)。
    

API 速查　[`matrixlegend`](/api#MatrixMakie.matrixlegend-Tuple{Any,%20Makie.Plot{MatrixMakie.matrixplot}}) · [`GlyphLegend`](/api#MatrixMakie.GlyphLegend) · [`matrixplot!`](/api#MatrixMakie.matrixplot!)
