# # 图元与映射
#en # Glyphs and mappings
#
# 一格里画什么，由 `glyph` 决定。哪些格子参与绘制，看 `mask`。每个气泡有多大、每根柱子朝哪边、每个数字是什么颜色，都可以通过 `encode` 从数据中取值。
#en Choose what to draw with `glyph` and which cells to draw with `mask`. Use `encode` to derive bubble sizes, bar directions and label colors from data.
#
# 从图鉴选一种表达方式，或点击成图查看对应代码。每篇可在[快速上手](../start/first_heatmap.md)的环境中独立运行。示例使用模拟数据，覆盖站点观测、班次运量、销售目标和服务延迟等场景。
#en Start with the glyph guide or choose a plot below to see its code. Each page runs independently in the [getting started environment](../start/first_heatmap.md). Simulated examples cover station readings, passenger loads, sales targets and service latencies.
#
# ```@raw html
# <div class="start-plots glyph-plots">
#   <a href="../builtin_glyphs.html"><img src="../atlas.png" alt="同一列数值分别画成八种内置图元">图元选型图鉴</a>
#   <a href="./glyphs/masks.html"><img src="./glyphs/masks.png" alt="传感器相关矩阵上三角标数值，下三角画气泡">选择单元格</a>
#   <a href="./glyphs/encoding.html"><img src="./glyphs/occupancy.png" alt="气泡面积表示载客率，颜色表示晚点分钟数">从数据到图元参数</a>
#   <a href="./glyphs/scales.html"><img src="./glyphs/shared.png" alt="门店的实际销量和目标圈共用尺度">连续、分类与分箱尺度</a>
#   <a href="./glyphs/units.html"><img src="./glyphs/units.png" alt="产线进度轨道随班次宽度伸缩">局部坐标与尺寸</a>
#   <a href="./glyphs/styles.html"><img src="./glyphs/styles.png" alt="气泡内外分别表示温差与有效观测天数">颜色、样式与缺失值</a>
#   <a href="./glyphs/tiles.html"><img src="./glyphs/tiles.png" alt="八站月均温叠加一位小数的标签">色块与文字</a>
#   <a href="./glyphs/markers.html"><img src="./glyphs/wind.png" alt="三角方向表示气流去向，颜色表示风速">气泡与标记</a>
#   <a href="./glyphs/bars.html"><img src="./glyphs/bars.png" alt="正负柱形表示仓库每月净入库量">柱形与棒棒糖</a>
#   <a href="./glyphs/sectors.html"><img src="./glyphs/sectors.png" alt="扇形显示共享单车在架比例">扇形与仪表盘</a>
#   <a href="./glyphs/custom_glyphs.html"><img src="./glyphs/drops.png" alt="贝塞尔水滴显示中位降水量">自定义图元</a>
#   <a href="./glyphs/custom_scales.html"><img src="./glyphs/rank.png" alt="服务响应延迟按经验排名着色">自定义尺度</a>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots glyph-plots">
#en   <a href="../builtin_glyphs.html"><img src="../../../generated/atlas.png" alt="One series shown with all eight built-in glyphs">Choosing a glyph</a>
#en   <a href="./glyphs/masks.html"><img src="../../../generated/guide/glyphs/masks.png" alt="Sensor correlations as numbers above and bubbles below the diagonal">Selecting cells</a>
#en   <a href="./glyphs/encoding.html"><img src="../../../generated/guide/glyphs/occupancy.png" alt="Bus occupancy by area and delay by color">Mapping data to glyph parameters</a>
#en   <a href="./glyphs/scales.html"><img src="../../../generated/guide/glyphs/shared.png" alt="Sales and target rings with a shared scale">Continuous, categorical and binned scales</a>
#en   <a href="./glyphs/units.html"><img src="../../../generated/guide/glyphs/units.png" alt="Runtime tracks scale with shift length">Local coordinates and sizes</a>
#en   <a href="./glyphs/styles.html"><img src="../../../generated/guide/glyphs/styles.png" alt="Temperature anomalies and coverage on separate palettes">Colors, styles and missing values</a>
#en   <a href="./glyphs/tiles.html"><img src="../../../generated/guide/glyphs/tiles.png" alt="Monthly temperatures labeled to one decimal place">Tiles and text</a>
#en   <a href="./glyphs/markers.html"><img src="../../../generated/guide/glyphs/wind.png" alt="Oriented triangles show wind direction and speed">Bubbles and markers</a>
#en   <a href="./glyphs/bars.html"><img src="../../../generated/guide/glyphs/bars.png" alt="Signed monthly pallet flows by depot">Bars and lollipops</a>
#en   <a href="./glyphs/sectors.html"><img src="../../../generated/guide/glyphs/sectors.png" alt="Sectors show the fraction of occupied bike docks">Sectors and dials</a>
#en   <a href="./glyphs/custom_glyphs.html"><img src="../../../generated/guide/glyphs/drops.png" alt="Bézier drops show median precipitation">Custom glyphs</a>
#en   <a href="./glyphs/custom_scales.html"><img src="../../../generated/guide/glyphs/rank.png" alt="Service latencies colored by empirical rank">Custom scales</a>
#en </div>
#en ```
#
# ## 先试一次映射
#en ## Try a mapping
#
# 8 条配送线路各有 12 个月的准时率。用扇形的填充比例表示准时率，低于 90% 的月份涂成橙色。第二层只给低于 80% 的月份加星号。
#en Compare monthly on-time rates for 8 delivery routes. Fill each sector in proportion to its rate. Orange means below 90%. A second layer adds stars only below 80%.

using CairoMakie, MatrixMakie, Random

months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
rng = Xoshiro(326)
rates = round.(clamp.(0.92 .+ 0.08 .* randn(rng, 8, 12), 0, 1); digits=2)
D = MatrixData(rates; rownames=string.("Route ", 1:8), colnames=months)
fig, ax, p = matrixplot(D; glyph=Sector(),
    encode=(fraction=c -> c.value, color=:value => Bins([0.9], [:darkorange3, :teal])),
    gridvisible=true, gridcolor=:gray90, axis=(xaxisposition=:top,),
    figure=(size=(810, 455),))
stars = matrixplot!(p; glyph=Marker(:star5), mask=Where(c -> c.value < 0.8),
                    encode=(size=0.31cs, color=:midnightblue))
@assert any(<(0.8), rates) && any(>=(0.9), rates) # hide
fig
save("routes.png", fig); # hide

# ![八条线路的月准时率，橙色扇形中的深蓝色星号标出不足八成的月份](routes.png)
#en ![Monthly on-time rates for eight routes. Dark stars flag rates below 80%.](../../../generated/guide/routes.png)
#
# 可以先改 `Bins` 的分界值，观察哪些扇形变色，再改 `Where` 的条件，观察星号出现在哪里。扇形的填充比例始终由原始准时率决定。需要重排行列或设置分块时，见[布局、网格与坐标轴](axes.md)。按块选框见[分块查询](axes/blocks.md)。
#en Change the `Bins` threshold to see which fills change color. Then change the `Where` condition to move the stars. The raw on-time rate still controls the fill fraction. For reordering and grouping, see [Layout, grids and axes](axes.md). For outlines see [block queries](axes/blocks.md).
