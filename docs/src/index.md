```@raw html
---
layout: home
hero:
  name: MatrixMakie.jl
  tagline: Matrix visualization with Julia and Makie
  image:
    src: /logo.png
    alt: MatrixMakie.jl
  actions:
    - theme: brand
      text: Get started
      link: /generated/start
    - theme: alt
      text: API guide
      link: /generated/guide
    - theme: alt
      text: Examples
      link: /generated/cases
    - theme: alt
      text: API reference
      link: /api
---
```

```@raw html
<div class="home-example">
  <div class="home-intro">
    <section>
      <h2>What is MatrixMakie?</h2>
      <p>MatrixMakie is a Julia package for plotting matrices with Makie. Start with a heatmap, then use shapes, colors and labels to show several values in each cell.</p>
    </section>
    <section class="home-install">
      <h2>Installation</h2>
      <div class="install-option">
        <details>
          <summary>Pkg.add <small>By name · Not yet available</small></summary>

~~~julia
using Pkg
Pkg.add("MatrixMakie")
Pkg.add("CairoMakie")  # Backend for static examples
~~~

</details>
        <a href="./generated/start/first_heatmap.html#Install-with-Pkg-after-release" aria-label="Install with Pkg guide">Guide →</a>
      </div>
      <div class="install-option">
        <details>
          <summary>Clone from GitHub <small>Julia 1.13+ · Available now</small></summary>

~~~sh
git clone https://github.com/PeHa393/MatrixMakie.jl.git
cd MatrixMakie.jl
julia --project=../matrix-demo
~~~

~~~julia
# Run at the Julia prompt
using Pkg
Pkg.develop(path=".")
Pkg.add("CairoMakie")
~~~

</details>
        <a href="./generated/start/first_heatmap.html#Build-from-source" aria-label="Build from source guide">Guide →</a>
      </div>
    </section>
  </div>
  <a href="./generated/cases/correlation/staircase.html#Keep-weak-correlations-visible">
    <img src="./zh/generated/cases/correlation/upper_ellipses.png" width="1600" height="1360" alt="Red and blue ellipses show correlations between vehicle variables above a diagonal of blue lines">
    <span>Plot correlation ellipses</span>
  </a>
</div>
<div class="gallery">
  <a href="./generated/cases/large/sparse.html#Compare-seasons-with-petals">
    <span>Programmable glyphs</span>
    <small>Draw four petals per cell, one for each season.</small>
    <img src="./zh/generated/cases/large/seasons.png" alt="Flowers for six bird species at seven sites, with petal size showing seasonal reporting rates" loading="lazy">
  </a>
  <a href="./generated/cases/data/relations.html">
    <span>Multivariate encoding</span>
    <small>Map volume to arrow width and speed to color.</small>
    <img src="./zh/generated/cases/data/duplex.png" alt="Paired arrows show reads and writes between storage and compute nodes" loading="lazy">
  </a>
  <a href="./generated/cases/custom/legends.html">
    <span>Custom legends</span>
    <small>Use real cells from the matrix as legend entries.</small>
    <img src="./zh/generated/cases/custom/comparisons.png" alt="Three enlarged dials show dry-season, wet-season and pooled correlations beside the matrix" loading="lazy">
  </a>
  <a href="./generated/cases/layout/trees.html#Hierarchical-gaps-and-diagonal-outlines">
    <span>Flexible layouts &amp; alignment</span>
    <small>Align leaves and strips with outlined clusters and unequal gaps.</small>
    <img src="./zh/generated/cases/layout/tree-blocks.png" alt="Two trees and strips align with three outlined blocks. A wider gap separates parent groups." loading="lazy">
  </a>
  <a href="./generated/cases/correlation/significance.html">
    <span>Masks &amp; layers</span>
    <small>Circle strong correlations and mark significance with stars.</small>
    <img src="./zh/generated/cases/correlation/significance.png" alt="Orange rings highlight strong correlations above the diagonal. Stars below show simulated p-value ranges." loading="lazy">
  </a>
  <a href="./generated/cases/interaction/picking.html">
    <span>Reactive interactions</span>
    <small>Pick a station in GLMakie to plot wind speeds over the day.</small>
    <img src="./zh/generated/cases/interaction/station.png" alt="Mean wind and gust curves for the selected station share the time axis of the weather matrix" loading="lazy">
  </a>
</div>
```
