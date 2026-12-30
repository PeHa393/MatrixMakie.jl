# # 多类型数据
#en # Different data types
#
# 计算节点 J07 和存储节点 I03 一天传输了 **130 GiB**。其中多少是读取，多少是写回？传得多的方向，速率也更高吗？沿着第 7 行、第 3 列看同一对节点怎样从一个色块变成两支箭头。
#en Compute node J07 and storage node I03 exchanged **130 GiB** in one day. How much was read and how much was written back? Was the busier direction faster? Follow row 7, column 3 as a single tile becomes a pair of arrows.
#
# 三篇沿用同一份模拟记录，9 行对应计算节点 J，12 列对应存储节点 I。点击成图进入相应步骤。每篇都能在[快速上手](../start/first_heatmap.md)的环境里独立运行，篇内的代码块请从上到下依次执行。
#en All three examples use the same simulated records for 9 compute nodes J (rows) and 12 storage nodes I (columns). Select a plot to open a step. Each page runs independently in the [getting started environment](../start/first_heatmap.md). Run its blocks from top to bottom.
#
# ```@raw html
# <div class="start-plots glyph-plots">
#   <a href="./data/flows.html"><img src="./data/shares.png" alt="气泡面积表示行内占比，蓝色深浅表示列内占比">结构体矩阵与读写量占比</a>
#   <a href="./data/intervals.html"><img src="./data/directions.png" alt="四格放大图中，两个方向分别用单边箭头或灰色虚线表示">用四个格子辨认读写方向</a>
#   <a href="./data/intervals.html#让两个方向共用宽度尺度"><img src="./data/volumes.png" alt="矩阵分成九块，读写箭杆的粗细共用同一把尺">双向箭头与共享宽度尺度</a>
#   <a href="./data/relations.html"><img src="./data/duplex.png" alt="深浅不同的蓝色单边箭头，右侧是速率颜色条，下方是方向和传输量图例">传输速率与双向图例</a>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots glyph-plots">
#en   <a href="./data/flows.html"><img src="../../../generated/cases/data/shares.png" alt="Bubble area shows row share and blue intensity shows column share">A matrix of records and transfer shares</a>
#en   <a href="./data/intervals.html"><img src="../../../generated/cases/data/directions.png" alt="Four enlarged cells with half arrows for transfers and dashes for idle directions">Read the directions in four cells</a>
#en   <a href="./data/intervals.html#Share-one-width-scale"><img src="../../../generated/cases/data/volumes.png" alt="Read and write arrows share one width scale across nine blocks">Two directions on one width scale</a>
#en   <a href="./data/relations.html"><img src="../../../generated/cases/data/duplex.png" alt="Blue arrows with a vertical rate scale at right and direction and volume keys below">Transfer rates and paired arrow legends</a>
#en </div>
#en ```
#
# ## 先看一天的传输总量
#en ## Start with daily totals
#
# 包内的 `examples/transfers.jl` 提供模拟数据和两个类型。`Transfer` 记录一个方向的传输量和平均速率，`Link` 把两个方向放在一起。用 `total_gib` 把每格的读取量与写回量相加，先画一张普通热图。
#en The package example `examples/transfers.jl` supplies the data and two types. A `Transfer` holds the volume and average rate in one direction. A `Link` pairs both directions. Apply `total_gib` to each cell to add reads and writes for a first heatmap.

using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "transfers.jl"))
A, rows, cols = transfer_example()
F = total_gib.(A)
@assert (rows[7], cols[3], F[7, 3]) == ("J07", "I03", 130)
D = MatrixData(F; rownames=rows, colnames=cols)
fig, ax, heat = matrixplot(D; encode=(color=:value => Scale(domain=(0, 200)),),
    colormap=["#F4F9FD", "#75BDE0", "#2988C0", "#082F5B"],
    gridvisible=true, gridcolor=:white, gridwidth=1,
    axis=(xaxisposition=:top, xticksvisible=false, yticksvisible=false),
    figure=(size=(790, 470),))
hidespines!(ax)
matrixlegend(fig[1, 2], heat; title="GiB per day", values=0:40:200)
fig
save("transfer_totals.png", fig); # hide

# ![九行十二列的蓝色热图。深色格集中在从左上到右下的三块，J07 行 I03 列在左下方单独突出](transfer_totals.png)
#en ![Dark cells form three clusters from top left to bottom right. J07 and I03 stand out in the lower left.](../../../generated/cases/transfer_totals.png)
#
# 每 3 个计算节点与每 4 个存储节点组成一组，组内传输通常更多。J07 属于第三组，I03 属于第一组。这个跨组格子仍然很深。分开读写后就能看出原因。
#en Each group contains three compute nodes and four storage nodes. Most traffic stays within a group, yet J07 in group three and I03 in group one share a dark cell. Here are its two directions.
#
# | 方向 | 操作 | 日传输量 | 传输期间的平均速率 |
# |:---|:---|---:|---:|
# | I03 → J07 | 读取 | 112 GiB | 92 MiB/s |
# | J07 → I03 | 写回 | 18 GiB | 435 MiB/s |
#en | Direction | Operation | Daily volume | Average rate while active |
#en |:---|:---|---:|---:|
#en | I03 → J07 | Read | 112 GiB | 92 MiB/s |
#en | J07 → I03 | Write back | 18 GiB | 435 MiB/s |
#
# 读取量大，写回却更快。[第一篇](data/flows.md)把 `A` 直接交给 `MatrixData`，这样画占比时仍能从格子里查回这两条记录。
#en Reads account for most of the volume, but writes are faster. The [first example](data/flows.md) passes `A` directly to `MatrixData` so both records remain available while plotting shares.
