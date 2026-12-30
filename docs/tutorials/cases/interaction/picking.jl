# # 动态阈值、鼠标查格与图元拾取
#en # Dynamic thresholds, cell lookup and glyph picking
#
# 风向箭头、阵风环和雨滴落在同一个格子里。鼠标移过时，读出整格观测。单击时，辨认点中了哪一层，并在下方画出该站的全天曲线。
#en An arrow, a gust ring and a drop can share one cell. Hover to read the complete observation. Click to identify the layer under the pointer and plot that station’s day below the matrix.
#
# 本页可独立运行。按[快速上手](../../start/first_heatmap.md)准备仓库环境，从头运行各段即可用 CairoMakie 查看静态结果。要直接体验交互，在有桌面的机器上从仓库根目录运行下列命令，关闭窗口后脚本退出。
#en This page runs independently. Use the [getting started environment](../../start/first_heatmap.md) and run the blocks in order for static CairoMakie results. For the interactive version, run the following command at the repository root on a desktop machine. Close the window to exit.
#
#md # ```sh
#md # julia --project=. docs/tutorials/cases/interaction/picking.jl --gl
#md # ```
#
# ## 从全天观测筛选强阵风
#en ## Filter a day of gust observations
#
# 七个站点每两小时上报一次。`windmap` 绘制平均风速并把前四个沿海站与后三个内陆站分开。[上一页](layers.md)逐层解释了这张图。这里重新创建四层，风向和阵风共用风速层的数据，水滴独立读取雨量。
#en Seven stations report every two hours. `windmap` colors the mean wind speed and separates four coastal stations from three inland ones. The [previous page](layers.md) explains each layer. Rebuild all four here. Arrows and gusts share the wind binding, while drops read a separate rain matrix.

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
@assert length(rings.encoded[].cells) == 6 # hide

# 先把判断条件从 `≥ 16` 改成 `≥ 19`。每次调用 `above(t)` 都创建带有新阈值的谓词。只更新 `rings` 的掩膜，其他三层和颜色条保留。东堤站（East Pier）14:00 的 18.2 m/s 仍然能查到。
#en Raise the cutoff from `≥ 16` to `≥ 19`. Each call to `above(t)` captures a new threshold. Only the ring mask changes. The other layers and the colorbar stay in place. The 18.2 m/s gust at East Pier at 14:00 is still in the data.

function set_threshold!(t)
    Makie.update!(rings; mask=above(t))
    Makie.update!(gustkey; spec=GlyphLegend(; samples=[(;)], labels=["Gust ≥ $t m/s"]))
end
set_threshold!(19)
xy = cellcenter(heat, 3, 8; index=:original)
@assert cellat(rings, xy).data.gust == 18.2
@assert cellat(drops, xy).value == 3.1
@assert length(rings.encoded[].cells) == 1 # hide
fig
#md save("threshold.png", fig); # hide

# ![阈值升到每秒 19 米后只剩一个橙环，East Pier 14 时的箭头和雨滴还在](threshold.png)
#en ![Only one orange ring remains at 19 m/s. The East Pier arrow and drop at 14:00 are still visible.](../../../../generated/cases/interaction/threshold.png)
#
# ## 用滑块调节阈值
#en ## Add a threshold slider
#
# 把筛选值移到滑块左侧。`on` 监听滑块的值，同时更新橙环和标签。没有桌面窗口时，用 `set_close_to!` 将滑块移回 16，触发相同的回调。
#en Show the cutoff to the left of a slider. Listen to its value with `on` to update both the rings and the label. Without a desktop window, move the slider back to 16 with `set_close_to!` to trigger the same callback.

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
@assert length(rings.encoded[].cells) == 6 # hide
fig
#md save("slider.png", fig); # hide

