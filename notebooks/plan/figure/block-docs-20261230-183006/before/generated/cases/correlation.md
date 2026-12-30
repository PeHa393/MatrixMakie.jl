---
---



# 相关矩阵 {#相关矩阵}

车越重，每加仑燃油能跑的里程通常越短吗？在这份汽车数据里，车重 `wt` 和每加仑行驶里程 `mpg` 的相关系数是 **−0.87**。点开下图，跟着这对变量看同一个数怎样变成红色气泡、向右下倾斜的椭圆和朝下的三角形。

三篇沿用同一份矩阵和行列顺序。每篇都能在[快速上手](../start/first_heatmap.md)的环境里独立运行，篇内的代码块请从上到下依次执行。
<div class="start-plots glyph-plots">
  <a href="../triangles.html"><img src="../triangles.png" alt="气泡与系数沿青色变量名所在的对角线对称排列">上三角气泡、下三角数值与对角线标签</a>
  <a href="./correlation/staircase.html"><img src="./correlation/lower_values.png" alt="下三角阶梯网格里，红蓝气泡中央标出两位小数">下三角阶梯网格上的气泡叠字</a>
  <a href="./correlation/staircase.html#让弱相关也有形状"><img src="./correlation/upper_ellipses.png" alt="上三角用椭圆的倾斜方向区分正负，椭圆越细长相关越强">上三角阶梯网格上的相关椭圆</a>
  <a href="./correlation/significance.html"><img src="./correlation/significance.png" alt="三角形的方向和大小表示相关系数，对称位置的星号来自独立的模拟 p 值">相关强度标记与独立 p 值分档</a>
</div>


## 先看完整矩阵 {#先看完整矩阵}

包内的 `examples/correlation.jl` 提供变量名和已保留两位小数的 11 × 11 相关矩阵。用 `pkgdir` 定位这个文件，无需切换工作目录。先按原表顺序画热图，看看哪些信息出现了两次。

```julia
using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
@assert R[1, 6] == R[6, 1] == -0.87
D = MatrixData(R; rownames=labels, colnames=labels)
fig, ax, heat = matrixplot(D; encode=(color=:value => Scale(domain=(-1, 1)),),
    colormap=:RdBu, gridvisible=true, gridcolor=:white, gridwidth=1,
    axis=(aspect=DataAspect(), xaxisposition=:top), figure=(size=(730, 630),))
matrixlegend(fig[1, 2], heat; title="r")
fig
```



![汽车指标热图，深蓝色对角线两侧的颜色完全对称，首行第六列和第六行首列都为深红色](vehicles.png)

- **燃耗与性能**　`mpg` 每加仑行驶里程，`wt` 车重，`qsec` 跑完四分之一英里所需时间。
    
- **发动机**　`cyl` 气缸数，`disp` 排量，`hp` 马力，`vs` 发动机排列形式，`carb` 化油器数。
    
- **传动系统**　`drat` 后桥速比，`am` 变速器类型，`gear` 前进挡数。
    

对角线是各指标与自身的相关系数，全部为 1。其余 110 格只含 55 对不同的指标。[第一篇](../triangles.md)把这两份信息分开用，一边看强弱，另一边读数值。

换用自己的观测表时，让 `X` 的每行代表一辆车，每列代表一个无缺失且有变化的数值指标。先用 `using Statistics` 加载标准库，再用 `R = cor(X)` 计算列间相关，按列顺序提供 `labels`。保留完整精度做筛选，显示时再取两位小数。最后一篇另给一份模拟的 p 值表。
