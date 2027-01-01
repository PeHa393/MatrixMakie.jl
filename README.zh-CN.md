<p align="center">
  <img src="docs/img/main@2x.png" width="600" alt="MatrixMakie.jl">
</p>

<p align="center">
  <a href="README.md">English</a> · <strong>简体中文</strong> · <a href="https://peha393.github.io/MatrixMakie.jl/zh/">中文文档</a>
</p>

# MatrixMakie.jl

[![Build Status](https://github.com/PeHa393/MatrixMakie.jl/actions/workflows/CI.yml/badge.svg?branch=master)](https://github.com/PeHa393/MatrixMakie.jl/actions/workflows/CI.yml?query=branch%3Amaster)
[![测试覆盖率](https://codecov.io/gh/PeHa393/MatrixMakie.jl/branch/master/graph/badge.svg)](https://codecov.io/gh/PeHa393/MatrixMakie.jl)

MatrixMakie 是基于 Makie 的 Julia 矩阵可视化包，支持方阵、矩形矩阵和稀疏矩阵。调用 `matrixplot(A)` 就能画出热图。想在一格里展示多个变量，可以用气泡大小表示样本量，用颜色表示均值，再叠加文字标出具体数值。

> [!WARNING]
> 当前版本为测试版，后续更新可能引入不可预见的破坏性改动。

## 安装

请使用 Julia 1.13 或更高的 1.x 版本。Makie 绘图后端需按需安装。快速入门使用 CairoMakie 绘制静态图片。需要桌面交互窗口时，在同一环境中运行 `Pkg.add("GLMakie")`。

### 通过 Pkg.add 按包名安装（尚未开通）

MatrixMakie 注册到 Julia 的 General 注册表后，即可在 Julia 中运行以下命令。

```julia
using Pkg
Pkg.add("MatrixMakie")
Pkg.add("CairoMakie")  # 用于快速入门
```

### 从 GitHub 克隆（当前可用）

在终端中克隆开发版，并用独立的示例环境启动 Julia。

```sh
git clone https://github.com/PeHa393/MatrixMakie.jl.git
cd MatrixMakie.jl
julia --project=../matrix-demo
```

在 Julia 提示符下关联本地源码并安装绘图后端。

```julia
using Pkg
Pkg.develop(path=".")
Pkg.add("CairoMakie")
```

以后在 `MatrixMakie.jl` 目录中运行 `julia --project=../matrix-demo` 即可。

## 快速上手

<table>
<tr>
<td width="55%" valign="middle">

这个 5 × 5 的矩阵用椭圆表示变量之间的相关性。

蓝色椭圆向右上倾斜，表示正相关。红色椭圆向右下倾斜，表示负相关。椭圆越细长，相关性越强。

对照下方图例看第一行，A 与 B 的相关系数为 0.75，A 与 C 为 −0.5，A 与 D 之间的灰色圆表示相关系数为 0。

</td>
<td width="45%" align="center" valign="middle">
  <a href="assets/ellipses.png"><img src="assets/ellipses.png" width="100%" alt="A 到 E 的相关矩阵，椭圆越细长表示相关性越强。下方横排九个图例样本，从 −1 的红色椭圆过渡到 1 的蓝色椭圆。"></a>
</td>
</tr>
</table>

在 Julia 提示符下运行以下代码即可复现这张图。

```julia
using CairoMakie, MatrixMakie

R = [ 1.00  0.75 -0.50  0.00  0.50
      0.75  1.00 -0.25  0.50  0.25
     -0.50 -0.25  1.00  0.25 -0.75
      0.00  0.50  0.25  1.00 -0.50
      0.50  0.25 -0.75 -0.50  1.00]
vars = ["A", "B", "C", "D", "E"]
D = MatrixData(R; rownames=vars, colnames=vars)

diameters(r) = (0.65 + 0.5 * abs(r), 0.65 - 0.5 * abs(r))
fig, ax, p = matrixplot(D;
    glyph=Marker(Makie.Circle),
    encode=(size=c -> diameters(c.value),
            rotation=c -> sign(c.value) * π/4,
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

点击配图查看原图，点击正文中的教程链接查看 Julia 示例。

### 网格系统与分块

<table>
<tr>
<td width="55%" valign="middle">

`MatrixLayout` 决定每个格子的位置和大小。调整[行列布局](docs/tutorials/guide/axes/layout.jl)可以改变顺序、行高和列宽，也可以在分块之间留出间隙。`gridvisible=true` 沿格子边界画线。用 `matrixplot!` 在 `p` 上叠加的图层[共用一套网格](docs/tutorials/guide/axes/grid.jl)，可用 `matrixgrid!` 统一调整。

`MatrixLayout` 按显示顺序把相邻且同组的行或列合成行块或列块。行块从上往下编号，列块从左往右编号。右图中，浅灰线分隔单元格，右上角的深蓝框标出第 1 个行块与第 2 个列块的交叉区域。

</td>
<td width="45%" align="center" valign="middle">
  <a href="assets/grid.png"><img src="assets/grid.png" width="100%" alt="8 行 10 列的气泡矩阵，浅灰格线分隔单元格，深蓝边框围出四个块。"></a>
</td>
</tr>
</table>

回到快速上手的相关矩阵，令 `g = [1, 1, 2, 2, 2]`，用 `L = MatrixLayout(D; rowgroups=g, colgroups=g)` 就能把矩阵分成四块。`rowblocks(L)` 和 `colblocks(L)` 分别列出行块和列块。`matrixblocks(L)[1, 2]` 取出右上块，覆盖 A、B 两行与 C、D、E 三列。可以[只给对角块加框](docs/tutorials/guide/axes/blocks.jl)，也可以用 `rowgap` 和 `colgap` 设置[块间距](docs/tutorials/guide/axes/gaps.jl)。

### 坐标轴

<table>
<tr>
<td width="55%" valign="middle">

`matrixplot` 返回图 `fig`、Makie 原生坐标轴 `ax` 和矩阵图层 `p`。行列标签默认对准格子中心。用 `DataAspect()` 保持横纵单位等长，用 `xaxisposition=:top` 把列名放在上方。

还可以[链接边缘坐标轴](docs/tutorials/guide/axes/marginals.jl)，让行列统计图与矩阵对齐。沿列向上读均值，沿行向右看取值分布。

</td>
<td width="45%" align="center" valign="middle">
  <a href="assets/marginals.png"><img src="assets/marginals.png" width="100%" alt="矩阵上方的十个均值点分别对准列中心，右侧的八条密度曲线分别对准行中心。"></a>
</td>
</tr>
</table>

### 图元

`glyph` 决定每格画什么。快速上手用 `Marker(Makie.Circle)` 画椭圆，`diameters(r)` 给出旋转前的宽和高，单位是格子的短边。可以在[图元图鉴](docs/tutorials/builtin_glyphs.jl)中比较八种内置图元，也可以用局部坐标[自定义图元](docs/tutorials/guide/glyphs/custom_glyphs.jl)。

<p align="center">
  <a href="assets/atlas.png"><img src="assets/atlas.png" width="720" alt="从 −1 到 1 的数值分别画成色块、文字、气泡、标记、扇形、柱形、棒棒糖和仪表盘。"></a><br>
  <em>沿同一列向下看，比较八种图元如何表示同一个数值。</em>
</p>

### 映射

<table>
<tr>
<td width="55%" valign="middle">

`encode` 指定[数据如何变成图元参数](docs/tutorials/guide/glyphs/encoding.jl)。在相关矩阵中，`c.value` 是当前格子的相关系数。`size` 用绝对值控制椭圆的宽和高，`rotation` 用符号决定角度（正相关 +45°，负相关 −45°），`color` 通过 `Scale(domain=(-1, 1))` 把原值映射到色板。相关系数为零时，宽高相等，画出一个圆。

[风雨观测示例](docs/tutorials/cases/interaction/layers.jl)把多个变量叠加在同一格里。底色表示平均风速，箭头指向风吹去的方向，橙环标出阵风达到 16 m/s 的时段，蓝色水滴表示降雨。

</td>
<td width="45%" align="center" valign="middle">
  <a href="assets/corrected.png"><img src="assets/corrected.png" width="100%" alt="七个气象站的风雨观测矩阵。东堤站 14 时的格子里，白色箭头向右，外有橙环，右下角有蓝色水滴。"></a>
</td>
</tr>
</table>

### 图例

`matrixlegend` 复用图层 `p` 的映射。在快速上手的例子中，它为 `values` 中的每个相关系数计算椭圆的形状和颜色。`fig[2, 1]` 把图例放在矩阵下方，`vertical=false` 让九个样本横向排列。只想说明大小、形状或角度时，可以选用[图例预设](docs/tutorials/guide/legend_presets/gallery.jl)。

<p align="center">
  <a href="assets/legend-presets.png"><img src="assets/legend-presets.png" width="620" alt="八种图元的单元格、默认图例和自定义图例逐行对照，第一行将图例中的实心气泡改为空心圆。"></a><br>
  <em>从左到右依次是图元名称、矩阵单元格、默认图例和调整后的图例。</em>
</p>