# ![滑块指向 16，六个橙环重新出现，包括 East Pier 第八列](slider.png)
#en ![The slider reads 16. Six rings are visible again, including column eight at East Pier.](../../../../generated/cases/interaction/slider.png)
#
# ## 悬停时读取整格
#en ## Read a cell on hover
#
# `mousecell(heat)` 按位置查风场。即便指针正压在雨滴上，`c.value` 仍是平均风速。把箭头的弧度角换成从正北顺时针量的吹向角，再用同一格的中心向 `drops` 查询雨量。只在主图绘图区内查[间隙](../../guide/axes/gaps.md)，行带显示相邻区域 `coast → inland`，移出主图恢复提示。先用 `cellat` 模拟一次悬停。
#en `mousecell(heat)` looks up wind by position. Even on a drop, `c.value` is the mean speed. Convert the arrow angle to a downwind bearing clockwise from north. Query `drops` at the same cell’s center for rain. Check [gaps](../../guide/axes/gaps.md) only inside the main axes. Show `coast → inland` in the row gap and restore the hint on exit. Use `cellat` to preview a hover.

downwind(c) = mod(round(Int, 90 - rad2deg(c.data.angle)), 360)
function report(c)
    isnothing(c) && return "Hover over a station and time"
    rain = cellat(drops, cellcenter(heat, c.row, c.col)).value
    return "$(c.rowname)   $(c.colname)     Mean $(c.value) m/s     To $(downwind(c))°     Gust $(c.data.gust) m/s     Rain $rain mm"
end

readout = Label(fig[3, 1], report(cellat(heat, xy)); halign=:left,
    tellwidth=false, color="#165F71")
function hover_text(c, position)
    isnothing(c) || return report(c)
    hit = gapat(heat, position)
    (isnothing(hit) || isnothing(hit.row)) && return report(nothing)
    return "$(hit.row.before.group) → $(hit.row.after.group)"
end
strip = only(rowgaps(heat))
@assert strip.width ≈ 0.2 && strip.center ≈ 3.1
probe = Point2d(xy[1], strip.center)
@assert hover_text(cellat(heat, probe), probe) == "coast → inland"
@assert hover_text(nothing, Point2d(-1, strip.center)) == report(nothing)
hover_listener = on(events(fig).mouseposition) do pixel
    box = ax.scene.viewport[]
    inside = all(minimum(box) .<= pixel .<= maximum(box))
    readout.text = inside ? hover_text(mousecell(heat), Makie.mouseposition(ax)) : report(nothing)
end
@assert occursin("Rain 3.1 mm", readout.text[]) # hide

# ## 单击时辨认图层
#en ## Identify the clicked layer
#
# `pickcell(heat)` 在整组矩阵中取后端命中的最上层图元。用 `hit.layer` 判断它属于哪层，读 `hit.cell` 就能得到**该层绑定**的原始记录。保存选择时只记原始行列号，便于重排后继续跟踪。
#en `pickcell(heat)` returns the topmost backend pick within the matrix. Identify its owner with `hit.layer` and read the record from **that binding** through `hit.cell`. Store the original row and column indices to follow the selection across a reorder.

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
nothing # hide

