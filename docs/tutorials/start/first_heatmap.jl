# # 安装与第一张热图
#en # Installation and your first heatmap
#
# 这篇教程用 Julia 1.13 和 CairoMakie 将六个订单数画成一张热图，加上颜色条，最后保存为 `heatmap.png`。当前开发版请从本地源码运行。
#en Use Julia 1.13 and CairoMakie to plot six order counts, add a colorbar and save the result as `heatmap.png`. Run the development version from a local copy of the source.
#
# ## 从源码构建
#en ## Build from source
#
# 在终端中从 GitHub 克隆开发版，进入仓库目录并启动 Julia。如果已经克隆了仓库，直接在仓库根目录运行最后两条命令。
#en In a terminal, clone the development version from GitHub, enter the repository, and start Julia. If you already have a clone, run only the last two commands from the repository root.
#
# ```sh
# git clone https://github.com/PeHa393/MatrixMakie.jl.git
# cd MatrixMakie.jl
# julia --project=. -e "using Pkg; Pkg.instantiate()"
# julia --project=.
# ```
#en ```sh
#en git clone https://github.com/PeHa393/MatrixMakie.jl.git
#en cd MatrixMakie.jl
#en julia --project=. -e "using Pkg; Pkg.instantiate()"
#en julia --project=.
#en ```
#
# `Pkg.instantiate()` 会安装并预编译项目依赖，包括用于静态绘图的 CairoMakie。以后在同一目录运行 `julia --project=.` 即可。看到 `julia>` 提示符后，直接跳到「绘制第一张热图」。
#en `Pkg.instantiate()` installs and precompiles the dependencies, including CairoMakie for static plots. On later visits, run `julia --project=.` in the same directory. At the `julia>` prompt, skip ahead to “Draw your first heatmap”.
#
# ## 通过 Pkg 安装（正式版发布后）
#en ## Install with Pkg (after release)
#
# 按包名安装尚未开通。MatrixMakie 注册到 Julia 的 General 注册表后，可直接在自己的 Julia 项目中运行以下命令，跳过源码构建。
#en Installation by name is not yet available. Once MatrixMakie is registered in Julia’s General registry, you can skip the source build and run the following in your Julia project.
#
# ```julia
# using Pkg
# Pkg.add(["MatrixMakie", "CairoMakie"])
# ```
#en ```julia
#en using Pkg
#en Pkg.add(["MatrixMakie", "CairoMakie"])
#en ```
#
# ## 绘制第一张热图
#en ## Draw your first heatmap
#
# 在同一个 Julia 会话中依次运行下面的代码。矩阵 `A` 的两行依次代表北区和南区，三列依次代表第一、第二和第三季度。
#en Run the remaining code blocks in order in one Julia session. The rows of `A` represent North and South, and the columns represent Q1, Q2 and Q3.

using CairoMakie, MatrixMakie

A = [2 0 6
     1 4 3]

fig, ax, p = matrixplot(A;
    figure=(size=(620, 400),),
    legend=(values=0:6, title="Count"),
)
@assert last(content(fig[1, 2]).ticks[]) == string.(0:6) # hide
fig
nothing # hide

# `matrixplot(A)` 默认按数值给每个格子上色，坐标轴上的刻度与各行、各列的中心对齐。第一行在最上方，第一列在最左侧，和代码里的排列顺序相同。这里用 `figure` 设置了画布的宽和高。
#en By default, `matrixplot(A)` colors each cell by value and aligns the axis ticks with the centers of the rows and columns. Row 1 is at the top and column 1 is on the left, just as in the matrix literal. Here the `figure` option sets the width and height.
#
# 这一次调用返回三个对象，后面可以分别使用。
#en The call gives you three objects to work with.
#
# - `fig` 是整张画布（`Figure`），保存图片时用它。
# - `ax` 是画布左上方的坐标轴（`Axis`），负责显示刻度和坐标范围。
# - `p` 是热图图层（`MatrixPlot`），记录了数据和数值到颜色的映射。
#en - `fig` is the whole figure (`Figure`). Pass it to `save` to export the plot.
#en - `ax` is the axis (`Axis`) in the top left of the figure. It controls ticks and limits.
#en - `p` is the heatmap layer (`MatrixPlot`). It holds the data and the mapping from values to colors.
#
# ## 添加颜色条
#en ## Add a colorbar
#
# 上面的 `legend` 让 `matrixplot` 在绘制热图时一起加上颜色条。热图占据 `fig[1, 1]`，颜色条自动放在右侧的 `fig[1, 2]`，沿用图层 `p` 的色板和映射。`values=0:6` 逐个标出从 0 到 6 的订单数，`title="Count"` 设置颜色条标题。
#en The `legend` option adds a colorbar when `matrixplot` draws the heatmap. The heatmap occupies `fig[1, 1]` and the colorbar goes to its right in `fig[1, 2]`, using the palette and mapping from layer `p`. Set `values=0:6` to mark each order count from 0 to 6 and `title="Count"` to label the bar.
#
# ![两行三列的热图，第一行第二列为深紫色，第三列为亮黄色，右侧颜色条从 0 到 6](heatmap.png)
#en ![A two-by-three heatmap with a dark purple cell in row 1, column 2, a bright yellow cell in row 1, column 3 and a colorbar from 0 to 6](../../../generated/start/heatmap.png)
#
# 对照右侧的颜色条，`A[1, 2]` 的 0 对应深紫色，`A[1, 3]` 的 6 对应亮黄色。`A[2, 3]` 的 3 正好落在默认色板 `:viridis` 的中点。
#en Read the top row against the colorbar. The 0 in `A[1, 2]` is dark purple and the 6 in `A[1, 3]` is bright yellow. The 3 in `A[2, 3]` falls halfway along the default `:viridis` palette.
#
# ## 保存图片
#en ## Save the figure
#
# 支持图像预览的环境会在求值 `fig` 时显示图片。在普通终端里，可以直接打开下面保存的 PNG 文件。用 `pwd()` 查看文件所在的工作目录。
#en In an environment with inline graphics, evaluating `fig` displays the plot. In a terminal, open the saved PNG to see the result. Use `pwd()` to find the working directory.

save("heatmap.png", fig)
@assert isfile("heatmap.png") # hide

# 保存 `fig` 会把热图和颜色条一起写入文件。需要矢量图时，把文件名改为 `"heatmap.pdf"` 或 `"heatmap.svg"` 即可。
#en Saving `fig` includes both the heatmap and the colorbar. For vector output, change the filename to `"heatmap.pdf"` or `"heatmap.svg"`.
#
# 下一篇[从计数到气泡图](../bubbles.md)用同一份矩阵演示怎样用计数控制气泡的面积和颜色。
#en Next, [From counts to bubbles](../bubbles.md) uses the same matrix to map counts to bubble area and color.
