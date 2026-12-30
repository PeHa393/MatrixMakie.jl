---
---



# 大规模矩阵 {#大规模矩阵}

2006 年，彰化乌溪南岸有 24 份完整观鸟清单。燕鸻和黄尾鸲各出现在 **9 份**清单中。要是只能选一个季节去看其中一种鸟，你会选哪一季？

点击成图，跟着这两条记录从三年总览走到单个地点。按[快速上手](../start/first_heatmap.md)配置仓库环境后，两页都能独立运行。数据已随仓库提供。
<div class="start-plots glyph-plots">
  <a href="./large/sparse.html#只画有记录的位置"><img src="./large/nonzero.png" alt="稀疏点阵中每个点对应至少一份记录到该鸟种的清单">从清单筛出非零位置</a>
  <a href="./large/sparse.html#按年份分块"><img src="./large/years.png" alt="三块蓝绿色点阵分别对应 2005、2006 和 2007 年">分开三年的观鸟记录</a>
  <a href="./large/sparse.html#放大乌溪南岸"><img src="./large/window.png" alt="按乌溪南岸的记录数排序后，燕鸻和黄尾鸲在相邻两行">在两百多万格中找到两个 9</a>
  <a href="./large/sparse.html#用花瓣比较四季"><img src="./large/seasons.png" alt="四季花瓣图用淡黄色标出乌溪南岸的燕鸻和黄尾鸲">比较七个地点的季节分布</a>
</div>


## 先把两份全年合计拆开 {#先把两份全年合计拆开}

`examples/bird_observations.jl` 读取仓库中的三张表。`I` 和 `J` 分别指向鸟种和地点年份，`counts` 中的四个向量按相同顺序保存各季的清单数。先用学名找行，用年份和原始地名找列，只取这两条记录。图中用 Wuxi 简写乌溪南岸。

```julia
using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "bird_observations.jl"))
I, J, counts, rows, cols = bird_observations()
birds = ["Glareola maldivarum", "Phoenicurus auroreus"]
ids = [only(findall(==(s), rows.sci)) for s in birds]
j = only(findall((cols.year .== 2006) .& (cols.name .== "彰化烏溪南岸")))
k = [only(findall((I .== i) .& (J .== j))) for i in ids]
A = hcat([v[k] for v in counts]...)
@assert vec(sum(A; dims=2)) == [9, 9]
@assert cols.surveys[j] == (6, 6, 6, 6)
```


乌溪南岸每季恰好各有 6 份完整清单，四列共用 0 到 6 的色阶。一个格子写 4，表示当季有 4 份清单提到了这类鸟。同一份清单中看到多只也只计一次。

```julia
D = MatrixData(A; rownames=["Oriental Pratincole", "Daurian Redstart"],
    colnames=["Spring", "Summer", "Autumn", "Winter"])
fig, ax, heat = matrixplot(D; encode=(color=:value => Scale(domain=(0, 6)),),
    colormap=["#F1F7F7", "#A0DECF", "#28A395", "#074964"],
    gridvisible=true, gridcolor=:white, gridwidth=2,
    axis=(xaxisposition=:top, xticksvisible=false, yticksvisible=false,
          title="Wuxi, 2006   /   Reports per 6 checklists", titlealign=:left),
    figure=(size=(840, 220),))
hidespines!(ax)
matrixplot!(heat; glyph=NumberGlyph(), encode=(text=c -> string(c.value),
    fontsize=20, color=c -> c.value >= 4 ? :white : "#153D52"))
fig
```



![燕鸻春夏各 4 份，秋季 1 份，冬季 0 份。黄尾鸲冬季最多，有 5 份。](wuxi.png)


燕鸻的 9 份记录里有 8 份来自春夏。黄尾鸲的 9 份中，冬季就占了 5 份。换到其他地点，每季的清单总数可能相差很大。怎样让同样大的花瓣代表同样的报告比例？从[构造稀疏矩阵](large/sparse.md)开始。

数据取自 Taiwan Wild Bird Federation 等（2018）的 [Taiwan Wild Bird Federation Bird Records Database v1.6](https://ipt.taibif.tw/resource?r=cwbfbrd&v=1.6)，按地点、年份和季节汇总完整清单。[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
