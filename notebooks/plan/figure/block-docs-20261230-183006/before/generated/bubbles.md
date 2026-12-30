---
---



# 从计数到气泡图 {#从计数到气泡图}

这次用气泡面积和颜色表示每个地区的季度订单数。零订单的格子留空，达到 5 单的气泡加上星号。最后，修改订单数，看看气泡和星号怎样一起更新。

沿用[安装与第一张热图](start/first_heatmap.md)中的 Julia 环境，按顺序执行本页代码。在终端里可以随时用 `save("bubbles.png", fig)` 保存当前画面。

## 准备矩阵和行列标签 {#准备矩阵和行列标签}

```julia
using CairoMakie
using MatrixMakie

A = [2 0 6
     1 4 3]

D = MatrixData(A;
    rownames=["North", "South"],
    colnames=["Q1", "Q2", "Q3"],
);
```


每行和每列各有一个标签。例如，第二行第三列的 `A[2, 3]` 表示 South 在 Q3 收到的 3 笔订单。下面用这一格跟踪气泡是怎样画出来的。

`MatrixData(A; ...)` 给这份矩阵取了默认名称 `:value`。后面看到的 `Source(:value)` 表示从这份矩阵读取当前格子的值。`rownames` 和 `colnames` 用作刻度标签。

## 分别创建画布和坐标轴 {#分别创建画布和坐标轴}

```julia
fig = Figure(size=(620, 400), figure_padding=24)

ax = Axis(fig[1, 1];
    xautolimitmargin=(0, 0),
    yautolimitmargin=(0, 0),
);
```


上一篇的 `matrixplot(A)` 自动创建了画布和坐标轴。这里先建好 `fig` 和 `ax`，稍后用 `matrixplot!` 把气泡画到 `ax` 上。`figure_padding` 设置画布四周的留白，两个 `autolimitmargin` 参数让坐标轴的自动范围贴合矩阵边界。

`fig[1, 1]` 指画布中放置整张矩阵图的位置，`A[1, 1]` 才是矩阵左上角的计数。稍后我们会把颜色条放在 `fig[1, 2]`。

## 用计数控制气泡面积 {#用计数控制气泡面积}

`Bubble()` 的 `size` 控制直径。要让面积与计数成正比，就要让直径与计数的平方根成正比。先单独写出这条映射规则。

```julia
count_source = Source(:value)
diameter_scale = Scale(sqrt; domain=(0, 6), range=(0, 0.85))
size_rule = count_source => diameter_scale;
```


`=>` 左侧指定从哪里取值，右侧指定怎样换算。`domain=(0, 6)` 给出计数范围，`sqrt` 对计数和范围两端开平方，`range=(0, 0.85)` 把结果换算成直径占格子显示短边的比例。

South 的 Q3 计数是 3，所以直径占短边的 `0.85 * sqrt(3) / sqrt(6) ≈ 0.601`。同一行的 Q1 和 Q2 分别是 1 和 4，后者的直径是前者的 2 倍，面积是 4 倍。

## 在坐标轴上画单色气泡 {#在坐标轴上画单色气泡}

```julia
bubble_colors = [:lightblue, :teal, :midnightblue]

p = matrixplot!(ax, D;
    matrixticks=true,
    glyph=Bubble(),
    mask=Nonzero(:value),
    encode=(size=size_rule, color=:teal),
    colormap=bubble_colors,
)

matrixgrid!(p; gridvisible=true, gridcolor=:gray85)
fig
```



![五个青绿色气泡只有大小不同，North 的 Q2 只显示网格](bubble_area.png)


`matrixplot!(ax, D; ...)` 把图层画在已有的 `ax` 上，返回的 `p` 代表这个气泡图层。
- 在已有的 `ax` 上，`matrixplot!` 默认保留原刻度设置。这里用 `matrixticks=true` 把地区名和季度名放在各行、各列的中心位置。
    
- `glyph=Bubble()` 在每个选中的格子中心画一个圆。
    
- `mask=Nonzero(:value)` 选择有限且非零的计数。North 的 Q2 为 0，保留格子，跳过气泡。
    
- `encode.size` 使用刚才定义的直径规则。`encode.color` 直接指定了颜色 `:teal`，所以五个气泡都呈青绿色。
    
- `matrixgrid!` 单独打开网格。`gridcolor` 设置格线颜色，和气泡的填色互相独立。
    

## 用色板表示计数 {#用色板表示计数}

上一张图的五个气泡都是青绿色，因为 `encode` 中的 `color=:teal` 直接给出了填色。把 `color` 换成数值映射后，`colormap` 就会把不同数值换成色板上的颜色。

现在把固定颜色 `:teal` 换成 `:value => identity`。`Makie.update!` 会替换整组 `encode`，所以我们也把原来的 `size_rule` 一起传回去。色板沿用原来的三种颜色。

```julia
color_rule = :value => identity
Makie.update!(p; encode=(size=size_rule, color=color_rule))
```


