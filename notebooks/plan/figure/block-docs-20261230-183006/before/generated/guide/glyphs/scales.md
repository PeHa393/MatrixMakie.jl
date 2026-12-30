---
---



# 连续、分类与分箱尺度 {#连续、分类与分箱尺度}

同一份门店销量表，可以比较件数、判断是否达标，也可以只看各店自己的旺季。先确定读者需要比较什么，再选尺度。

## 连续尺度的输入域和输出范围 {#连续尺度的输入域和输出范围}

模拟 8 家门店一年的目标和实际销量。小店与大店的基数相差近十倍。`domain` 用件数，`range` 用通道单位。直径和件数的平方根成正比，便于比较气泡面积。

```julia
using CairoMakie, MatrixMakie, Random

rng = Xoshiro(410)
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
base = [90, 120, 155, 240, 370, 450, 620, 840]
season = [0.78, 0.72, 0.88, 0.91, 1.04, 1.16, 0.94, 0.86, 1.02, 1.17, 1.32, 1.55]
plan = round.(Int, base .* season')
sales = round.(Int, plan .* clamp.(1 .+ 0.18 .* randn(rng, 8, 12), 0.45, 1.5))
kind = repeat(["local", "hub"], inner=4)
D = MatrixData((value=sales, target=plan);
    rownames=string.("S", 1:8), colnames=months, rowdata=(kind=kind,))
L = MatrixLayout(D; rowgroups=:kind, rowgap=0.3)
volume = Scale(sqrt; domain=(0, nothing), range=(0, 0.86))
fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(),
    encode=(size=:value => volume, color=:teal),
    gridvisible=true, axis=(xaxisposition=:top,), figure=(size=(800, 470),))
fig
```



![按统一件数比较八家门店，底部大店的气泡明显更大](sales.png)


默认 `domain=(nothing, nothing)` 从有效观测取两端。这里固定下限 0，只估计上限。`Scale(f)` 对观测值和两个端点应用同一个函数 `f`，然后线性映射到 `range`。输出端点允许倒排。两个自动端点重合时取输出中点。

| `outside` | 输入越界时                         |
|:--------- |:----------------------------- |
| `:clamp`  | 默认，映射到最近端点                    |
| `:extend` | 按变换后的斜率外推，可配合[截断色](styles.md) |
| `:error`  | 抛出 `DomainError`              |


变换必须先能得到有限实数。即使选择截断，也要先处理负数的平方根、零的对数等无效输入。

## 按行、列或组准备尺度 {#按行、列或组准备尺度}

每家店各自确定上限。现在每行最大气泡的直径都占格子短边的 86%。适合找各店的销售高峰，跨行比较时要读作各自峰值的比例。

```julia
within = Scale(sqrt; by=:row, domain=(0, nothing), range=(0, 0.86))
Makie.update!(p; encode=(size=:value => within, color=:teal))
fig
```



![每家店单独归一化，较小门店的旺季变化也清晰可见](within.png)


`by=:global` 使用全表。`:row`、`:col` 按原始行列号分组。`:rowgroup`、`:colgroup` 要求布局有对应分组，按组名合并统计。例如这里可用 `:rowgroup` 分别比较小店和枢纽店。也可用 `by=c -> c.rowdata.kind` 自定分组键。掩膜不会缩小统计范围。

## 分类和分箱 {#分类和分箱}

用 `Levels` 把门店类型精确映射到形状，圆形是小店，菱形是枢纽店。`Bins` 按销量除以目标的比值着色。低于 90% 为橙色，90% 到不足 110% 为灰蓝色，达到 110% 为青色。

```julia
shape = Levels("local" => :circle, "hub" => :diamond)
status = Bins([0.90, 1.10], [:darkorange, :lightslategray, :teal])
@assert status(0.90) == :lightslategray && status(1.10) == :teal
fig2, ax2, q = matrixplot(D; layout=L, glyph=Marker(:circle),
    encode=(marker=Source(c -> c.rowdata.kind) => shape, size=0.64cs,
            color=Source(c -> c.value / c.data.target) => status),
    gridvisible=true, axis=(xaxisposition=:top,), figure=(size=(800, 470),))
fig2
```



![上四行为圆形，下四行为菱形，橙色和青色分别标记低于和高于目标区间的月份](levels.png)


`Levels` 按定义顺序保存类别，类别必须唯一，未知类别会报错。`Bins` 的阈值必须是有限、严格递增的实数。`n` 个阈值需要 `n + 1` 个输出，恰好等于阈值时进入右边一档。

## 跨通道、跨图层共享输入域 {#跨通道、跨图层共享输入域}

实心气泡代表实际销量，外圈代表目标。两层使用相同的直径换算，圆面超出圈时表示超额。颜色也用相同的件数范围，但采用线性变换。

```julia
diameter = Scale(sqrt; share=:units, domain=(0, nothing), range=(0, 0.84))
tint = Scale(; share=:units, domain=(0, nothing))
fig3, ax3, actual = matrixplot(D; layout=L, glyph=Bubble(),
    encode=(size=:value => diameter, color=:value => tint),
    legend=(values=0:250:max(maximum(sales), maximum(plan)), title="Units"),
    colormap=[:lightblue, :teal, :midnightblue], gridvisible=true,
    axis=(xaxisposition=:top,), figure=(size=(870, 480),))
target = matrixplot!(actual, plan; glyph=Bubble(),
    encode=(size=:value => diameter, color=:transparent,
            strokecolor=:darkorange, strokewidth=1.6))
fig3
```



![蓝绿色实心气泡和橙色目标圈共用直径尺度，右侧颜色条表示实际销量](shared.png)


同一矩阵上下文中，`share=:units` 汇总各成员数据源的输入范围。这里上限为 `max(maximum(sales), maximum(plan))`。同名成员的 `by` 和 `domain` 声明必须一致，变换和 `range` 各自指定。分组函数要复用同一个函数对象。隐藏图层仍参与统计，删除图层后重新计算。

API 速查　[`Scale`](/api#MatrixMakie.Scale) · [`Levels`](/api#MatrixMakie.Levels) · [`Bins`](/api#MatrixMakie.Bins) · [`Source`](/api#MatrixMakie.Source)