# 在 East Pier 的 14:00 格子里试下面四个位置。阈值先设为 16 m/s。单击间隙、下方曲线或滑块时，`mousecell` 返回 `nothing`，上次选择保留。`Consume(false)` 让其他 Makie 交互继续处理事件。
#en Try these four spots in the East Pier cell at 14:00 with the cutoff at 16 m/s. Clicking the gap, lower plot or slider leaves the previous selection intact because `mousecell` returns `nothing`. `Consume(false)` lets other Makie interactions process the event.
#
# | 点击位置 | `mousecell(heat).value` | `pickcell(heat)` 命中的图层与读数 |
# |:---|---:|:---|
# | 白箭头中央 | 10.5 | `arrows`，`h.data.angle` 为吹向角 |
# | 橙环的上沿 | 10.5 | `rings`，阵风 18.2 m/s |
# | 右下角蓝色水滴 | 10.5 | `drops`，降雨 3.1 mm |
# | 格内左上方的底色 | 10.5 | `heat`，平均风速 10.5 m/s |
#en | Click target | `mousecell(heat).value` | Layer and reading from `pickcell(heat)` |
#en |:---|---:|:---|
#en | Center of white arrow | 10.5 | `arrows`, direction in `h.data.angle` |
#en | Top of orange ring | 10.5 | `rings`, gust of 18.2 m/s |
#en | Blue drop at lower right | 10.5 | `drops`, rain of 3.1 mm |
#en | Background near upper left | 10.5 | `heat`, mean speed of 10.5 m/s |
#
# 把阈值拉到 19，再点原来橙环的上沿，此时露出的是风速色块。避开白色格线。若后端命中了装饰或没有图元，`pickcell` 返回 `nothing`。`hit.index` 是后端绘图对象内的索引，回查矩阵用 `hit.cell.i` 和 `hit.cell.j`。
#en Move the slider to 19 and click where the top of the ring was. The wind tile is now exposed. Avoid the white grid lines. A decoration or an empty pick gives `nothing`. Use `hit.cell.i` and `hit.cell.j` for matrix indices. `hit.index` is local to the backend plot.
#
# ## 展开所选站点的全天曲线
#en ## Plot the selected station
#
# 下方的 `marginalaxis` 与矩阵共享横向范围。`axisstat(collect, y, field)` 按显示行顺序给出每个站的完整序列。用 `y.perm` 找到所选站的显示行。本例始终按时间顺序排列列，横坐标用各列中心。蓝线表示平均风速，橙线表示阵风，横虚线跟随滑块，竖线跟随所选时刻。
#en The `marginalaxis` below shares the matrix’s horizontal limits. `axisstat(collect, y, field)` returns a full series for each station in display order. Find the selected station in `y.perm`. Columns stay chronological here, with points at their centers. Blue shows mean speed and orange shows gusts. The dashed horizontal line follows the slider and the vertical line marks the selected time.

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
#md save("station.png", fig); # hide

# ![东堤站的全天曲线与矩阵列对齐。14 时的橙色阵风点高于阈值虚线，蓝色平均风速点在下方](station.png)
#en ![East Pier curves align with the matrix columns. At 14:00 the orange gust is above the dashed cutoff and the blue mean is below.](../../../../generated/cases/interaction/station.png)
#
# ## 重排、缩放和订正后再查一次
#en ## Check the selection after reordering, zooming and updating
#
# 将 East Pier 调到首行，放大白天的八列。记录仍是原表 `(3, 8)`。下图只改行序和视野，雨量矩阵尺寸不变，可以沿用原绑定。
#en Move East Pier to the first row and zoom to eight daytime columns. The record still has original indices `(3, 8)`. Only row order and the viewport change. The rain matrix retains its dimensions and binding.

original = matrixlayout(heat)
first_pier = MatrixLayout(day; rowperm=[3, 1, 2, 4, 5, 6, 7],
    rowgroups=:zone, rowgap=0.20)
updatedata!(heat => day; layout=first_pier)
xlims!(ax, x.lo[][4], x.hi[][11])
xy = cellcenter(heat, 3, 8; index=:original)
pier = cellat(heat, xy)
@assert (pier.row, pier.col) == (1, 8) && (pier.i, pier.j) == selected[]
@assert cellat(drops, xy).value == 3.1 && gusts[][8] == 18.2

# 暂把阵风改成初报的 15.6 m/s。曲线上的点落到虚线下方，橙环消失，水滴保留。
#en Temporarily replace the gust with the preliminary 15.6 m/s. Its point falls below the threshold, the ring disappears and the drop stays.

preliminary = copy(w.gust)
preliminary[3, 8] = 15.6
updatedata!(heat; gust=preliminary)
readout.text = report(cellat(heat, xy))
@assert gusts[][8] == 15.6 && cellat(drops, xy).value == 3.1
fig
#md save("zoom.png", fig); # hide
@assert !(CartesianIndex(pier.row, pier.col) in rings.encoded[].cells) # hide
@assert CartesianIndex(pier.row, pier.col) in drops.encoded[].cells # hide

