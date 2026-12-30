---
---



# 动态阈值、鼠标查格与图元拾取 {#动态阈值、鼠标查格与图元拾取}

风向箭头、阵风环和雨滴落在同一个格子里。鼠标移过时，读出整格观测。单击时，辨认点中了哪一层，并在下方画出该站的全天曲线。

本页可独立运行。按[快速上手](../../start/first_heatmap.md)准备仓库环境，从头运行各段即可用 CairoMakie 查看静态结果。要直接体验交互，在有桌面的机器上从仓库根目录运行下列命令，关闭窗口后脚本退出。

```sh
julia --project=. docs/tutorials/cases/interaction/picking.jl --gl
```


## 从全天观测筛选强阵风 {#从全天观测筛选强阵风}

七个站点每两小时上报一次。`windmap` 绘制平均风速并把前四个沿海站与后三个内陆站分开。[上一页](layers.md)逐层解释了这张图。这里重新创建四层，风向和阵风共用风速层的数据，水滴独立读取雨量。

```julia
using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "coastal_wind.jl"))
w = coastal_wind()
day = MatrixData((value=w.speed, gust=w.gust, angle=w.angle);
    rowdata=w.stations, rownames=:name, colnames=w.times)
fig, ax, heat = windmap(day)
Makie.resize!(fig, 1220, 470)
ax.title = "Coastal wind and rain"
legends = GridLayout(fig[1, 3]; tellheight=false)
arrows = matrixplot!(heat; glyph=wind_arrow!,
    encode=(angle=c -> c.data.angle, color=c -> c.value >= 8.3 ? :white : "#075672"),
    legend=(position=legends[1, 1], source=:angle, values=deg2rad.([90, 0, -90, 180]),
            fixed=(value=5.0,), layout=compass!, size=(166, 166), cellsize=94, title="Downwind"))
above(t) = Where(c -> c.data.gust >= t)
rings = matrixplot!(heat; glyph=gust_ring!, mask=above(16))
gustkey = matrixlegend(legends[2, 1], rings; label="Gust ≥ 16 m/s", cellsize=42)
drops = matrixplot!(heat, w.rain; glyph=rain_drop!, mask=Nonzero(:value))
rainkey = matrixlegend(legends[3, 1], drops; labels=["Rain"], cellsize=42,
    samples=[(offset=(0.0, -0.063), scale=1.8)])
rowsize!(legends, 1, 166)
for row in 2:3
    symbol = content(legends[row, 1])
    symbol.alignmode = Outside()
    symbol.halign = :left
    rowsize!(legends, row, 42)
end
rowgap!(legends, 12)
@assert count(>=(16), w.gust) == 6
```


先把判断条件从 `≥ 16` 改成 `≥ 19`。每次调用 `above(t)` 都创建带有新阈值的谓词。只更新 `rings` 的掩膜，其他三层和颜色条保留。东堤站（East Pier）14:00 的 18.2 m/s 仍然能查到。

```julia
function set_threshold!(t)
    Makie.update!(rings; mask=above(t))
    Makie.update!(gustkey; spec=GlyphLegend(; samples=[(;)], labels=["Gust ≥ $t m/s"]))
end
set_threshold!(19)
xy = cellcenter(heat, 3, 8; index=:original)
@assert cellat(rings, xy).data.gust == 18.2
@assert cellat(drops, xy).value == 3.1
fig
```



![阈值升到每秒 19 米后只剩一个橙环，East Pier 14 时的箭头和雨滴还在](threshold.png)


## 用滑块调节阈值 {#用滑块调节阈值}

把筛选值移到滑块左侧。`on` 监听滑块的值，同时更新橙环和标签。没有桌面窗口时，用 `set_close_to!` 将滑块移回 16，触发相同的回调。

```julia
Makie.resize!(fig, 1220, 535)
controls = GridLayout(fig[2, 1])
cutoff = Slider(controls[1, 2]; range=10:20, startvalue=19, linewidth=14,
    color_active="#E68A19", color_active_dimmed="#FFBE58")
caption = Label(controls[1, 1], "Orange ring: gust ≥ 19 m/s"; color="#A45308")
slider_listener = on(cutoff.value) do t
    set_threshold!(t)
    caption.text = "Orange ring: gust ≥ $t m/s"
end
set_close_to!(cutoff, 16)
fig
```



![滑块指向 16，六个橙环重新出现，包括 East Pier 第八列](slider.png)


## 悬停时读取整格 {#悬停时读取整格}

