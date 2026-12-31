```@raw html
---
layout: home
hero:
  name: MatrixMakie.jl
  tagline: 用 Julia 和 Makie 绘制矩阵图
  image:
    src: /logo.png
    alt: MatrixMakie.jl
  actions:
    - theme: brand
      text: 快速上手
      link: /zh/generated/start
    - theme: alt
      text: API 解说
      link: /zh/generated/guide
    - theme: alt
      text: 综合案例
      link: /zh/generated/cases
    - theme: alt
      text: API 速查
      link: /zh/api
---
```

```@raw html
<div class="home-example">
  <div class="home-intro">
    <section>
      <h2>什么是 MatrixMakie？</h2>
      <p>MatrixMakie 是基于 Makie 的 Julia 矩阵可视化包。传入一个矩阵就能画出热图，也可以组合形状、颜色和文字，在一个格子里展示多个数值。</p>
    </section>
    <section class="home-install">
      <h2>安装方式</h2>
      <div class="install-option">
        <details>
          <summary>Pkg.add <small>按包名安装 · 尚未开通</small></summary>

~~~julia
using Pkg
Pkg.add("MatrixMakie")
Pkg.add("CairoMakie")  # 静态示例所用的后端
~~~

</details>
        <a href="./generated/start/first_heatmap.html#通过-Pkg-安装（正式版发布后）" aria-label="Pkg 安装教程">教程 →</a>
      </div>
      <div class="install-option">
        <details>
          <summary>从 GitHub 克隆 <small>Julia 1.13+ · 当前可用</small></summary>

~~~sh
git clone https://github.com/PeHa393/MatrixMakie.jl.git
cd MatrixMakie.jl
julia --project=../matrix-demo
~~~

~~~julia
# 在 Julia 提示符下运行
using Pkg
Pkg.develop(path=".")
Pkg.add("CairoMakie")
~~~

</details>
        <a href="./generated/start/first_heatmap.html#从源码构建" aria-label="源码构建教程">教程 →</a>
      </div>
    </section>
  </div>
  <a href="./generated/cases/correlation/staircase.html#让弱相关也有形状">
    <img src="./generated/cases/correlation/upper_ellipses.png" width="1600" height="1360" alt="汽车指标相关矩阵，上三角用红蓝椭圆表示相关系数，对角线为蓝色斜线">
    <span>查看相关椭圆图教程</span>
  </a>
</div>
<div class="gallery">
  <a href="./generated/cases/large/sparse.html#用花瓣比较四季">
    <span>程序化自定义图元</span>
    <small>用四片花瓣表示一种鸟在四季的观测频率</small>
    <img src="./generated/cases/large/seasons.png" alt="六种鸟与七个观测地点组成矩阵，花瓣方向表示季节，大小表示报告比例" loading="lazy">
  </a>
  <a href="./generated/cases/data/relations.html">
    <span>多变量映射</span>
    <small>用箭头粗细表示传输量，颜色表示速率</small>
    <img src="./generated/cases/data/duplex.png" alt="每对节点有两支方向相反的箭头，分别表示读取和写回" loading="lazy">
  </a>
  <a href="./generated/cases/custom/legends.html">
    <span>自定义图例</span>
    <small>从矩阵中选取真实单元格作为图例</small>
    <img src="./generated/cases/custom/comparisons.png" alt="右侧图例放大三个双弧表盘，分别列出枯水期、丰水期与合并后的相关系数" loading="lazy">
  </a>
  <a href="./generated/cases/layout/trees.html#多级间距与对角框">
    <span>灵活布局与对齐</span>
    <small>按簇留出宽窄间距，让树叶、色带与对角框对齐</small>
    <img src="./generated/cases/layout/tree-blocks.png" alt="两棵树与色带对齐三个对角框，宽缝分开父簇" loading="lazy">
  </a>
  <a href="./generated/cases/correlation/significance.html">
    <span>条件筛选与图层叠加</span>
    <small>圈出强相关的格子，用星号标注显著性</small>
    <img src="./generated/cases/correlation/significance.png" alt="上三角用橙色圈标出强相关，下三角按模拟 p 值显示不同数量的星号" loading="lazy">
  </a>
  <a href="./generated/cases/interaction/picking.html">
    <span>响应式交互</span>
    <small>在 GLMakie 中点选气象站，查看全天风速曲线</small>
    <img src="./generated/cases/interaction/station.png" alt="风场矩阵下方的平均风速和阵风曲线与所选站点的观测时刻对齐" loading="lazy">
  </a>
</div>
```
