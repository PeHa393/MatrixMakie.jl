---
---



# 局部坐标与尺寸 {#局部坐标与尺寸}

8 条产线每班可用的时间不同。每格画一条从左到右的进度线，端点标出有效运行时间占比。把长班次的列加宽，再放大局部，观察哪些尺寸跟着格子变化。

## 格心和四种长度单位 {#格心和四种长度单位}

局部坐标原点 `(0, 0)` 在格心。默认坐标轴中，正 x 向右，正 y 向上。矩阵的行号向下增加。局部长度按当前绘图区和轴范围换算。


![格心为原点，右边界和上边界距格心分别为半格宽和半格高。格宽 600、格高 400，浅色正方形边长 400，橙色标尺长 80 个逻辑像素](cell_units.png)


图中的格子宽 600、高 400 个逻辑像素。浅色正方形刚好抵住上下两边，所以 `cs = ch`。从格心向右走 `0.5cw` 是 300 个逻辑像素，向上走 `0.5ch` 是 200 个。若在坐标轴中把格子的宽高都放大一倍，正方形的边长也会翻倍，橙色标尺仍长 `80px`。

| 单位   | 意义        | 示例              |
|:---- |:--------- |:--------------- |
| `cw` | 当前格子的显示宽度 | `-0.5cw` 到左边    |
| `ch` | 当前格子的显示高度 | `0.5ch` 到上边     |
| `cs` | 两者较短的一边   | `0.2cs` 给圆点留足空间 |
| `px` | 逻辑像素      | `2px` 固定线宽      |


## 一条随格宽改变的轨道 {#一条随格宽改变的轨道}

用 `0.5cw - 5px` 在两端各留 5 个像素。`MatrixMakie.resolve` 在绘制当前格子时把长度换成像素。格子窄到放不下两端留白时跳过。深色圆点表示当前进度，短竖线标出 80% 参考位置。

```julia
using CairoMakie, MatrixMakie, Random

function track!(pen; fraction, color)
    half = MatrixMakie.resolve(0.5cw - 5px, pen)
    half > 0 || return
    x = (2 * fraction - 1) * half
    tick = 0.6 * half
    Makie.lines!(pen, [(-half, 0), (half, 0)]; color=:gray85, linewidth=3px)
    Makie.lines!(pen, [(-half, 0), (x, 0)]; color, linewidth=3px)
    Makie.linesegments!(pen, [(tick, -0.13ch), (tick, 0.13ch)];
                        color=:slategray, linewidth=1px)
    Makie.scatter!(pen, x, 0; markersize=0.15cs + 2px, color)
end
```


`fraction=0` 对应左端，`0.5` 对应格心，`1` 对应右端。内置 `Bubble` 的纯数值直径默认按 `cs`，而 `pen` 的局部命令把纯数值坐标、字号和线宽按像素解释。`resolve(x, pen, cs)` 可以让自定义参数中的纯数值也按短边解释。

## 非等宽列与缩放 {#非等宽列与缩放}

模拟四天的早、中、晚班，时长分别为 8、10、6 小时。`colweights` 按工时分配列宽。同一列里端点越靠右，运行时间越长。跨列比较占比时看端点相对短竖线的位置。

```julia
rng = Xoshiro(17)
hours = repeat([8, 10, 6], 4)
days = repeat(1:4, inner=3)
labels = string.("D", days, repeat(["a", "b", "c"], 4))
uptime = round.(hours' .* (0.38 .+ 0.62 .* rand(rng, 8, 12)); digits=2)
D = MatrixData(uptime; rownames=string.("Line ", 1:8), colnames=labels,
    coldata=(hours=hours,), colweights=:hours)
L = MatrixLayout(D; colgroups=days, colgap=2)
ratio = Source(c -> c.value / c.coldata.hours)
fig, ax, p = matrixplot(D; layout=L, glyph=track!,
    encode=(fraction=ratio => Scale(domain=(0, 1)),
            color=ratio => Bins([0.8], [:darkorange3, :teal])),
    gridvisible=true, gridcolor=:gray90, axis=(xaxisposition=:top,),
    figure=(size=(910, 440),))
@assert L.x.widths[1:3] == [8, 10, 6]
fig
```



![每天三列宽度随工时变化，橙色端点未达八成，青色端点达到或超过八成](units.png)


放大前两天的前四条产线。轨道变长，参考线变高，点径的 `0.15cs` 部分也变大。两端各 5 像素的留白和 3 像素的线宽保持不变。

```julia
xlims!(ax, L.x.lo[1], L.x.hi[6])
ylims!(ax, L.y.lo[4], L.y.hi[1])
fig
```



![放大后的轨道和参考刻度随格子伸展，线宽保持不变](tracks_zoom.png)


长度的加减要在同一表达式中保留单位。`cw`、`ch`、`cs`、`px` 乘标量、相加或相减后仍是局部长度。需要比较大小、限制最小尺寸时，先在 `pen` 中解析。更多局部命令见[自定义图元](custom_glyphs.md)。

API 速查　[`cw`](/api#MatrixMakie.cw) · [`ch`](/api#MatrixMakie.ch) · [`cs`](/api#MatrixMakie.cs) · [`px`](/api#MatrixMakie.px) · [`MatrixMakie.resolve`](/api#MatrixMakie.resolve-Tuple{MatrixMakie.LocalLength,%20Any})
