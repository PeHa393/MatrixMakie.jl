# # 多图层数据替换、矩阵尺寸变更与图层删除
#en # Replacing data, resizing matrices and removing layers
#
# 东堤站（East Pier）14:00 的初报中，阵风读数偏低，雨量还没传回。先画截至 14:00 的八列，再订正这格、接入晚间观测。全程保留同一个 Axis。
#en The preliminary report for East Pier at 14:00 understates the gust and has no rain reading yet. Start with the eight columns through 14:00, correct that cell and append the evening observations on the same Axis.
#
# ## 画出平均风速和吹向
#en ## Plot mean speed and downwind direction
#
# 在[快速上手](../../start/first_heatmap.md)的仓库环境里从头运行本页。`examples/coastal_wind.jl` 提供模拟记录、热图样式和三个局部图元。每列代表截至标注时刻的两小时。`value` 是平均风速，`gust` 是最大阵风，单位都是 m/s。`angle` 是箭头的弧度角，从向右开始逆时针量，表示风**吹向**哪里。
#en Run this page from the top in the [getting started environment](../../start/first_heatmap.md). The file `examples/coastal_wind.jl` provides simulated records, heatmap styling and three local glyphs. Each column covers the two hours ending at its label. Both the mean speed (`value`) and peak gust (`gust`) use m/s. The arrow points **downwind** at `angle` radians counterclockwise from the right.

using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "coastal_wind.jl"))
w = coastal_wind()
hours = 1:8
early = w.gust[:, hours]
early[3, 8] = 15.6
names = copy(w.stations.name)
names[3] = "Station 03"
D = MatrixData((value=w.speed[:, hours], gust=early, angle=w.angle[:, hours]);
    rowdata=(name=names, zone=w.stations.zone), rownames=:name, colnames=w.times[hours])
fig, ax, heat = windmap(D)
arrows = matrixplot!(heat; glyph=wind_arrow!,
    encode=(angle=c -> c.data.angle, color=c -> c.value >= 8.3 ? :white : "#075672"))
ax.title = "Coastal wind   /   Arrows point downwind"
fig
save("arrows.png", fig); # hide

# ![截至 14 时的八列平均风速，箭头从向上逐渐转向右侧，第三行暂标 Station 03](arrows.png)
#en ![Eight columns through 14:00. Arrows turn from up to right. The third row is temporarily labeled Station 03.](../../../../generated/cases/interaction/arrows.png)
#
# `windmap` 用 `MatrixLayout(D; rowgroups=:zone, rowgap=0.20)` 分开沿海和内陆站，固定 `Scale(domain=(1, 13))`，新观测不会改变旧颜色的含义。`wind_arrow!` 旋转四个顶点，再用 `Makie.poly!` 填色。深色格子改用白箭头。图元的大小以格子短边 `cs` 为单位，增加列数时箭头仍保持比例。
#en `windmap` separates coastal and inland stations with `MatrixLayout(D; rowgroups=:zone, rowgap=0.20)`. A fixed `Scale(domain=(1, 13))` keeps the colors comparable as readings arrive. `wind_arrow!` rotates four vertices and fills them with `Makie.poly!`. Dark tiles get white arrows. Sizing the arrow in units of the shorter cell dimension `cs` preserves its shape as columns are added.
#
# ## 给强阵风加环
#en ## Mark strong gusts with rings
#
# 同一份风场记录已经有 `gust`。追加图层时省略数据，就可以直接用 `c.data.gust` 筛选。橙环是用 `Makie.lines!` 画的圆周，中心留给箭头。16 m/s 是本例的筛选值。
#en The wind records already include `gust`. Omit the data argument when adding a layer to filter on `c.data.gust` directly. `Makie.lines!` draws only the circumference, leaving the center free for the arrow. We use 16 m/s as the cutoff for this example.

rings = matrixplot!(arrows; glyph=gust_ring!, mask=Where(c -> c.data.gust >= 16))
xy = cellcenter(heat, 3, 8; index=:original)
@assert cellat(rings, xy).data.gust == 15.6
ax.title = "Downwind arrows   /   Orange ring: gust ≥ 16 m/s"
nothing # hide

