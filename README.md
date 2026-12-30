> [!WARNING]
> 当前版本为测试版，后续更新可能引入不可预见的破坏性改动。

# MatrixMakie.jl

[![Build Status](https://github.com/Peter/MatrixMakie.jl/actions/workflows/CI.yml/badge.svg?branch=master)](https://github.com/Peter/MatrixMakie.jl/actions/workflows/CI.yml?query=branch%3Amaster)

MatrixMakie 是基于 Makie 的 Julia 矩阵可视化包，支持方阵、矩形矩阵和稀疏矩阵。调用 `matrixplot(A)` 就能画出热图。想在一格里展示多个变量，可以用气泡大小表示样本量，用颜色表示均值，再叠加文字标出具体数值。

## 安装

请使用 Julia 1.13 或更高的 1.x 版本。克隆或下载本仓库后，在包含 `Project.toml` 的仓库根目录运行以下命令。

```sh
julia --project=. -e "using Pkg; Pkg.instantiate()"
julia --project=.
```

第一条命令安装项目依赖，包括绘制静态图片的 CairoMakie。以后在同一目录运行第二条命令即可启动 Julia。

## 快速上手

下面用椭圆画一个 5 × 5 的相关矩阵。蓝色椭圆向右上倾斜，表示正相关。红色椭圆向右下倾斜，表示负相关。椭圆越细长，相关性越强。

<p align="center">
  <img src="assets/ellipses.png" width="500" alt="A 到 E 的相关矩阵，椭圆越细长表示相关性越强。下方横排九个图例样本，从 −1 的红色椭圆过渡到 1 的蓝色椭圆。">
</p>

对照图例看第一行，A 与 B 的相关系数为 0.75，A 与 C 为 −0.5，A 与 D 之间的灰色圆表示相关系数为 0。在 Julia 提示符下运行以下代码即可复现这张图。

```julia
using CairoMakie, MatrixMakie

R = [ 1.00  0.75 -0.50  0.00  0.50
      0.75  1.00 -0.25  0.50  0.25
     -0.50 -0.25  1.00  0.25 -0.75
      0.00  0.50  0.25  1.00 -0.50
      0.50  0.25 -0.75 -0.50  1.00]
vars = ["A", "B", "C", "D", "E"]
D = MatrixData(R; rownames=vars, colnames=vars)

diameters(r) = (0.65 + 0.5r, 0.65 - 0.5r)
fig, ax, p = matrixplot(D;
    glyph=Marker(Makie.Circle),
    encode=(size=c -> diameters(c.value), rotation=π/4,
            color=:value => Scale(domain=(-1, 1))),
    colormap=["#C54131", "#E2E7EC", "#126090"],
    gridvisible=true, gridwidth=1,
    axis=(aspect=DataAspect(), xaxisposition=:top),
    figure=(size=(500, 580),))
hidespines!(ax)
key = matrixlegend(fig[2, 1], p, :value;
    values=-1:0.25:1, vertical=false, cellsize=40, gap=10)
fig
```

在支持图片预览的环境中，最后一行会显示图像。在终端中可以用 `save("ellipses.png", fig)` 将矩阵和图例一起保存到当前目录。

## 核心概念

### 网格系统

`MatrixLayout` 决定每个格子的位置和大小。调整[行列布局](docs/tutorials/guide/axes/layout.jl)可以改变顺序、行高和列宽，也可以在分块之间留出间隙。`gridvisible=true` 沿格子边界画线。用 `matrixplot!` 在 `p` 上叠加的图层共用一套网格，可用 `matrixgrid!` 统一调整。

### 坐标轴

`matrixplot` 返回图 `fig`、Makie 原生坐标轴 `ax` 和矩阵图层 `p`。行列标签默认对准格子中心。上例用 `DataAspect()` 保持横纵单位等长，用 `xaxisposition=:top` 把列名放在上方。还可以[链接边缘坐标轴](docs/tutorials/guide/axes/marginals.jl)，让行列统计图与矩阵对齐。

### 图元

`glyph` 决定每格画什么。上例用 `Marker(Makie.Circle)` 画椭圆，`diameters(r)` 给出旋转前的宽和高，单位是格子的短边。可以在[图元图鉴](docs/tutorials/builtin_glyphs.jl)中比较八种[内置图元](notebooks/reference/L4-图元.md#5-内置图元与通用-marker)，也可以用局部坐标[自定义图元](docs/tutorials/guide/glyphs/custom_glyphs.jl)。

### 映射

`encode` 指定[数据如何变成图元参数](docs/tutorials/guide/glyphs/encoding.jl)。上例中，`c.value` 是当前格子的相关系数。它决定椭圆的宽和高，也通过 `Scale(domain=(-1, 1))` 映射到色板。所有椭圆都旋转 45°。

### 图例

`matrixlegend` 复用图层 `p` 的映射，为 `values` 中的每个相关系数计算椭圆的形状和颜色。`fig[2, 1]` 把图例放在矩阵下方，`vertical=false` 让九个样本横向排列。只想说明大小、形状或角度时，可以选用[图例预设](docs/tutorials/guide/legend_presets/gallery.jl)。