在这条映射里，`:value => identity` 是 `Source(:value) => Scale(identity)` 的简写。`identity` 保留计数本身，随后 `Scale` 仍会把它线性换算到默认的 `0` 到 `1` 范围。

没有指定 `domain` 时，尺度从整份矩阵取最小值 0 和最大值 6。`Nonzero` 只决定哪些格子画气泡，0 仍参与计算。South 的 Q3 计数为 3，所以传给 Makie 的颜色数值是 `(3 - 0) / (6 - 0) = 0.5`。

MatrixMakie 把尺度的输出范围 `(0, 1)` 作为 Makie 的 `colorrange`。色板中的 `:lightblue`、`:teal`、`:midnightblue` 分别位于起点、中点和终点。Makie 在相邻颜色之间插值，所以三种颜色可以表现连续变化的计数。

|         格子 |  计数 | 色板位置 |                  气泡填色 |
| ----------:| ---:| ----:| ---------------------:|
| North · Q2 |   0 |    0 |         对应浅蓝，掩膜跳过这个气泡 |
| South · Q1 |   1 |  1/6 |               浅蓝与青绿之间 |
| South · Q3 |   3 |  1/2 |     正好是中间的青绿色 `:teal` |
| North · Q3 |   6 |    1 | 最深的蓝色 `:midnightblue` |


## 添加颜色条 {#添加颜色条}

气泡图层 `p` 已经画好，可以用 `matrixlegend` 在右侧的 `fig[1, 2]` 补上颜色条。这里气泡的大小和填色都随计数变化，`matrixlegend` 默认使用填色映射和色板。`values=0:6` 给出原始订单数，所以颜色条中点标的是 3。

```julia
bar = matrixlegend(fig[1, 2], p; values=0:6, title="Count")
fig
```



![相同的五个气泡按计数从浅蓝过渡到深蓝，颜色条中点 3 对应青绿色](counts.png)


## 给计数达到 5 的格子加星号 {#给计数达到-5-的格子加星号}

把气泡图层 `p` 传给 `matrixplot!`，星号层就能复用它的数据和布局。`Where` 把当前单元格传给函数，`c.value` 是原始计数，所以阈值直接写 5。

```julia
high_counts = Where(c -> c.value >= 5)
asterisks = matrixplot!(p;
    glyph=Marker('*'),
    mask=high_counts,
    encode=(size=0.35cs, color=:white),
)
fig
```



![北区第三季度的深蓝气泡中有一个白色星号](bubbles.png)


`Marker('*')` 直接用字符 `*` 作标记。`cs` 是当前格子的显示短边，`0.35cs` 把标记尺寸设为短边的 35%。`color=:white` 将星号设为白色。目前只有 North 的 Q3 满足条件。

## 修改一格，保持颜色含义不变 {#修改一格，保持颜色含义不变}

接下来把唯一的 0 改成 5。自动色域会从 `(0, 6)` 变为 `(1, 6)`，计数 3 在色板上的位置也会从 `0.5` 变成 `(3 - 1) / (6 - 1) = 0.4`。为了让更新前后的 3 始终呈青绿色，先固定颜色尺度的输入范围。直径尺度一开始就固定了这个范围。

```julia
fixed_color = count_source => Scale(identity; domain=(0, 6))
Makie.update!(p; encode=(size=size_rule, color=fixed_color))
```


空白格仍然可以定位。`cellcenter` 按原始行列索引找到 North 的 Q2，`cellat` 从该位置读回计数。原地修改 `A` 后，调用一次 `notifydata!` 就能让共享这份数据的两个图层一起更新。

```julia
xy = cellcenter(p, 1, 2; index=:original)
@assert cellat(p, xy).value == 0

A[1, 2] = 5
notifydata!(p, :value)
@assert cellat(asterisks, xy).value == 5

fig
```



![北区第二和第三季度各有一个白色星号，原有五个气泡的颜色和大小保持不变](updated.png)


North 的 Q2 现在同时满足非零和计数达到 5 两个条件，所以多了一个气泡和一个白色星号。South 的 Q3 仍然是青绿色。

## 换一批订单数据 {#换一批订单数据}

假设又拿到了下一年同期的订单数。地区和季度的顺序相同，可以直接用 `updatedata!` 换入同尺寸矩阵 `B`。这次调用已经通知了两个图层，行列标签和颜色条也会保留。

```julia
B = [2 0 4
     6 1 3]
updatedata!(p, B)
fig
```



![北区第二季度恢复空白，唯一的星号出现在南区第一季度计数为 6 的气泡上](replaced.png)


现在只有 South 的 Q1 达到阈值。图层读的是 `B`，原来的 `A` 仍保留上一步的值。以后若原地修改 `B`，再调用 `notifydata!(p, :value)`。

想在不同区域画不同图元，可以接着看[三角相关图](triangles.md)，试试把气泡和数字分别放在对角线两侧。