# ## 接入独立的雨量记录
#en ## Add a separate rain feed
#
# 雨量计单独上报每两小时的降水量，单位为 mm。把同尺寸矩阵作为第二个位置参数传入，`drops` 就有独立的数据绑定，仍沿用站名、时间和布局。初报的缺测值用 `missing` 保留，实测为零和缺测都不画水滴。
#en Rain gauges report two-hour precipitation totals in mm separately. Pass a matrix of the same size as the second positional argument to give `drops` its own data binding while sharing station labels, times and layout. Keep the missing reading as `missing`. Neither zero nor missing rain draws a drop.

rain = Matrix{Union{Missing, Float64}}(w.rain[:, hours])
rain[3, 8] = missing
wet = Where(c -> !ismissing(c.value) && c.value > 0)
drops = matrixplot!(heat, rain; glyph=rain_drop!, mask=wet)
ax.title = "Downwind arrows   /   Orange ring: gust ≥ 16 m/s   /   Blue drop: rain"
@assert cellat(heat, xy).value == 10.5 && ismissing(cellat(drops, xy).value)
fig
save("preliminary.png", fig); # hide

# ![上方两个站出现橙环，Station 03 最右格只有箭头，左邻的 12 时有蓝色水滴](preliminary.png)
#en ![Orange rings appear in the first two rows. Station 03 has a drop at noon but only an arrow at 14:00.](../../../../generated/cases/interaction/preliminary.png)
#
# ## 订正同一格的两份读数
#en ## Correct two readings in one cell
#
# 收到整张阵风订正表时，从 `arrows` 替换 `gust`，共享绑定的 `rings` 随之重算，风速和角度保留。雨量仍缺测。随后在原雨量表中补入 3.1 mm，调用 `notifydata!` 通知该绑定。
#en When the revised gust table arrives, replace `gust` through `arrows`. The shared `rings` layer updates, preserving speed and angle. Rain is still missing. Fill in 3.1 mm in the existing rain matrix and call `notifydata!` on that binding.

updatedata!(arrows; gust=w.gust[:, hours])
@assert cellat(heat, xy).data.gust == 18.2 && ismissing(cellat(drops, xy).value)
rain[3, 8] = 3.1
notifydata!(drops, :value)
@assert cellat(drops, xy).value == 3.1
@assert CartesianIndex(3, 8) in rings.encoded[].cells # hide
@assert CartesianIndex(3, 8) in drops.encoded[].cells # hide

# ## 更新站名并加高一行
#en ## Update a station label and enlarge its row
#
# 从雨量层调高第三行，再原地把临时编号改为正式站名。`rowdata=(:name,)` 指明修改过的字段。行高和标签对四层都生效。几何变化后重新取格心。
#en Increase the third row’s height through the rain layer, then replace its temporary code with the station name in place. `rowdata=(:name,)` identifies the changed field. All four layers share row heights and labels. Recompute the center after the geometry changes.

weights = ones(7)
weights[3] = 1.5
updatemeta!(drops; rowweights=weights)
names[3] = "East Pier"
notifymeta!(heat; rowdata=(:name,))
xy = cellcenter(heat, 3, 8; index=:original)
@assert cellat(drops, xy).rowname == "East Pier" && cellat(arrows, xy).rowweight == 1.5
fig
save("corrected.png", fig); # hide

# ![加高的 East Pier 行最右格同时出现橙色阵风环和蓝色水滴，白箭头仍指向右侧](corrected.png)
#en ![The enlarged East Pier row ends with a rightward white arrow, an orange gust ring and a blue drop.](../../../../generated/cases/interaction/corrected.png)
#
# ## 一次补齐晚间四列
#en ## Append four evening columns together
#
# 先暂时隐藏水滴。扩展到 22:00 时，要给每份仍在使用的绑定各选一个代表，连同新布局一起提交。`heat` 已代表风速、箭头和阵风环。隐藏的 `drops` 仍需提交十二列。这里也将行高恢复为等高。
#en Hide the drops temporarily. To extend the table through 22:00, submit one representative of every live binding together with the new layout. `heat` represents the tiles, arrows and gust rings. The hidden `drops` binding also needs twelve columns. Restore equal row heights at the same time.

