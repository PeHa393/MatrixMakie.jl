---
---



# 安装与第一张热图 {#安装与第一张热图}

这篇教程用 Julia 1.13 和 CairoMakie 将六个订单数画成一张热图，加上颜色条，最后保存为 `heatmap.png`。当前开发版请从本地源码运行。

## 从源码构建 {#从源码构建}

在包含 `Project.toml` 和 `src/MatrixMakie.jl` 的仓库根目录打开终端，依次执行以下两行命令。

```sh
julia --project=. -e "using Pkg; Pkg.instantiate()"
julia --project=.
```


第一行安装项目依赖并预编译，依赖中已经包含用于静态绘图的 CairoMakie。以后在同一目录执行第二行即可。看到 `julia>` 提示符后，直接跳到「绘制第一张热图」。

## 通过 Pkg 安装（正式版发布后） {#通过-Pkg-安装（正式版发布后）}

正式版注册到 Julia 的 General 注册表后，可直接在自己的 Julia 项目中运行以下命令，跳过源码构建。

```julia
using Pkg
Pkg.add(["MatrixMakie", "CairoMakie"])
```


## 绘制第一张热图 {#绘制第一张热图}

在同一个 Julia 会话中依次运行下面的代码。矩阵 `A` 的两行依次代表北区和南区，三列依次代表第一、第二和第三季度。

```julia
using CairoMakie, MatrixMakie

A = [2 0 6
     1 4 3]

fig, ax, p = matrixplot(A;
    figure=(size=(620, 400),),
    legend=(values=0:6, title="Count"),
)
fig
```


`matrixplot(A)` 默认按数值给每个格子上色，坐标轴上的刻度与各行、各列的中心对齐。第一行在最上方，第一列在最左侧，和代码里的排列顺序相同。这里用 `figure` 设置了画布的宽和高。

这一次调用返回三个对象，后面可以分别使用。
- `fig` 是整张画布（`Figure`），保存图片时用它。
    
- `ax` 是画布左上方的坐标轴（`Axis`），负责显示刻度和坐标范围。
    
- `p` 是热图图层（`MatrixPlot`），记录了数据和数值到颜色的映射。
    

## 添加颜色条 {#添加颜色条}

上面的 `legend` 让 `matrixplot` 在绘制热图时一起加上颜色条。热图占据 `fig[1, 1]`，颜色条自动放在右侧的 `fig[1, 2]`，沿用图层 `p` 的色板和映射。`values=0:6` 逐个标出从 0 到 6 的订单数，`title="Count"` 设置颜色条标题。


![两行三列的热图，第一行第二列为深紫色，第三列为亮黄色，右侧颜色条从 0 到 6](heatmap.png)


对照右侧的颜色条，`A[1, 2]` 的 0 对应深紫色，`A[1, 3]` 的 6 对应亮黄色。`A[2, 3]` 的 3 正好落在默认色板 `:viridis` 的中点。

## 保存图片 {#保存图片}

支持图像预览的环境会在求值 `fig` 时显示图片。在普通终端里，可以直接打开下面保存的 PNG 文件。用 `pwd()` 查看文件所在的工作目录。

```julia
save("heatmap.png", fig)
```


保存 `fig` 会把热图和颜色条一起写入文件。需要矢量图时，把文件名改为 `"heatmap.pdf"` 或 `"heatmap.svg"` 即可。

下一篇[从计数到气泡图](../bubbles.md)用同一份矩阵演示怎样用计数控制气泡的面积和颜色。
