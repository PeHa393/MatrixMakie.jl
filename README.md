<p align="center">
  <img src="docs/img/main@2x.png" width="600" alt="MatrixMakie.jl">
</p>

<p align="center">
  <strong>English</strong> · <a href="README.zh-CN.md">简体中文</a> · <a href="https://peha393.github.io/MatrixMakie.jl/">Documentation</a>
</p>

# MatrixMakie.jl

[![Build Status](https://github.com/PeHa393/MatrixMakie.jl/actions/workflows/CI.yml/badge.svg?branch=master)](https://github.com/PeHa393/MatrixMakie.jl/actions/workflows/CI.yml?query=branch%3Amaster)
[![Coverage](https://codecov.io/gh/PeHa393/MatrixMakie.jl/branch/master/graph/badge.svg)](https://codecov.io/gh/PeHa393/MatrixMakie.jl)

MatrixMakie is a Julia package for visualizing square, rectangular, and sparse matrices with Makie. Start with `matrixplot(A)` for a heatmap. To show several variables in each cell, size a bubble by sample count, color it by the mean, and overlay the exact value as text.

> [!WARNING]
> This package is in beta. Future updates may introduce breaking changes.

## Installation

Use Julia 1.13 or a later 1.x release. Choose a Makie backend separately. The quick start uses CairoMakie for static figures. For interactive desktop windows, run `Pkg.add("GLMakie")` in the same environment.

### Install by name with Pkg.add (not yet available)

Once MatrixMakie is registered in Julia’s General registry, run these commands in Julia.

```julia
using Pkg
Pkg.add("MatrixMakie")
Pkg.add("CairoMakie")  # For the quick start
```

### Clone from GitHub (available now)

Clone the development version and start Julia with a separate environment for the examples.

```sh
git clone https://github.com/PeHa393/MatrixMakie.jl.git
cd MatrixMakie.jl
julia --project=../matrix-demo
```

At the Julia prompt, link the local checkout and install the backend.

```julia
using Pkg
Pkg.develop(path=".")
Pkg.add("CairoMakie")
```

For later sessions, run `julia --project=../matrix-demo` from the `MatrixMakie.jl` directory.

## Quick start

<table>
<tr>
<td width="55%" valign="middle">

Each ellipse in this 5 × 5 matrix shows the correlation between two variables.

Blue ellipses slope upward to the right for positive correlations. Red ellipses slope downward for negative correlations. The narrower the ellipse, the stronger the correlation.

Compare the first row with the legend below the plot. A and B have a correlation of 0.75, while A and C have a correlation of −0.5. The gray circle at A and D indicates zero correlation.

</td>
<td width="45%" align="center" valign="middle">
  <a href="assets/ellipses.png"><img src="assets/ellipses.png" width="100%" alt="Correlation matrix for A through E. Nine legend samples range from a red ellipse at −1 through a gray circle at zero to a blue ellipse at 1."></a>
</td>
</tr>
</table>

Run the following code at the Julia prompt to reproduce the figure.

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

In an environment with inline graphics, the last line displays the figure. In a terminal, run `save("ellipses.png", fig)` to save the matrix and legend together in the current directory.

## Core concepts

Select any figure to view it at full size. The tutorial links open Julia examples.

### Grids and blocks

<table>
<tr>
<td width="55%" valign="middle">

`MatrixLayout` sets the position and size of each cell. Adjust the [row and column layout](docs/tutorials/guide/axes/layout.jl) to reorder cells, vary row heights and column widths, or leave gaps between blocks. Set `gridvisible=true` to draw cell boundaries. Layers added to `p` with `matrixplot!` [share a grid](docs/tutorials/guide/axes/grid.jl) that you can style with `matrixgrid!`.

In display order, consecutive rows or columns in the same group form a block. Row blocks are numbered from top to bottom and column blocks from left to right. In the figure, light gray lines separate cells. The dark blue outline at the upper right marks the intersection of row block 1 and column block 2.

</td>
<td width="45%" align="center" valign="middle">
  <a href="assets/grid.png"><img src="assets/grid.png" width="100%" alt="An 8 × 10 bubble matrix with light gray cell boundaries and four dark blue block outlines."></a>
</td>
</tr>
</table>

To divide the quick-start matrix into four blocks, set `g = [1, 1, 2, 2, 2]` and create `L = MatrixLayout(D; rowgroups=g, colgroups=g)`. Use `rowblocks(L)` and `colblocks(L)` to list the blocks along each axis. `matrixblocks(L)[1, 2]` selects the upper-right block, spanning rows A and B and columns C, D, and E. You can [outline only the diagonal blocks](docs/tutorials/guide/axes/blocks.jl) or set [gaps between blocks](docs/tutorials/guide/axes/gaps.jl) with `rowgap` and `colgap`.

### Axes

<table>
<tr>
<td width="55%" valign="middle">

`matrixplot` returns a figure `fig`, a native Makie axis `ax`, and a matrix layer `p`. Row and column labels align with cell centers by default. Use `DataAspect()` for equal units along both axes and `xaxisposition=:top` to place column labels above the matrix.

[Link marginal axes](docs/tutorials/guide/axes/marginals.jl) to align summary plots with the matrix. Look above each column for its mean and to the right of each row for its distribution.

</td>
<td width="45%" align="center" valign="middle">
  <a href="assets/marginals.png"><img src="assets/marginals.png" width="100%" alt="Ten mean values above the matrix align with column centers. Eight density curves on the right align with row centers."></a>
</td>
</tr>
</table>

### Glyphs

`glyph` determines what each cell displays. The quick start uses `Marker(Makie.Circle)` to draw ellipses. `diameters(r)` gives the width and height before rotation, in units of the shorter cell dimension. Compare the eight built-in glyphs in the [glyph gallery](docs/tutorials/builtin_glyphs.jl) or draw [custom glyphs](docs/tutorials/guide/glyphs/custom_glyphs.jl) in local coordinates.

<p align="center">
  <a href="assets/atlas.png"><img src="assets/atlas.png" width="720" alt="Values from −1 to 1 shown as tiles, text, bubbles, markers, sectors, bars, lollipops, and gauges."></a><br>
  <em>Read down a column to see how eight glyphs represent the same value.</em>
</p>

### Encodings

<table>
<tr>
<td width="55%" valign="middle">

`encode` controls [how data maps to glyph parameters](docs/tutorials/guide/glyphs/encoding.jl). In the correlation matrix, `c.value` is the correlation for the current cell. `size` uses its magnitude to set the width and height. `rotation` uses its sign to tilt the ellipse by +45° or −45°. At zero, the ellipse becomes a circle. `color` maps the signed value through `Scale(domain=(-1, 1))`.

The [wind and rain example](docs/tutorials/cases/interaction/layers.jl) layers several variables in each cell. The background shows mean wind speed, and the arrow points downwind. An orange ring marks gusts reaching 16 m/s. A blue drop indicates rain.

</td>
<td width="45%" align="center" valign="middle">
  <a href="assets/corrected.png"><img src="assets/corrected.png" width="100%" alt="Wind and rain at seven stations. At 14:00, the East Dike cell shows a white arrow pointing right inside an orange ring and a blue drop at the lower right."></a>
</td>
</tr>
</table>

### Legends

`matrixlegend` reuses the encodings from layer `p`. In the quick start, it computes the shape and color of an ellipse for each correlation in `values`. `fig[2, 1]` places the legend below the matrix, and `vertical=false` arranges the nine samples in a row. Use a [legend preset](docs/tutorials/guide/legend_presets/gallery.jl) to explain a single property such as size, shape, or angle.

<p align="center">
  <a href="assets/legend-presets.png"><img src="assets/legend-presets.png" width="620" alt="Eight glyphs with default and customized legends. The first row replaces a filled bubble with an open circle in the legend."></a><br>
  <em>From left to right, each row shows the glyph name, matrix cell, default legend, and customized legend.</em>
</p>