`mousecell(heat)` 按位置查风场。即便指针正压在雨滴上，`c.value` 仍是平均风速。把箭头的弧度角换成从正北顺时针量的吹向角，再用同一格的中心向 `drops` 查询雨量。分组间隙和绘图区外没有单元格，移出时恢复提示。先用 `cellat` 模拟一次悬停。

```julia
downwind(c) = mod(round(Int, 90 - rad2deg(c.data.angle)), 360)
function report(c)
    isnothing(c) && return "Hover over a station and time"
    rain = cellat(drops, cellcenter(heat, c.row, c.col)).value
    return "$(c.rowname)   $(c.colname)     Mean $(c.value) m/s     To $(downwind(c))°     Gust $(c.data.gust) m/s     Rain $rain mm"
end

readout = Label(fig[3, 1], report(cellat(heat, xy)); halign=:left,
    tellwidth=false, color="#165F71")
hover_listener = on(events(fig).mouseposition) do _
    readout.text = report(mousecell(heat))
end
```


## 单击时辨认图层 {#单击时辨认图层}

`pickcell(heat)` 在整组矩阵中取后端命中的最上层图元。用 `hit.layer` 判断它属于哪层，读 `hit.cell` 就能得到**该层绑定**的原始记录。保存选择时只记原始行列号，便于重排后继续跟踪。

```julia
selected = Observable((3, 8))
picked = Observable("Click a glyph")

function describe(hit)
    isnothing(hit) && return "No glyph"
    h = hit.cell
    hit.layer === drops && return "Rain drop · $(h.value) mm"
    hit.layer === rings && return "Gust ring · $(h.data.gust) m/s"
    hit.layer === arrows && return "Wind arrow · to $(downwind(h))°"
    return "Mean speed · $(h.value) m/s"
end

click_listener = on(events(fig).mousebutton; priority=2) do event
    if event.button == Mouse.left && event.action == Mouse.press
        c = mousecell(heat)
        if !isnothing(c)
            picked[] = describe(pickcell(heat))
            selected[] = (c.i, c.j)
        end
    end
    return Consume(false)
end
```


在 East Pier 的 14:00 格子里试下面四个位置。阈值先设为 16 m/s。单击间隙、下方曲线或滑块时，`mousecell` 返回 `nothing`，上次选择保留。`Consume(false)` 让其他 Makie 交互继续处理事件。

| 点击位置     | `mousecell(heat).value` | `pickcell(heat)` 命中的图层与读数    |
|:-------- | -----------------------:|:---------------------------- |
| 白箭头中央    |                    10.5 | `arrows`，`h.data.angle` 为吹向角 |
| 橙环的上沿    |                    10.5 | `rings`，阵风 18.2 m/s          |
| 右下角蓝色水滴  |                    10.5 | `drops`，降雨 3.1 mm            |
| 格内左上方的底色 |                    10.5 | `heat`，平均风速 10.5 m/s         |


把阈值拉到 19，再点原来橙环的上沿，此时露出的是风速色块。避开白色格线。若后端命中了装饰或没有图元，`pickcell` 返回 `nothing`。`hit.index` 是后端绘图对象内的索引，回查矩阵用 `hit.cell.i` 和 `hit.cell.j`。

## 展开所选站点的全天曲线 {#展开所选站点的全天曲线}

下方的 `marginalaxis` 与矩阵共享横向范围。`axisstat(collect, y, field)` 按显示行顺序给出每个站的完整序列。用 `y.perm` 找到所选站的显示行。本例始终按时间顺序排列列，横坐标用各列中心。蓝线表示平均风速，橙线表示阵风，横虚线跟随滑块，竖线跟随所选时刻。

```julia
Makie.resize!(fig, 1220, 775)
x = axisvars(heat, :col)
y = axisvars(heat, :row)
function station_series(field)
    map(axisstat(collect, y, field), y.perm, selected) do rows, order, ij
        rows[findfirst(==(ij[1]), order)]
    end
end

means, gusts = station_series(:value), station_series(:gust)
heading = map(selected, picked) do (i, j), target
    "$(w.stations.name[i])   /   $(w.times[j])      $target"
end
detail = marginalaxis(fig[4, 1], heat, :col; ylabel="m/s",
    title=heading, titlealign=:left, titlesize=17, titlecolor="#193449",
    xticks=(x.centers[], w.times), xticklabelsize=14, yticks=0:5:20)
rowsize!(fig.layout, 4, 155)
rowgap!(fig.layout, 12)
ylims!(detail, 0, 24)
hidespines!(detail)
threshold_line = hlines!(detail, map(t -> [t], cutoff.value); color="#BB6816", linestyle=:dash)
vlines!(detail, map(ij -> [x.centers[][ij[2]]], selected); color="#839CAB")
scatterlines!(detail, x.centers, means; color="#147A91", label="Mean", linewidth=2.5)
scatterlines!(detail, x.centers, gusts; color="#E68A19", label="Gust", linewidth=2.5)
axislegend(detail; position=:rt, orientation=:horizontal, framevisible=false,
    labelsize=14, patchsize=(22, 10), padding=3)
@assert means[][8] == 10.5 && gusts[][8] == 18.2
fig
```