# ![东堤站移到首行。矩阵和下方折线都从 06 时放大到 20 时，14 时的阵风点降到 16 以下](zoom.png)
#en ![East Pier is now first. Both panels show 06:00 to 20:00. The 14:00 gust is below 16.](../../../../generated/cases/interaction/zoom.png)
#
# 恢复全天订正表和原顺序，再打开窗口。原始索引始终指向同一站点和时刻。
#en Restore the corrected day and original order before opening the window. The original indices still point to the same station and time.

updatedata!(heat => day; layout=original)
xlims!(ax, x.limits[]...)
readout.text = report(nothing)
@assert gusts[][8] == 18.2 && cellat(heat, cellcenter(heat, 3, 8)).rowname == "East Pier"
@assert ax.finallimits[].widths[1] ≈ detail.finallimits[].widths[1] ≈ 12 # hide
#md foreach(off, (slider_listener, hover_listener, click_listener)) # hide
#md deletematrix!(heat); # hide

# ## 在 GLMakie 窗口中操作
#en ## Try the GLMakie window
#
# 使用页首的 `--gl` 命令时窗口会自动打开。在 REPL 中逐段运行时，执行下面三行。仓库根环境包含 GLMakie，文档构建环境只执行静态示例。
#en The `--gl` command at the top opens the window automatically. If you ran the blocks in the REPL, run these three lines now. The repository environment includes GLMakie. The documentation build runs only the static examples.
#
#md # ```julia
#md # import GLMakie
#md # GLMakie.activate!()
#md # screen = display(GLMakie.Screen(focus_on_show=true), fig)
#md # ```
#
# 1. 移到 East Pier 的 14:00，读数栏应显示 10.5、18.2 和 3.1。单击水滴，曲线标题显示 `Rain drop`。
# 2. 将滑块从 16 拖到 19，确认橙环消失、横虚线上移。回到原环的位置单击，标题改为 `Mean speed`。
# 3. 单击另一站点，观察两条曲线和时刻竖线。滚轮缩放矩阵，两图的时间范围保持一致。按住 Ctrl 并单击左键可重置视野。
# 4. 在第四、五站之间悬停，确认显示 `coast → inland`。单击空白带、曲线或滑块，所选站点和时刻应保持不变。移出主图后恢复悬停提示。
#en 1. Hover over East Pier at 14:00. The readout should show 10.5, 18.2 and 3.1. Click the drop to see `Rain drop` in the lower title.
#en 2. Drag from 16 to 19. The ring disappears and the dashed line moves up. Click the former ring location to see `Mean speed`.
#en 3. Click a different station to change the curves and time marker. Zoom the matrix with the wheel. Both panels share the time range. Ctrl-left-click resets the view.
#en 4. Hover between stations four and five to see `coast → inland`. Clicking the strip, curves or slider should preserve the station and time. Leaving the matrix restores the hint.
#
# 结束时关闭窗口，再注销回调。脚本模式下 `wait(screen)` 会等待窗口关闭，REPL 中也可以在操作结束后直接运行最后一行。
#en Close the window and disconnect the callbacks when done. In a script, `wait(screen)` waits for the window to close. In the REPL you can run just the last line after exploring.
#
#md # ```julia
#md # wait(screen)
#md # foreach(off, (slider_listener, hover_listener, click_listener))
#md # ```
#
# API 速查　[`Where`](@ref) · [`cellcenter`](@ref) · [`cellat`](@ref) · [`mousecell`](@ref) · [`pickcell`](@ref) · [`axisvars`](@ref) · [`axisstat`](@ref) · [`marginalaxis`](@ref)
#en API reference　[`Where`](@ref) · [`cellcenter`](@ref) · [`cellat`](@ref) · [`mousecell`](@ref) · [`pickcell`](@ref) · [`axisvars`](@ref) · [`axisstat`](@ref) · [`marginalaxis`](@ref)

if "--gl" in ARGS && abspath(PROGRAM_FILE) == @__FILE__ #src
    import GLMakie #src
    GLMakie.activate!() #src
    screen = display(GLMakie.Screen(focus_on_show=true), fig) #src
    wait(screen) #src
    foreach(off, (slider_listener, hover_listener, click_listener)) #src
end #src