Makie.update!(drops; visible=false)
day = MatrixData((value=w.speed, gust=w.gust, angle=w.angle);
    rowdata=w.stations, rownames=:name, rowweights=ones(7), colnames=w.times)
layout = MatrixLayout(day; rowgroups=:zone, rowgap=0.20)
updatedata!(heat => day, drops => w.rain; layout)
@assert matrixlayout(arrows) === matrixlayout(rings) === matrixlayout(drops) === layout
Makie.update!(drops; visible=true)
fig
save("day.png", fig); # hide
@assert cellat(drops, cellcenter(heat, 3, 8)).value == 3.1 # hide
@assert cellat(rings, cellcenter(heat, 7, 12)).colname == "22:00" # hide

# ![全天十二列观测，东堤站的橙环和水滴仍在第八列，下午的深色区逐渐移向内陆站](day.png)
#en ![A full day across twelve columns. The East Pier ring and drop remain in column eight as darker tiles reach inland stations.](../../../../generated/cases/interaction/day.png)
#
# 只提交 `heat => day` 会触发 `DimensionMismatch`。同时提交 `heat` 和 `arrows` 则重复指定同一绑定。完整替换须保留原有的矩阵名和行列字段名。结构校验失败会保留旧图，调用前已经原地改写的数组无法自动还原。
#en Passing only `heat => day` would raise `DimensionMismatch`. Passing both `heat` and `arrows` would specify one binding twice. Full replacements must keep the matrix and metadata field names. Failed structural checks preserve the previous state. They cannot undo edits already made in place.
#
# ## 隐藏和删除图层
#en ## Hide and remove layers
#
# 暂时只看风场时可以隐藏水滴。整组关闭再打开，单层开关会保留。确定不再使用雨量表后，删除水滴层。其余三层仍可查询和更新。
#en Hide the drops for a wind-only view. Toggling the whole matrix preserves each layer’s visibility. When the rain feed is no longer needed, delete its layer. The remaining three layers can still be queried and updated.

Makie.update!(drops; visible=false)
matrixvisible!(heat, false)
matrixvisible!(arrows, true)
@assert !drops.visible[]
delete!(ax, drops)
ax.title = "Downwind arrows   /   Orange ring: gust ≥ 16 m/s"
@assert cellat(rings, cellcenter(heat, 3, 8)).data.gust == 18.2
fig
save("wind_only.png", fig); # hide
#md deletematrix!(heat); # hide

# ![删除独立雨量层后，风速底色、箭头、六个阵风环及颜色条仍在](wind_only.png)
#en ![The tiles, arrows, six gust rings and colorbar remain after removal of the separate rain layer.](../../../../generated/cases/interaction/wind_only.png)
#
# 需要重新接入雨量时，用 `matrixplot!(heat, w.rain; glyph=rain_drop!, mask=wet)` 创建新层。若要清空整组，调用 `deletematrix!(heat)`。删除后不要再使用旧句柄。[下一篇](picking.md)会从全天记录独立建图，用滑块调整阈值，再单击任意站点查看曲线。
#en To reconnect the rain feed, create a new layer with `matrixplot!(heat, w.rain; glyph=rain_drop!, mask=wet)`. Use `deletematrix!(heat)` to remove the entire matrix. Discard deleted handles. The [next example](picking.md) starts afresh with the full day, adds a threshold slider and lets you click a station to see its curves.
#
# API 速查　[`MatrixData`](@ref) · [`MatrixLayout`](@ref) · [`updatedata!`](@ref) · [`notifydata!`](@ref) · [`updatemeta!`](@ref) · [`notifymeta!`](@ref) · [`matrixvisible!`](@ref) · [`deletematrix!`](@ref)
#en API reference　[`MatrixData`](@ref) · [`MatrixLayout`](@ref) · [`updatedata!`](@ref) · [`notifydata!`](@ref) · [`updatemeta!`](@ref) · [`notifymeta!`](@ref) · [`matrixvisible!`](@ref) · [`deletematrix!`](@ref)
