# Julia Makie 矩阵可视化映射机制 \- Claude

**Date**: December 27, 2026 at 12:10 AM
**Turns**: 12
**Source**: [Claude Chat](https://claude.ai/chat/36242488-2242-3a4c-be87-ad8d7e08549e)

---

## Turn 1: 这是R内一个专门用于绘制矩阵可视化的包（主要用于相关性矩阵，但也可以绘制其他矩阵）：https://taiyun\.github\.io/corrplot/ ，仓库位于 https://github\.com/taiyun/corrplot 。我想依照此包在 Julia Makie 做一个功能更全面、图元映射更灵活、支持更多类型矩阵、更多类型掩膜的矩阵可视化包。这就要涉及到我需要专门为 Julia Makie 中设计一套高效易懂的矩阵内单元图元映射方案，需要包含传统的热图、气泡图等映射，还要有简单可视化的扇形图映射、柱状图映射、棒棒糖图映射等等（更高级别的核密度等不考虑，Pairplot\.jl已经实现），以及一套可经由用户来快速自定义任意映射的接口。能映射的数据也需要多样，比如映射到本身的值大小、非等宽矩阵（即行/列上元素本身具有非均匀占比）下的各个元素占比等等。帮我想一下这么一套映射机制该怎么搭建？

### 🤖 助手

### Claude 已回复：我先看一下 corrplot 现有的功能和 Makie 侧的相关约定，再给你设计方案。 我的建议是：图元不要直接调用 Makie 绘图函数，只在单位单元格里描述自己，坐标变换、掩膜、批量绘制全部由包完成。这样自定义一个映射只需几行，几万个单元格也只产生几个 Makie plot 对象。
正在查阅相关的 Makie 配方与技能文档我先看一下 corrplot 现有的功能和 Makie 侧的相关约定，再给你设计方案。
读取了 2 个文件, 已读取页面, 已添加到记忆我的建议是：**图元不要直接调用 Makie 绘图函数，只在单位单元格里描述自己**，坐标变换、掩膜、批量绘制全部由包完成。这样自定义一个映射只需几行，几万个单元格也只产生几个 Makie plot 对象。

### 一、整体分层

```
MatrixData → 重排序 → 布局(Rect) → 通道编码 → 掩膜+图元 → 批量缓冲区 → poly!/linesegments!/text!
```

- **MatrixData**：多个同尺寸的命名矩阵（`:value, :p, :lo, :hi, :n` 等），外加行列标签和行列权重。重排序时它们一起置换。
- **布局**：只决定每个单元格的矩形。
- **编码**：决定数据变成什么视觉量。
- **图元**：只负责画，不碰原始矩阵和色标。

### 二、图元接口
julia
```julia
abstract type Glyph end

# 通用入口：c 是该单元格编码后的通道 (size, signed, color, text…)
function draw!(pen, g::Glyph, c) end
frame(::Glyph) = :fit          # :fit 取内接正方形；:fill 铺满矩形

struct Tile <: Glyph end
frame(::Tile) = :fill
draw!(pen, ::Tile, c) = rect!(pen, (-0.5, -0.5), (0.5, 0.5); color = c.color)

struct Bubble <: Glyph end
draw!(pen, ::Bubble, c) = disk!(pen, (0, 0), 0.48 * sqrt(c.size); color = c.color)

struct Pie <: Glyph end
draw!(pen, ::Pie, c) = sector!(pen, (0, 0), 0.45, π/2, π/2 - 2π * c.signed; color = c.color)

struct Lollipop <: Glyph end
frame(::Lollipop) = :fill
function draw!(pen, ::Lollipop, c)
    y = 0.9 * c.signed / 2     # 零线在格子中央
    segment!(pen, (0, 0), (0, y); color = c.color)
    disk!(pen, (0, y), 0.08; color = c.color)   # 半径按短边换算，保持正圆
end
```
`pen` 持有当前格子的仿射变换和全局缓冲区。底层原语只需 `polygon!`、`segment!`、`label!` 三个，`rect!`、`disk!`、`sector!` 都建在 `polygon!` 上。
`:fit` 和 `:fill` 的区分很关键：非等宽矩阵里格子是长方形，直接做归一化坐标缩放会把圆压成椭圆。
用户自定义只需一个函数：
julia
```julia
diamond = Custom() do pen, c
    r = 0.48 * c.size
    polygon!(pen, [(r,0), (0,r), (-r,0), (0,-r)]; color = c.color)
end
```

### 三、通道编码：数据从哪来
数据源做成可组合的小对象，图元完全不用知道自己画的是数值还是占比：
julia
```julia
encode = (size  = Value(:value) |> abs,
          color = Value(:value),
          text  = Value(:p) |> stars)
```

| 数据源 | 含义 |
| --- | --- |
| `Value(name)` | 某一层的原值 |
| `RowShare()` / `ColShare()` | xᵢⱼ 占所在行 / 列之和 |
| `TotalShare()` | 占全矩阵之和 |
| `RowWeight()` / `ColWeight()` | 行列自身的权重占比 |
| 任意函数 | `(data, i, j) -> …` |

这里有两个设计点要定死：

1. **色标和尺寸的值域对整个矩阵统一计算**，不能按格子或掩膜层各算各的，否则图例没有意义。按行、按列归一化应由用户显式指定。
2. **非等宽时要选尺寸参照**。`sizeref = :cell` 表示相对本格大小，适合表达占比；`sizeref = :global` 表示以同一绝对单位（如最小格的短边）为基准，相同数值看起来一样大。气泡图我建议默认 `:global`，否则宽行里的圆会显得数值更大。
占比类数据只对非负矩阵有明确含义，遇到负值应直接报错。

### 四、掩膜与图层
掩膜是可做布尔运算的谓词，一个图层就是“图元 + 掩膜 + 编码”：
julia
```julia
struct Mask{F}; f::F; end
(m::Mask)(cell, data) = m.f(cell, data)
Base.:&(a::Mask, b::Mask) = Mask((c,d) -> a(c,d) && b(c,d))
Base.:|(a::Mask, b::Mask) = Mask((c,d) -> a(c,d) || b(c,d))
Base.:!(a::Mask)          = Mask((c,d) -> !a(c,d))

Upper = Mask((c,_) -> c.col > c.row)          # 看显示位置
Lower = Mask((c,_) -> c.col < c.row)
Diag  = Mask((c,_) -> c.col == c.row)
Where(name, pred) = Mask((c,d) -> pred(d[name][c.i, c.j]))   # 看原始数据

matrixplot!(ax, D;
    order = HClust(),
    layers = (Layer(Pie(),    Upper),
              Layer(Number(), Lower),
              Layer(Cross(),  Upper & Where(:p, >(0.05)))))
```
`cell` 要同时带显示位置 `(row, col)` 和原始索引 `(i, j)`：三角掩膜跟着位置走，显著性掩膜跟着数据走，重排序后才不会错位。这样 `corrplot.mixed`、显著性打叉、对角线特殊处理都不需要专门的参数。缺失值用 `IsMissing` 掩膜单独配图元，其他图层默认跳过。

### 五、矩阵类型
不要为每种矩阵写一个绘图函数，让类型只决定**默认值**：

| 类型 | 默认色标 | 默认值域 |
| --- | --- | --- |
| 相关性 | 发散 | [-1, 1] |
| 一般带符号 | 发散，0 居中 | 对称 |
| 非负 | 顺序 | [0, max] |
| 组成占比 | 顺序 | [0, 1] |
| 类别 | 离散 | 类别集合 |

长方形矩阵天然支持；对称类排序和三角掩膜应只对方阵开放。

### 六、接入 Makie

- 用 `@recipe`，在 `p.attributes` 上用 `map!` 分两段：“数据、排序、权重 → 矩形”和“矩形、图层、色标 → 缓冲区”。顶点和颜色必须在同一条边里输出，避免两者数量不一致。
- 布局时直接让第 1 行在上方，**不要用 `yreversed`**，否则扇形方向和柱子朝向会被翻转。坐标轴用 `DataAspect()`。
- 图层存成 `Tuple`，逐层过函数屏障，避免异构 `Vector` 带来的动态分发。
- 尺寸图例需要自己用同一套 `draw!` 生成示例图元，这样自定义图元也自动有图例。

### 实现顺序
先用 `Tile`、`Bubble`、`Custom` 加非等宽布局打通整条管线，再补掩膜、其余图元、排序和图例。最早要验证的是非等宽下的 `:fit` 和 `sizeref`，它们一旦改动会影响所有图元。以上代码是接口草图，没有运行过。
5天前12月22日 09:375天前12月22日 09:37

## Turn 2: 比如，现在假设的情况是该包已经开发完成，某个用户来自定义映射类型：我要矩阵内图元是误差棒类图，且矩阵内每个值都是区间形态，可以以此算出中心估计值，所以我定义了一个图元，是由三个 linesegments\!\(\) 图元（一横两竖）和一个 Scatter\!\(\) 图元组合的，要如何将linesegments\!\(\) 图元映射到区间，Scatter\!\(\) 图元映射到中心估计值？

### 🤖 助手

### Claude 已回复：用户不需要自己调用 linesegments!
Designing the error bar glyph and its shared scale用户**不需要自己调用 `linesegments!` 和 `scatter!`**。只要在格子的局部坐标里声明“画三条线段、一个点”，包会把所有格子的线段合并成一个 `linesegments!`，所有点合并成一个 `scatter!`。
关键在于 `lo`、`mid`、`hi` **必须共用同一个位置比例尺**，否则三者的相对位置和格子之间的比较都会失真。上一版草图只写了大小和颜色通道，这类图元还需要补上这个机制。
julia
```julia
# 1. 数据：区间拆成两层（lo、hi 是同尺寸矩阵）
D = MatrixData(lo = lo, hi = hi)

# 2. 编码：三个通道绑定到同一个比例尺对象
pos = PositionScale(range = (-0.4, 0.4))   # 值域由绑定它的所有通道、所有格子共同决定

enc = (lo    = Value(:lo) => pos,
       hi    = Value(:hi) => pos,
       mid   = Derived((l, h) -> (l + h) / 2, :lo, :hi) => pos,
       color = Constant(colorant"steelblue"))

# 3. 图元：只处理已经换算好的局部坐标
Base.@kwdef struct ErrorBar <: Glyph
    cap::Float32 = 0.18     # 端帽高度（相对格高）
    dot::Float32 = 0.13     # 点直径（相对格子短边）
end
frame(::ErrorBar) = :fill

function draw!(pen, g::ErrorBar, c)
    h = g.cap / 2
    segment!(pen, (c.lo, 0), (c.hi, 0); color = c.color)    # 横线
    segment!(pen, (c.lo, -h), (c.lo, h); color = c.color)   # 左端帽
    segment!(pen, (c.hi, -h), (c.hi, h); color = c.color)   # 右端帽
    marker!(pen, (c.mid, 0); size = g.dot, color = c.color) # 中心估计
end

# 4. 使用
matrixplot!(ax, D; layers = (Layer(ErrorBar(); encode = enc),))
```
包内部做的事情大致是：
julia
```julia
# segment!：局部坐标 → 全局坐标，追加两个端点
function segment!(pen, a, b; color)
    push!(pen.segs, toglobal(pen, a), toglobal(pen, b))
    push!(pen.segcolors, color, color)
end

# marker!：记录位置和尺寸
function marker!(pen, p; size, color)
    push!(pen.points, toglobal(pen, p))
    push!(pen.sizes, size * shortside(pen))
    push!(pen.pointcolors, color)
end

# 遍历完所有格子后，只调用两次 Makie
linesegments!(p, segs; color = segcolors, linewidth = 3)
scatter!(p, points; color = pointcolors, markersize = sizes, markerspace = :data)
```
所以 `marker!` 要作为第四个底层原语加进去。它和用多边形画的 `disk!` 相比，可以直接使用 Makie 的各种 marker。
另外有三点需要注意：

- **非等宽列**：`:fill` 下宽列的横线会被拉长，同样的区间宽度在不同列里长度不同。如果要跨列比较长度，位置比例尺应支持 `sizeref = :global`。
- **排序和掩膜**：区间不是单个数值，聚类排序要指定用哪一层，通常是 `mid`。掩膜可以直接写条件，例如给跨零的区间（`lo ≤ 0 ≤ hi`）单独配一个灰色图层。
- **图例**：这种图元用颜色条说明不了数值，包应能为 `pos` 生成一条带刻度的小横轴，标出格子左右两端对应的值。
5天前12月22日 09:465天前12月22日 09:46

## Turn 3: 对。一旦引入了非等宽列，就一定要考虑图元拉伸放缩的方法问题，我想定义一个通用接口，承载当矩阵内格子长宽比不再为1时各个图元各自的放缩策略。这个思路可行吗？有没有包容度更高、更易于理解使用的方法？

### 🤖 助手

### Claude 已回复：可行，但我不建议让每个图元实现一套“放缩策略”。同一个图元内部，各部分的放缩方式往往不同：误差棒的横线应随格宽拉伸，圆点要保持正圆，端帽高度则跟格高或短边走。给整个图元指定一种策略表达不了这些。
已添加到记忆可行，但我不建议让每个图元实现一套“放缩策略”。**同一个图元内部，各部分的放缩方式往往不同**：误差棒的横线应随格宽拉伸，圆点要保持正圆，端帽高度则跟格高或短边走。给整个图元指定一种策略表达不了这些。
更好的办法是**让每个长度自带单位**，类似 CSS 的相对单位。用户只需认识三个：

- `cw`：格宽
- `ch`：格高
- `cs`：格子短边，凡是“不能变形”的东西都用它
julia
```julia
struct Measure
    w::Float32; h::Float32; s::Float32
end
const cw = Measure(1,0,0); const ch = Measure(0,1,0); const cs = Measure(0,0,1)

Base.:*(a::Real, m::Measure) = Measure(a*m.w, a*m.h, a*m.s)
Base.:+(a::Measure, b::Measure) = Measure(a.w+b.w, a.h+b.h, a.s+b.s)
Base.:-(a::Measure, b::Measure) = a + (-1)*b

resolve(m::Measure, W, H) = m.w*W + m.h*H + m.s*min(W, H)
```
误差棒就变成：
julia
```julia
function draw!(pen, g::ErrorBar, c)
    lo, mid, hi = c.lo*cw, c.mid*cw, c.hi*cw   # 位置随格宽
    y0, t = 0ch, 0.09cs                        # 端帽半高跟短边
    segment!(pen, (lo, y0), (hi, y0); color = c.color)
    segment!(pen, (lo, -t), (lo, t);  color = c.color)
    segment!(pen, (hi, -t), (hi, t);  color = c.color)
    marker!(pen, (mid, y0); size = 0.13cs, color = c.color)  # 永远是正圆
end
```
拉伸行为直接写在代码里，读一眼就知道。单位还能混合，比如 `0.5cw - 0.1cs` 表示“右边缘向内缩一点，缩进量不随格宽变化”。它只是三个系数，类型稳定，也不需要做任何分发。
对不想关心单位的用户，再提供一层整体包装，作用在任意现成图元上：
julia
```julia
Layer(Diamond())              # 默认：铺满格子，跟着拉伸
Layer(Fit(Diamond()))         # 锁定 1:1，居中放进格子
Layer(Fit(Diamond(), 2.0))    # 锁定 2:1
```
这样上一版的 `frame(::Glyph)` 就只用来给出默认值，用户可以在图层上覆盖。
有两件事不要混进单位系统：

1. **跨格可比性**。`cw` 表示“相对本格”，宽列里同样的区间会画得更长。要跨格比较，应在图层上设 `sizeref = :global`，让三个单位都按统一的参照格解析，图元代码不用改。
2. **形态切换**。格子极扁或极窄时，有时需要的不是缩放，而是换画法，例如省略端帽、柱子改横向。可以在通道里提供 `c.aspect` 和 `c.pixelsize`，由图元自己判断。其中 `pixelsize` 依赖窗口尺寸和缩放，实现起来更麻烦，可以放到后期。
线宽继续用屏幕单位，不随格子缩放。
5天前12月22日 09:505天前12月22日 09:50

## Turn 4: 另外，之前讨论的映射体系能否表达非数值的实体关系？

### 🤖 助手

### Claude 已回复：能表达，图元接口不用改，要放宽的是数据层和编码层。我前面的草图默认单元格里是数值，需要改三处：
已添加到记忆matrix-viz-package.md能表达，图元接口不用改，要放宽的是**数据层和编码层**。我前面的草图默认单元格里是数值，需要改三处：

1. **数据层允许任意元素类型**，例如 `Matrix{Float64}`、枚举、`Set{Symbol}` 或自定义结构体。
2. **比例尺增加类别映射**，把类别对应到颜色、marker 或线型。
3. **数据源能取到“对向”的值**，即加一个 `Transposed(name)`，在格子 (i,j) 读取 (j,i)。
你图中的双向箭头可以这样写：
julia
```julia
D = MatrixData(w = W)                  # W[i,j] 表示 i → j 的强度

width = LinearScale(range = (4, 12))   # 线宽（屏幕单位），两个方向共用
enc = (fwd = Value(:w)      => width,
       bwd = Transposed(:w) => width)

struct DualArrow <: Glyph end
frame(::DualArrow) = :fill

function arrow!(pen, x0, x1, y, d; width, color)    # d = ±1 为箭头朝向
    h = 0.1cs
    segment!(pen, (x0, y), (x1, y); width, color)
    segment!(pen, (x1 - d*h, y + h), (x1, y); width, color)
    segment!(pen, (x1 - d*h, y - h), (x1, y); width, color)
end

function draw!(pen, ::DualArrow, c)
    arrow!(pen, -0.35cw,  0.35cw,  0.17ch,  1; width = c.fwd, color = BLUE)
    arrow!(pen,  0.35cw, -0.35cw, -0.17ch, -1; width = c.bwd, color = RED)
end

matrixplot!(ax, D; layers = (
    Layer(DualArrow(); mask = !Diag, encode = enc),
    Layer(Dash();      mask = Diag)))
```
类别关系则换一个比例尺：
julia
```julia
rel = Categorical(:ally => BLUE, :rival => RED, :mentor => GREEN)
Layer(Tile(); encode = (color = Value(:rel) => rel,))
```
有几点设计上要考虑：

- **“无关系”和“未知”要分开**。建议用 `nothing` 表示确认没有关系，`missing` 表示缺数据，两者用不同的掩膜和图元。
- **一格多种关系**（如 `Set`）由自定义图元遍历绘制，几个小圆点或色条并排即可。
- **排序不能假设有数值**。需要允许手动给定顺序、按类别分组，或由用户提供距离函数。
- **图例要能说明角色**。你图里的蓝和红表示方向，不是数值大小，所以要允许图层声明图例条目；线宽还需要另一个图例。
- **双向图会有重复信息**。(i,j) 和 (j,i) 画的是同一对关系，只是上下对调。想省一半空间，可以加 `mask = Upper`。
- **行列可以是不同实体**，例如“人 × 项目”。这时 `Transposed` 没有意义，应直接报错。
这套体系的边界是**一个格子只描述一对实体**。三者以上的关系，或 i 经 k 到 j 这样的路径，矩阵本身就不擅长表达，更适合用网络图或超图，不建议塞进这个包。
5天前12月22日 09:555天前12月22日 09:55

## Turn 5: 接下来是掩膜的问题。我希望对于上三角/下三角矩阵以及带状/随机/枢纽/块状/稀疏形态的矩阵公用一组逻辑。该怎么编排？

### 🤖 助手

### Claude 已回复：可以公用一套：任何掩膜的结果都是一个 nr × nc 的 BitMatrix。各种形态的区别只在于“根据什么生成它”。
已添加到记忆matrix-viz-package.md可以公用一套：**任何掩膜的结果都是一个 `nr × nc` 的 `BitMatrix`**。各种形态的区别只在于“根据什么生成它”。
这要修正我之前的设计。当时掩膜是逐格谓词，做不了“每行取最大的 k 个”或自动找枢纽这类需要看全矩阵的选择。应该改为整张生成：
julia
```julia
struct Mask{F}; f::F; end                       # f(ctx) -> BitMatrix，按显示顺序
evaluate(m::Mask, ctx) = m.f(ctx)::BitMatrix

# 构造器一：只看显示位置
bypos(f) = Mask(ctx -> BitMatrix([f(r, c) for r in 1:ctx.nr, c in 1:ctx.nc]))

# 构造器二：在原始索引空间生成，再随排序置换
bydata(f) = Mask(ctx -> BitMatrix(f(ctx)[ctx.rowperm, ctx.colperm]))
```
两个构造器对应最关键的区别：三角和带状是**版面**属性，排序后位置不变；枢纽、稀疏、随机是**实体**属性，排序后应跟着数据走。
各种形态就都是几行：
julia
```julia
Band(lo, hi) = bypos((r, c) -> lo <= c - r <= hi)
const Diag  = Band(0, 0)
const Upper = Band(1, typemax(Int))
const Lower = Band(typemin(Int), -1)

Hub(rows, cols) = bydata(ctx -> [i in rows || j in cols
                                 for i in 1:ctx.nr, j in 1:ctx.nc])

Blocks(rg, cg)  = bydata(ctx -> rg .== permutedims(cg))    # 行列分组标签

Random(p; seed) = bydata(ctx -> rand(StableRNG(seed), ctx.nr, ctx.nc) .< p)

Sparse(name; tol = 0) = bydata(ctx -> coalesce.(abs.(ctx.data[name]) .> tol, false))

Cells(list) = bydata(ctx -> begin
    B = falses(ctx.nr, ctx.nc)
    for (i, j) in list; B[i, j] = true; end
    B
end)
```
组合只需定义一次，对所有形态生效：
julia
```julia
Base.:&(a::Mask, b::Mask) = Mask(ctx -> evaluate(a, ctx) .& evaluate(b, ctx))
Base.:|(a::Mask, b::Mask) = Mask(ctx -> evaluate(a, ctx) .| evaluate(b, ctx))
Base.:!(a::Mask)          = Mask(ctx -> .!evaluate(a, ctx))

layers = (Layer(Pie();    mask = Upper & Sparse(:value; tol = 0.3)),
          Layer(Number(); mask = Band(-2, -1)),
          Layer(Tile();   mask = Diag | Hub([3], [3])))
```
有几处容易出问题：

- **随机掩膜**必须带种子，并在原始索引空间生成，否则重绘或排序后选中的格子会变。用 `StableRNGs` 可以保证换 Julia 版本后图不变。
- **分块**在任意排序下可能被打散。需要提供按组排序的 `order`，让同组的行列相邻。
- **图层默认允许重叠**，用于叠加星号、叉号。如果想要互斥分区，可以另给一个 `cases(Diag => …, Upper => …, otherwise => …)`，先匹配者优先。
- **超大稀疏矩阵**只遍历 `findall(B)`。掩膜本身仍是稠密的位矩阵，1 万 × 1 万约 12 MB，一般够用。
统一成位矩阵还有一个好处：**区域描边可以通用实现**。对每个选中的格子检查四个邻居，邻居未选中的那条边就画出来。三角的阶梯线、带状边界、corrplot 的聚类矩形框都由同一个 `outline!(mask)` 完成，非等宽布局下也成立。
5天前12月22日 10:085天前12月22日 10:08

## Turn 6: 这个实现是可以，放到现实使用上怎么去合理包装抽象来最大化易用程度的同时还能保留除上文掩膜类型之外自定义掩膜的功能？

### 🤖 助手

### Claude 已回复：思路是入口宽松、内部统一：用户传什么都先经过一个 as_mask 转换，之后包里只处理 AbstractMask。
已添加到记忆matrix-viz-package.md思路是**入口宽松、内部统一**：用户传什么都先经过一个 `as_mask` 转换，之后包里只处理 `AbstractMask`。
用户能看到的是三档，按需深入：
julia
```julia
# 1. 常用形态：Symbol
layers = (:upper => Pie(), :lower => Number(), :diag => Dash())

# 2. 带参数、可组合
layers = (Masks.band(-2, 2) & Masks.nonzero() => Tile(),
          Masks.hub("wt", "mpg")              => Bubble())

# 3. 自定义：直接写函数，不用了解任何内部类型
layers = ((c -> c.row < c.col && c.p < 0.05) => Pie(),)
```
`c` 是当前格子的信息：`row, col`（显示位置）、`i, j`（原始索引）、`rowname, colname`，以及所有数据层在该格的值（`c.value, c.p`）。一个签名同时覆盖位置条件和数据条件。
内部实现：
julia
```julia
abstract type AbstractMask end
function build end        # build(m, ctx) -> Bool 矩阵（显示顺序）

struct CellMask{F} <: AbstractMask; f::F; end      # 逐格判断
build(m::CellMask, ctx) = [coalesce(m.f(cellinfo(ctx, r, c)), false)
                           for r in 1:ctx.nr, c in 1:ctx.nc]

struct MatrixMask{F} <: AbstractMask; f::F; end    # 看全矩阵，原始索引空间
build(m::MatrixMask, ctx) = m.f(ctx.data)[ctx.rowperm, ctx.colperm]

as_mask(m::AbstractMask)            = m
as_mask(f::Function)                = CellMask(f)
as_mask(B::AbstractMatrix{Bool})    = MatrixMask(_ -> B)    # 现成的矩阵也能直接用
as_mask(s::Symbol)                  = as_mask(Val(s))
as_mask(::Val{:upper})              = CellMask(c -> c.col > c.row)
```
需要全矩阵信息的自定义掩膜用 `MatrixMask`，例如每行前 k 大：
julia
```julia
topk(k) = MatrixMask() do d
    B = falses(size(d.value))
    for i in axes(d.value, 1)
        B[i, partialsortperm(view(d.value, i, :), 1:k; rev = true)] .= true
    end
    B
end
```
想发布可复用掩膜包的开发者，可以直接定义 `AbstractMask` 的子类型并实现 `build`。组合运算定义在抽象类型上，所以自定义掩膜自动支持 `&`、`|`、`!`。这会替换上一版的单一 `struct Mask`。
决定好不好用的，还有这几个细节：

- **两个函数参与组合时要先包装**。Julia 里不能对普通函数用 `&`，需要写 `Masks.cell(f) & Masks.upper()`。
- **按名字选行列**。`hub("wt")` 比 `hub(6)` 好用，排序后也不会指错。
- **内置构造器放进子模块 `Masks`**，避免 `diag` 和 `LinearAlgebra` 重名。
- **尽早报错**。尺寸不符、返回值不是布尔、Symbol 拼错，都应在构造或首次求值时给出清楚的提示，并列出可用选项。
- **提供预览**。`preview(mask, D)` 只画出选中的格子，写自定义条件时很省时间。
建议先实现函数、布尔矩阵和几个 Symbol 这三个入口，它们能覆盖多数用法，其余构造器按实际需求再加。
5天前12月22日 10:105天前12月22日 10:10

## Turn 7: 还有一个问题是矩阵上叠层的问题，这意味着要把控如何暴露/包装矩阵绘制后的哪些数据。比如，我要在绘制的矩阵每个格子内加入p值标记（\*\*\*等等），或者显著性符号（×等等），怎么去做数据包装能平衡易用程度与可自定义性，因为在绘制好的矩阵上写的东西不止p值和显著性标记。

### 🤖 助手

### Claude 已回复：关键是只暴露“格子视图”，不暴露绘图缓冲区。多边形、线段数组是内部实现，以后会改；用户真正需要的是每个格子在哪、是什么数据、底下画了什么颜色。
已添加到记忆matrix-viz-package.md关键是**只暴露“格子视图”，不暴露绘图缓冲区**。多边形、线段数组是内部实现，以后会改；用户真正需要的是每个格子在哪、是什么数据、底下画了什么颜色。
同样分三档。
**第一档：现成叠层。** 叠层就是普通的图层，自动跟随排序、掩膜和数据更新：
julia
```julia
matrixplot!(ax, D; layers = (:full => Pie(),),
    overlay = (Stars(:p; levels = (0.05, 0.01, 0.001)),
               Cross(:p; above = 0.05)))
```
**第二档：写一个函数决定标什么。** 返回字符串或 `nothing`，大多数文字标注到这里就够了：
julia
```julia
Annotate(anchor = :bottom) do c
    c.n < 30 ? "n=$(c.n)" : nothing
end

Stars(key; levels) = Annotate(anchor = :topright) do c
    k = count(t -> coalesce(c[key] < t, false), levels)
    k == 0 ? nothing : "*"^k
end
```
非文字的符号（框、三角角标等）沿用之前的 `Custom` 图元，不需要新接口。
**第三档：拿格子数据，自己调用 Makie。**
julia
```julia
plt = matrixplot!(ax, D)
for c in cells(plt)          # 当前状态的快照
    c.value > 0.8 && poly!(ax, c.rect; color = :transparent,
                           strokecolor = :black, strokewidth = 2)
end
```
`cells` 返回的内容应当作为稳定的公开约定：

| 字段 | 用途 |
| --- | --- |
| `row, col` / `i, j` | 显示位置 / 原始索引 |
| `rowname, colname` | 按名字判断 |
| `value, p, …` 或 `c[:p]` | 各数据层在该格的值 |
| `rect` | 非等宽布局后的实际矩形 |
| `fill` | 底层图元的颜色 |
| `anchor(c, :topright; pad)` | 常用定位点 |

快照不会随排序或滑块更新。需要响应式时，让用户对 `plt[:cells]` 节点做 `map!`。
几个实际会碰到的问题：

- **绘制顺序**。我最初说按图元类型全局合批，叠层场景下这样不行：后面图层的多边形可能被前面图层的线盖住。应改为**逐图层合批**，plot 数量只随图层数增长。
- **文字看不清**。深色底上的黑色星号会消失。叠层默认用 `color = :auto`，根据 `fill` 的亮度选黑或白。
- **位置冲突**。数值、星号和叉号不要都默认居中，内置叠层应分配不同的锚点。
- **“隐藏不显著值”不是叠层**。corrplot 的 `insig = "blank"` 用底层图层的掩膜实现即可，例如 `(c -> c.p <= 0.05) => Pie()`。
- **p 值从哪来**。建议包只接收 `p` 矩阵，检验和多重比较校正交给用户或单独的辅助函数。星号的含义取决于用了哪种校正，不应由绘图层替用户决定。
5天前12月22日 10:155天前12月22日 10:15

## Turn 8: 我想到一个办法，可以不用自己实现叠层：p值或者显著性标记本质上还是一个 Matrixplot\!\(\) ，所以按Makie的逻辑直接在其上绘制即可，像显著性标记就是一个 格子内填充文字/不随数值变化而变化的scatter的带条件性掩膜的Matrixplot\(\)，你觉得这个思路会不会更简单、更易于理解一些？

### 🤖 助手

### Claude 已回复：会更简单，我赞成。显著性标记本来就是“带条件掩膜、图元不随数值变化的矩阵图”，不需要另一套 Annotate 概念。用户学会图层和掩膜，就自动学会了叠层。
已添加到记忆matrix-viz-package.md会更简单，我赞成。显著性标记本来就是“带条件掩膜、图元不随数值变化的矩阵图”，不需要另一套 `Annotate` 概念。用户学会图层和掩膜，就自动学会了叠层。
唯一必须解决的是**两次调用的布局要一致**。如果各自独立调用，第二次没带同样的 `order` 和行列权重，或者按 `p` 做了聚类，标记就会落到错误的格子上，而且图看起来完全正常，很难发现。
所以不要靠用户重复传参数，而是让第二次调用**继承第一次的布局**：
julia
```julia
base = matrixplot!(ax, D; order = HClust(:value),
                   layers = (:full => Pie(),))

# 显著性符号：固定的 marker + 条件掩膜
matrixplot!(base; layers = ((c -> c.p > 0.05) => Marker(:xcross),))

# 星号：固定的图元类型，文字由数据决定
matrixplot!(base; layers = (:full => Label(c -> stars(c.p)),))
```
`matrixplot!(base; …)` 这个方法沿用 `base` 的数据、排序和矩形，并作为它的子图。这样排序或数据更新时，叠层会一起动。
叠层调用还需要另外几条默认行为：

- **不重画装饰**。背景、网格线、行列标签和图例只由底图负责。
- **不接受布局参数**。传入 `order` 或权重应直接报错，避免悄悄错位。
- **颜色能看到下层**。`color = :auto` 要读取底图该格的填充色，所以继承的内容里得包括它。
- **绘制顺序按调用顺序**。后画的在上面。
需要把别处的数据叠上来时，可以允许 `matrixplot!(base, D2; …)`，但要检查尺寸，有行列名时按名字对齐，再套用底图的排序。
这样一来，单次调用里的 `layers` 和多次调用其实是同一件事的两种写法。前者适合一次写完，后者适合出图后逐步添加。上一版的 `overlay` 关键字和 `Annotate` 可以去掉，`cells(plt)` 保留作为直接调用原生 Makie 的出口。

## Turn 9: 详细讲讲，“第二次调用继承第一次的布局”，是通过什么方法调用，又是如何实现的？

### 🤖 助手

### Claude 已回复：我先核对一下 ComputeGraph 跨图连接节点的写法，再给出实现。 做法是给 matrixplot!
Checking how a plot method receives its first argument我先核对一下 ComputeGraph 跨图连接节点的写法，再给出实现。
已读取文件, 已搜索网页做法是**给 `matrixplot!` 增加一个以已有 plot 为首参数的方法**。它内部仍然调用普通的 `matrixplot!`，只是把底图的**计算节点**传进去，而不是传节点当前的值。Makie 官方文档说明，recipe 里生成的节点可以像普通属性一样传给另一个 plot。 docs.makie.org

#### 1. Recipe 把布局做成节点
julia
```julia
struct MatrixLayout
    rowperm::Vector{Int}
    colperm::Vector{Int}
    rects::Matrix{Rect2f}          # 按显示顺序
end

@recipe MatrixPlot (matrix,) begin
    layers      = (:full => Tile(),)
    order       = nothing
    rowweights  = nothing
    colweights  = nothing
    layout      = Makie.automatic  # 给定时直接沿用
    underlay    = nothing          # 底图各格的填充色
    decorations = true
end

Makie.convert_arguments(::Type{<:MatrixPlot}, d::MatrixData) = (d,)

function Makie.plot!(p::MatrixPlot)
    map!(p.attributes,
         [:matrix, :order, :rowweights, :colweights, :layout],
         :resolved_layout) do d, order, rw, cw, given
        given === Makie.automatic ? build_layout(d, order, rw, cw) :
                                    check_size(given, d)
    end
    # 后续的边只依赖 :resolved_layout，并产出 :resolved_fills 和各图层缓冲区
    add_layers!(p)
    return p
end
```
`build_layout`、`check_size`、`add_layers!` 是包内部函数，这里省略。

#### 2. 叠层方法
julia
```julia
const LAYOUT_KEYS = (:order, :rowweights, :colweights, :layout)

function matrixplot!(base::MatrixPlot; layers, kwargs...)
    bad = intersect(keys(kwargs), LAYOUT_KEYS)
    isempty(bad) || throw(ArgumentError("叠层沿用底图布局，不能传入 $(bad)"))

    matrixplot!(Makie.parent_scene(base), base.matrix;   # 节点，不是 base.matrix[]
        layers,
        layout      = base.resolved_layout,
        underlay    = base.resolved_fills,
        decorations = false,
        visible     = base.visible,
        kwargs...)
end
```
这个方法的签名比 `@recipe` 自动生成的 `matrixplot!(args...)` 更具体，所以传入底图时会分派到这里。
这里我修正上一条的一个说法：叠层最好**加到同一个 scene**，而不是作为底图的子图。给已经显示的 plot 追加子图，后端是否会立即渲染我没有把握；加到 scene 是常规路径。数据和布局靠节点连接，显隐靠 `visible` 传递，仍然能联动。

#### 3. 更新如何传播
julia
```julia
base  = matrixplot!(ax, D; layers = (:full => Pie(),))
stars = matrixplot!(base; layers = (:full => Label(c -> stars_text(c.p)),))

update!(base; order = HClust(:value))   # 只改底图
```

```
base.order ─→ base.resolved_layout ─┬─→ 底图图元
                                    └─→ stars.layout ─→ 叠层图元
```
叠层自己不计算排序，读的就是底图的结果，所以不会错位。反过来写 `matrixplot!(ax, D; layout = base.resolved_layout[])` 传的是当时的快照，底图重排后叠层会停在原处。
以上代码没有运行过。实现后建议先做一个最小验证：在 GLMakie 窗口里先画底图和叠层，再 `update!` 排序，确认两者一起移动，然后用 CairoMakie 导出一次，检查叠放顺序。

## Turn 10: 接下来是坐标轴问题。Makie 是有 对齐坐标轴选项的，目的就是可以将位于同一数据的不同可视化结果统一起来。Matrixplot\!\(\) 要怎么与外界其他图表共享坐标轴？

### 🤖 助手

### Claude 已回复：我先查一下 Makie 现有树状图的接口，这决定聚类树该怎么接。 linkxaxes!
Working out how the matrix coordinates map to the axes我先查一下 Makie 现有树状图的接口，这决定聚类树该怎么接。
已搜索网页, 已更新记忆`linkxaxes!` / `linkyaxes!` 只统一**数值范围**，并不知道某个位置代表哪一行。所以除了链接坐标轴，包还要公开一套**位置约定**：

- 列宽按均值归一化，x 范围是 `[0.5, nc+0.5]`。等宽时第 k 列中心正好是 k，和 `heatmap`、`barplot` 的习惯一致。
- 第 1 行在上方，所以等宽时第 r 行中心是 `nr+1-r`。
- `resolved_layout` 公开 `colperm, rowperm, colcenters, rowcenters, colwidths, rowheights, coltree, rowtree`。外部图表一律读它，不自己假设 `1:n`。
另外要修正我前面“坐标轴用 `DataAspect()`”的建议。它会把矩阵轴的绘图区缩小，旁边的树状图轴不会跟着缩，结果对不齐。**应改为用布局尺寸保证正方形**。
julia
```julia
nr, nc = size(D.value)
cell = 60

fig = Figure()
axm = Axis(fig[2, 2])                    # 矩阵
axt = Axis(fig[1, 2])                    # 列树
axl = Axis(fig[2, 1], xreversed = true)  # 行树，根在左侧

base = matrixplot!(axm, D; order = HClust())

linkxaxes!(axm, axt)
linkyaxes!(axm, axl)
limits!(axm, 0.5, nc + 0.5, 0.5, nr + 0.5)

colsize!(fig.layout, 1, Fixed(160));  colsize!(fig.layout, 2, Fixed(cell * nc))
rowsize!(fig.layout, 1, Fixed(160));  rowsize!(fig.layout, 2, Fixed(cell * nr))
colgap!(fig.layout, 4);               rowgap!(fig.layout, 4)

for ax in (axt, axl)
    hidedecorations!(ax); hidespines!(ax)
end
resize_to_layout!(fig)
```
树状图自己画线段最稳妥，这样叶子能准确落在非等宽格子的中心：
julia
```julia
# leafpos 按显示顺序给出；h 是 Clustering.jl 的 Hclust
function dendro_segments(h, leafpos)
    pos = zeros(length(leafpos));  pos[h.order] .= leafpos
    x = zeros(size(h.merges, 1))
    node(m) = m < 0 ? (pos[-m], 0.0) : (x[m], Float64(h.heights[m]))
    segs = Point2f[]
    for k in axes(h.merges, 1)
        (a, ha), (b, hb) = node(h.merges[k, 1]), node(h.merges[k, 2])
        H = h.heights[k]
        append!(segs, Point2f[(a, ha), (a, H), (b, H), (b, hb), (a, H), (b, H)])
        x[k] = (a + b) / 2
    end
    return segs
end

top  = map(L -> dendro_segments(L.coltree, L.colcenters), base.resolved_layout)
left = map(L -> reverse.(dendro_segments(L.rowtree, L.rowcenters)), base.resolved_layout)
linesegments!(axt, top)
linesegments!(axl, left)
```
树必须就是排序所用的那一棵，否则连线会交叉。因此 `HClust()` 要把树存进布局，而不是只返回一个置换。Makie 也有 `dendrogram` recipe，但我没有核对它的接口能否接收非等距叶位和 `Hclust`。
其他边缘图表同理，关键是**数据也要跟着置换**：
julia
```julia
pos = map(L -> L.colcenters, base.resolved_layout)
val = map(L -> totals[L.colperm], base.resolved_layout)   # totals 按原始列顺序
barplot!(axt2, pos, val)                                   # axt2 同样 linkxaxes!
```
非等宽时还要把 `colwidths` 传给柱宽。
易用性上，建议把上面的样板封装起来：
julia
```julia
g = matrixgrid(fig[1, 1], D; cell = 60, top = 160, left = 160, order = HClust())
dendrogram!(g.top, g.matrix)
dendrogram!(g.left, g.matrix)
```
`matrixgrid` 负责建轴、链接、定尺寸和隐藏装饰；想自由排版的用户仍然可以用 `linkxaxes!` 和 `resolved_layout` 手动接。颜色条和图例放在第三列，避免挤占矩阵的宽度。以上代码没有运行过。
5天前12月22日 14:465天前12月22日 14:46

## Turn 11: 接下来是矩阵的分类问题，分类就需要先排序，至少先有规律，才能分块/分类/加上黑框。要解决的：1\. 我希望矩阵的排序算法以一个接口接入（且可以选择仅行排序或者列排序），使得其他人能用自己开发的分类算法；2\. 排序也可以在绘图之前完成，直接传入的是排序后的矩阵；3\. 怎么识别矩阵的规律，以分块？

### 🤖 助手

### Claude 已回复：建议把流程拆成三个独立步骤：排序决定顺序，分割决定在哪里切开，样式决定画黑框还是拉开间隙。三者可以分别替换。
已添加到记忆matrix-viz-package.md建议把流程拆成三个独立步骤：**排序**决定顺序，**分割**决定在哪里切开，**样式**决定画黑框还是拉开间隙。三者可以分别替换。

### 一、排序接口
julia
```julia
abstract type AbstractOrdering end

struct OrderResult
    perm::Vector{Int}
    tree::Union{Nothing, Clustering.Hclust{Float64}}
end

# 约定：对 X 的“行”排序；列排序时包会传入 permutedims(X)
function seriate end

struct HClustOrder <: AbstractOrdering; linkage::Symbol; end
HClust(; linkage = :average) = HClustOrder(linkage)

function seriate(m::HClustOrder, X)
    d = [norm(a - b) for a in eachrow(X), b in eachrow(X)]
    h = hclust(d; linkage = m.linkage, branchorder = :optimal)
    OrderResult(h.order, h)
end

seriate(f::Function, X)         = OrderResult(f(X), nothing)   # 用户函数
seriate(p::Vector{Int}, X)      = OrderResult(p, nothing)      # 现成置换
seriate(::Nothing, X)           = OrderResult(collect(axes(X, 1)), nothing)
```
用户接自己的算法，写个返回置换的函数即可；需要带参数或带树时再定义子类型。
julia
```julia
order = (rows = HClust(), cols = nothing)          # 只排行
order = (rows = X -> sortperm(vec(sum(X; dims = 2))),)
order = HClust()                                   # 行列各自排序
```
对称矩阵应默认行列共用一个置换，避免对角线被打散。相关矩阵常用 `1 - r` 作距离，上面的欧氏距离只是默认示例。corrplot 的 AOE、FPC 可以作为内置子类型。

### 二、预先排好序的输入
默认 `order = nothing` 就是保持原样。风险在于用户只排了主矩阵，忘了同步 `p` 层和标签。所以应提供一个整体置换函数：
julia
```julia
D2 = reorder(D; rows = myperm, cols = myperm)      # 所有数据层和标签一起动
matrixplot!(ax, D2; split = (rows = [3, 3], cols = [3, 3]))
```

### 三、识别分块
排序只是让相似的行相邻，边界要另外找。分割接口统一返回**连续各块的大小**，来源可以是：

- 用户直接给定，如 `[3, 3]`。
- 切聚类树（`cutree`），适合层次聚类排序。
- **对已排序矩阵做连续分段**。它不需要树，对任何排序和预排序输入都适用，适合作默认。
分段就是找 k 段，使段内各行与段均值的偏差平方和最小，用动态规划可以求到精确解：
julia
```julia
function segment_rows(X, k)                        # X 已排序
    n = size(X, 1)
    cost(a, b) = (S = @view X[a:b, :]; sum(abs2, S .- mean(S; dims = 1)))
    F = fill(Inf, k, n); start = ones(Int, k, n)
    F[1, :] .= [cost(1, j) for j in 1:n]
    for s in 2:k, j in s:n, i in s:j
        v = F[s-1, i-1] + cost(i, j)
        v < F[s, j] && (F[s, j] = v; start[s, j] = i)
    end
    sizes, j = Int[], n
    for s in k:-1:1
        i = start[s, j]; pushfirst!(sizes, j - i + 1); j = i - 1
    end
    return sizes
end
```
列分割传 `permutedims(X)`。k 可以由用户指定，或用轮廓系数、带惩罚项的准则自动选。
需要注意，**任何数据都能被切出 k 块，包括纯噪声**。自动分块应同时给出质量指标（如轮廓系数），让用户判断是否可信。带状、枢纽这类结构也不是分块算法能识别的，需要各自的检测方法，建议先只做分块。

### 四、黑框与分块共用结果
julia
```julia
matrixplot!(ax, D; order = HClust(), split = Segments(k = 2),
            blockstyle = Frame(which = :diagonal))   # 左图
            # blockstyle = Gap(0.4)                  # 右图
```
黑框只是叠加描边，不改布局。分块间隙会改变格子中心和总范围，所以必须写进 `MatrixLayout`。树状图和边缘图读 `colcenters` 即可自动对齐，之前写死的 `nc + 0.5` 则应改为读布局给出的 `xlims`、`ylims`。以上代码没有运行过。
5天前12月22日 15:045天前12月22日 15:04

## Turn 12: 一旦牵扯到分块，岂不是坐标轴分布就改变了？为了适应 linkaxs ，上文提到的坐标轴数据要做什么修改？

### 🤖 助手

### Claude 已回复：是的。有间隙后，中心不再等距，总范围从 n 变成 n + gap × (块数 − 1)。所以要改的是：坐标不能在任何地方用公式推算，一律由布局给出。
Updating axis limits and grid sizing on layout changes是的。有间隙后，中心不再等距，总范围从 `n` 变成 `n + gap × (块数 − 1)`。所以要改的是：**坐标不能在任何地方用公式推算，一律由布局给出**。

#### 1. 布局按行、列各给一套轴描述
这会替代前面的 `colcenters`、`rowcenters` 等零散字段：
julia
```julia
struct AxisLayout
    perm::Vector{Int}
    centers::Vector{Float64}           # 按显示顺序
    widths::Vector{Float64}
    blocks::Vector{UnitRange{Int}}     # 每块包含的显示位置
    lims::Tuple{Float64,Float64}
    tree::Union{Nothing,Clustering.Hclust{Float64}}
end

function axis_layout(weights, sizes, gap; perm, tree = nothing, flip = false)
    w  = weights[perm] ./ mean(weights)            # 平均格宽为 1
    id = reduce(vcat, [fill(k, s) for (k, s) in enumerate(sizes)])
    stops = 0.5 .+ cumsum(w) .+ gap .* (id .- 1)
    centers, lims = stops .- w ./ 2, (0.5, stops[end])
    flip && (centers = sum(lims) .- centers)       # 行：第 1 行在上
    ends = cumsum(sizes)
    blocks = [e-s+1:e for (s, e) in zip(sizes, ends)]
    AxisLayout(perm, centers, w, blocks, lims, tree)
end
```
`MatrixLayout` 就变成 `x::AxisLayout` 和 `y::AxisLayout`。

#### 2. 范围、尺寸、刻度一起响应
只改 `limits!` 不够。总长度变了，绘图区的像素尺寸也要跟着变，否则格子不再是正方形。这段应放进 `matrixgrid`：
julia
```julia
on(base.resolved_layout; update = true) do L
    limits!(axm, L.x.lims..., L.y.lims...)
    colsize!(fig.layout, 2, Fixed(cell * (L.x.lims[2] - L.x.lims[1])))
    rowsize!(fig.layout, 2, Fixed(cell * (L.y.lims[2] - L.y.lims[1])))
    axm.xticks = (L.x.centers, D.colnames[L.x.perm])
    axm.yticks = (L.y.centers, D.rownames[L.y.perm])
    resize_to_layout!(fig)
end
```
链接的边缘轴会自动跟随范围。

#### 3. 外部图表

- **柱状图、散点**：位置用 `centers`，柱宽用 `widths`，间隙自然空出来。
- **折线**：会跨过间隙连起来，让人误以为两块之间是连续的。应按块插入 `NaN` 断开：
julia
```julia
broken(a, v) = reduce(vcat,
    [[Point2f.(a.centers[b], v[a.perm[b]]); Point2f(NaN, NaN)] for b in a.blocks])

lines!(axt, map(L -> broken(L.x, totals), base.resolved_layout))
```

- **树状图**：传 `L.x.centers` 和 `L.x.tree` 即可对齐，行树传 `L.y`。跨块的连线会横跨间隙，这是合理的。如果分块不是由这棵树切出来的，树的子树未必与块边界一致。
我不建议用自定义 `xscale` 把间隙藏进坐标变换，让外部继续用 `1:n`。这样柱宽和线段会在间隙处被悄悄扭曲，出了问题也难查。显式读取布局更稳妥。以上代码没有运行过。
5天前12月22日 15:115天前12月22日 15:11

---

*Exported from [Voyager](https://github.com/voyager-crew/voyager)*  
*Generated on December 27, 2026 at 12:10 AM*