![东堤站的全天曲线与矩阵列对齐。14 时的橙色阵风点高于阈值虚线，蓝色平均风速点在下方](station.png)


## 重排、缩放和订正后再查一次 {#重排、缩放和订正后再查一次}

将 East Pier 调到首行，放大白天的八列。记录仍是原表 `(3, 8)`。下图只改行序和视野，雨量矩阵尺寸不变，可以沿用原绑定。

```julia
original = matrixlayout(heat)
first_pier = MatrixLayout(day; rowperm=[3, 1, 2, 4, 5, 6, 7],
    rowgroups=:zone, rowgap=0.20)
updatedata!(heat => day; layout=first_pier)
xlims!(ax, x.lo[][4], x.hi[][11])
xy = cellcenter(heat, 3, 8; index=:original)
pier = cellat(heat, xy)
@assert (pier.row, pier.col) == (1, 8) && (pier.i, pier.j) == selected[]
@assert cellat(drops, xy).value == 3.1 && gusts[][8] == 18.2
```


暂把阵风改成初报的 15.6 m/s。曲线上的点落到虚线下方，橙环消失，水滴保留。

```julia
preliminary = copy(w.gust)
preliminary[3, 8] = 15.6
updatedata!(heat; gust=preliminary)
readout.text = report(cellat(heat, xy))
@assert gusts[][8] == 15.6 && cellat(drops, xy).value == 3.1
fig
```



![东堤站移到首行。矩阵和下方折线都从 06 时放大到 20 时，14 时的阵风点降到 16 以下](zoom.png)


恢复全天订正表和原顺序，再打开窗口。原始索引始终指向同一站点和时刻。

```julia
updatedata!(heat => day; layout=original)
xlims!(ax, x.limits[]...)
readout.text = report(nothing)
@assert gusts[][8] == 18.2 && cellat(heat, cellcenter(heat, 3, 8)).rowname == "East Pier"
```


## 在 GLMakie 窗口中操作 {#在-GLMakie-窗口中操作}

使用页首的 `--gl` 命令时窗口会自动打开。在 REPL 中逐段运行时，执行下面三行。仓库根环境包含 GLMakie，文档构建环境只执行静态示例。

```julia
import GLMakie
GLMakie.activate!()
screen = display(GLMakie.Screen(focus_on_show=true), fig)
```

1. 移到 East Pier 的 14:00，读数栏应显示 10.5、18.2 和 3.1。单击水滴，曲线标题显示 `Rain drop`。
    
2. 将滑块从 16 拖到 19，确认橙环消失、横虚线上移。回到原环的位置单击，标题改为 `Mean speed`。
    
3. 单击另一站点，观察两条曲线和时刻竖线。滚轮缩放矩阵，两图的时间范围保持一致。按住 Ctrl 并单击左键可重置视野。
    

结束时关闭窗口，再注销回调。脚本模式下 `wait(screen)` 会等待窗口关闭，REPL 中也可以在操作结束后直接运行最后一行。

```julia
wait(screen)
foreach(off, (slider_listener, hover_listener, click_listener))
```


API 速查　[`Where`](/api#MatrixMakie.Where) · [`cellcenter`](/api#MatrixMakie.cellcenter-Tuple{MatrixLayout,%20Integer,%20Integer}) · [`cellat`](/api#MatrixMakie.cellat-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Real,%20Real}) · [`mousecell`](/api#MatrixMakie.mousecell-Tuple{Makie.Plot{MatrixMakie.matrixplot}}) · [`pickcell`](/api#MatrixMakie.pickcell-Tuple{Makie.Plot{MatrixMakie.matrixplot}}) · [`axisvars`](/api#MatrixMakie.axisvars-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Any}) · [`axisstat`](/api#MatrixMakie.axisstat-Tuple{Any,%20Any,%20Symbol}) · [`marginalaxis`](/api#MatrixMakie.marginalaxis-Tuple{Any,%20Makie.Plot{MatrixMakie.matrixplot},%20Any})
