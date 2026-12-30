# # 更新与交互
#en # Updates and interaction
#
# 东堤站（East Pier）14:00 的平均风速是 **10.5 m/s**。为什么这格既有橙环又有水滴？把阵风阈值从 16 调到 19 m/s 后，原来画环的地方还能点到什么？
#en At 14:00 the mean wind speed at East Pier was **10.5 m/s**. Why does the cell have both an orange ring and a drop? Raise the gust cutoff from 16 to 19 m/s. What can you click where the ring used to be?
#
# 两篇共用七个站点的模拟记录，沿着第三行第八列观察数据与图层的变化。点击成图跳到相应步骤。每篇都能在[快速上手](../start/first_heatmap.md)的仓库环境里独立运行，篇内代码请从上到下执行。网页展示静态结果，第二篇另附 GLMakie 桌面运行命令。
#en Follow row three, column eight through two examples using the same simulated observations from seven stations. Select a plot to go to a step. Each page runs independently in the [getting started environment](../start/first_heatmap.md). Run its blocks in order. The pages show static results. The second also includes a command to run the GLMakie desktop version.
#
# ```@raw html
# <div class="start-plots glyph-plots">
#   <a href="./interaction/layers.html"><img src="./interaction/arrows.png" alt="截至下午两点的八列平均风速和吹向箭头">从平均风速叠加风向</a>
#   <a href="./interaction/layers.html#一次补齐晚间四列"><img src="./interaction/day.png" alt="全天十二列风速数据上叠加阵风环和雨滴">订正观测并扩展到全天</a>
#   <a href="./interaction/picking.html"><img src="./interaction/slider.png" alt="滑块将阵风阈值设为每秒十六米，图中有六个橙环">用滑块筛选强阵风</a>
#   <a href="./interaction/picking.html#展开所选站点的全天曲线"><img src="./interaction/station.png" alt="风场矩阵下方是与各列对齐的东堤站平均风速和阵风曲线">点选图元和联动站点曲线</a>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots glyph-plots">
#en   <a href="./interaction/layers.html"><img src="../../../generated/cases/interaction/arrows.png" alt="Mean wind speed and downwind arrows through 14:00">Add direction to mean speed</a>
#en   <a href="./interaction/layers.html#Append-four-evening-columns-together"><img src="../../../generated/cases/interaction/day.png" alt="Gust rings and rain drops over twelve columns of wind observations">Correct readings and complete the day</a>
#en   <a href="./interaction/picking.html"><img src="../../../generated/cases/interaction/slider.png" alt="Six orange rings with the gust slider at 16 m/s">Filter gusts with a slider</a>
#en   <a href="./interaction/picking.html#Plot-the-selected-station"><img src="../../../generated/cases/interaction/station.png" alt="East Pier mean speed and gust curves aligned with the columns of the wind matrix">Pick a glyph and plot the station</a>
#en </div>
#en ```
#
# ## 先沿着东堤站读一天的风速
#en ## Read a day at East Pier
#
# `examples/coastal_wind.jl` 提供两小时一次的模拟观测。先取第三行的平均风速，保留矩阵的两个维度。每个标签表示两小时观测时段的结束时间。
#en `examples/coastal_wind.jl` supplies simulated observations at two-hour intervals. Start with mean speed in the third row, preserving both matrix dimensions. Each label marks the end of a two-hour interval.

using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "coastal_wind.jl"))
w = coastal_wind()
D = MatrixData(w.speed[3:3, :]; rownames=w.stations.name[3:3], colnames=w.times)
fig, ax, heat = matrixplot(D; encode=(color=:value => Scale(domain=(1, 13)),),
    colormap=["#F5FAFB", "#D5F3F2", "#8ADDD9", "#36B0B4", "#147A91", "#124565"],
    gridvisible=true, gridcolor=:white, gridwidth=2,
    axis=(xaxisposition=:top, xticksvisible=false, yticksvisible=false,
          xticklabelsize=14, title="Mean wind speed (m/s)", titlealign=:left),
    figure=(size=(960, 145),))
hidespines!(ax)
matrixplot!(heat; glyph=NumberGlyph(), encode=(text=c -> string(c.value),
    color=c -> c.value >= 8.3 ? :white : "#075672", fontsize=16))
@assert cellat(heat, cellcenter(heat, 1, 8)).value == 10.5
@assert (w.gust[3, 8], w.rain[3, 8]) == (18.2, 3.1) # hide
fig
save("east_pier.png", fig); # hide
#md deletematrix!(heat); # hide

# ![东堤站从零点到二十二点的平均风速，14 时一格标着 10.5](east_pier.png)
#en ![Mean speeds at East Pier from midnight to 22:00. The 14:00 cell reads 10.5.](../../../generated/cases/east_pier.png)
#
# 第八格还对应两台仪器的其他读数。把下表的初报订正后，就能读懂全天图里这格的三个标记。
#en Two instruments contribute more readings to the eighth cell. Compare the initial report with the corrected values to read the symbols in the full-day plot.
#
# | 截至 14:00 的观测 | 初报 | 订正后 | 看图时找哪里 |
# |:---|---:|---:|:---|
# | 平均风速 | 10.5 m/s | 10.5 m/s | 底色，箭头指向风吹去的方向 |
# | 最大阵风 | 15.6 m/s | 18.2 m/s | 达到 16 m/s 才画橙环 |
# | 降雨量 | 缺测 | 3.1 mm | 有降雨时在右下角画水滴 |
#en | Observation ending at 14:00 | Initial | Corrected | Visual cue |
#en |:---|---:|---:|:---|
#en | Mean speed | 10.5 m/s | 10.5 m/s | Tile color, with an arrow pointing downwind |
#en | Peak gust | 15.6 m/s | 18.2 m/s | Orange ring at or above 16 m/s |
#en | Rainfall | Missing | 3.1 mm | Drop at lower right when rain is positive |
#
# 从[订正两份观测](interaction/layers.md)开始，或直接打开[动态阈值与拾取](interaction/picking.md)体验鼠标操作。
#en Start by [correcting both feeds](interaction/layers.md) or go straight to [thresholds and picking](interaction/picking.md) to explore the desktop interactions.
