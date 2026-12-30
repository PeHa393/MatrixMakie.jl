# L3a 映射

L3a 负责将矩阵元素、命名数据层、行列属性、统计量及布局属性映射为图元能够接受的参数。

- **数据源决定映射什么。**
- **尺度决定如何映射。**
- **图元决定映射到什么。**

三者可以独立定义、替换和复用。内置图元与用户自定义图元共享同一套映射机制。

## 1. 映射架构

映射过程由数据提取、数据派生、尺度准备、逐值映射和参数组合构成。

```text
           本层数据 + 共享行列元数据 + 共享布局
                            │
                            ▼
                      数据来源 Source
                            │
                     数据提取与派生
                            │
                            ▼
                       映射尺度
                ┌───────────┼───────────┐
                ▼           ▼           ▼
              Scale       Levels       Bins
                └───────────┼───────────┘
                            │
                         prepare
                            │
                            ▼
                       已准备的尺度
                     ┌──────┴──────┐
                     ▼             ▼
                  逐格参数       M1 图例
                     │
                     ▼
                  逐格编码 ── nothing → 跳过
                     │
             channels::NamedTuple
                     ▼
         Recipe 处理缺失、合并样式 → params → L4
```

用户通常通过 `encode` 定义映射关系，每项采用 `图元参数 = 数据来源 => 映射尺度` 的语法。

```julia
encode = (
    size = :n => log10,
    color = :value => sqrt,
    marker = :kind => Levels(
        0 => :rect,
        1 => :utriangle,
        2 => :circle
    )
)
```

映射系统无需预先注册 `size`、`color`、`marker` 等通道名称。图元接受的任意关键字参数均可参与映射。

## 2. 数据来源与派生变换

数据来源通过 `Source` 表达，允许在确定映射值域之前进行数据提取与派生计算。

| 写法 | 含义 |
|---|---|
| `:value => scale` | 使用主矩阵，等价于 `Source(:value) => scale` |
| `:p => scale` | 使用命名数据层 `p`，等价于 `Source(:p) => scale` |
| `Value()` | 主矩阵数据源 |
| `Value(abs)` | 主矩阵元素的绝对值，等价于 `Source(:value, abs)` |
| `Source(:value, sign)` | 主矩阵元素的符号 |
| `Source(:estimate, x -> x.variance)` | 提取结构体字段 |
| `Source(c -> c.data.upper - c.data.lower)` | 从单元格上下文计算区间宽度 |
| `Source(c -> c.rowdata.importance)` | 从当前格子的原始行取得共享属性，按上下文来源准备尺度 |

**统计范围。** 普通映射直接写 `color = :value => identity` 即可。这里的 `:value` 等价于 `Source(:value)`，默认使用 `scope=:all`。包根据存储结构自动选择统计方法，同一矩阵在稠密与稀疏存储下默认使用相同的观测。

只有需要改变尺度准备所用的观测时，才在 `Source` 上指定 `scope`。

| `scope` | 参与统计的原始位置 | 隐式零 | 显式零 |
|---|---|---|---|
| `:all`（默认） | 完整矩阵 | 包含 | 包含 |
| `:stored` | 显式存储的条目，稠密矩阵等同于 `:all` | 排除 | 包含 |
| `:nonzero` | 原始值非零的条目 | 排除 | 排除 |

```julia
nz = Source(:value; scope=:nonzero)
encode = (size = nz => sqrt, color = :value => identity)
```

尺寸按非零观测准备，颜色仍按全部观测准备。两者共享原始矩阵，`scope` 不筛选绘制位置，不改变逐格读取的原值。控制哪些格子实际参与绘制，见 [L3b 掩膜](L3b-掩膜.md#1-掩膜与映射的关系)。

准备尺度时，先按原始数据选择范围，再对有效原值执行派生变换，最后用有效派生值准备尺度。判断非零前先排除无效原值。例如，`Source(:value, x -> x + 1; scope=:nonzero)` 从 `[0, 1, 2, 3]` 选出 `[1, 2, 3]`，派生值为 `[2, 3, 4]`，自动值域为 `(2, 4)`。

数据来源可独立定义和重复使用。同一个派生数据源可以绑定多个具有不同含义的映射尺度。

```julia
direction = Source(:value, sign)
magnitude = Source(:value, abs)

encode = (
    angle = direction => Levels(
        -1 => -π/4,
         0 => 0.0,
         1 => π/4
    ),
    ratio = magnitude => Scale(range=(1, 5)),
    color = magnitude => identity
)
```

**行列属性。** `:group => scale` 始终读取当前绑定的同名矩阵。行列属性通过 [CellContext](L1-数据.md#3-单元格上下文) 的 `c.rowdata.group`、`c.coldata.group` 分别取得，`c.rowgroup`、`c.colgroup` 则由布局选择。可在来源、逐通道函数、整体编码和分组函数中使用。例如，沿用 [L1 示例](L1-数据.md#行列元数据与字段引用)，`color = c -> c.rowdata.group == :A ? :red : :blue` 直接给出颜色。

`Source(c -> ...)` 接受 L1 与 L2 共同提供的 `CellContext`。函数可以组合多个数据层、预计算统计量及布局属性，返回的派生值仍参与尺度准备和逐值映射。此类来源没有唯一的原始矩阵，第一阶段仅支持 `scope=:all`，指定其他范围时报错。下例假设行和非零、行内占比非负且区间宽度为正。

```julia
encode = (
    size = Source(c -> c.value / rowsum[c.i]) => sqrt,
    alpha = Source(c -> abs(c.row - c.col)) => Scale(range=(1, 0)),
    color = Source(c -> c.data.upper - c.data.lower) => log10
)
```

上下文来源按格子统计。例如 `Source(c -> c.rowdata.importance)` 在 `m × n` 的完整矩阵中，每个有效行值贡献 `n` 次观测。按列属性取值时，每个有效列值贡献 `m` 次。对依赖频数的尺度需保留这些重数。

依赖布局属性的数据源应在相关布局变化时重新准备尺度。例如，排序可能改变某个元素到显示对角线的距离。任意函数的原始变量含义无法自动推断时，由用户为 M1 补充说明或指定图例样本。

**图例的来源依赖。** 上例的 `rowsum[c.i]` 和 `abs(c.row - c.col)` 需要真实索引。只指定 `value`、`upper` 和 `lower` 无法求出这两个通道。若原始变量样本缺少编码所需的字段，指出缺少的字段，提示补充固定变量或改用 [M1 的 `cells` 或 `samples`](M1-图例.md#5-图例采样与固定变量)。不虚构索引、分组或布局值，不自动切换样本来源。字段存在且值为 `missing` 时，仍按正常缺失规则处理。

**无效观测。** 对具名来源 `Source(:name, g)`，原值为 `missing` 或非有限数值（`NaN`、`±Inf`）时直接传播缺失，避免对缺失对象取字段。派生结果也按同一规则检查。需要自行识别或替代原值时，可用 `Source(c -> ...)` 访问完整上下文。替代后的有效来源值参与尺度准备，直接在通道函数中给出的最终参数不参与尺度准备。用户函数抛出的异常正常传出。

## 3. 连续映射的数学模型

| 概念 | 作用 | 示例 |
|---|---|---|
| Source | 选择数据来源 | `:value`、`:p`、`:n` |
| Transform | 提取或派生数据 | `abs`、`sign`、结构体字段 |
| Scale | 控制数值与视觉参数的变化关系 | `identity`、`sqrt`、`log10` |
| Range | 确定目标参数范围 | `(1, 5)`、`(0, π)` |

设原始值为 `x`，派生函数为 `g`，尺度基函数为 `f`，派生后的输入值域为 `[a, b]`，输出范围的端点为 `l` 和 `h`。对于非退化输入域内的值，依次计算派生值、变换空间中的归一化位置和目标参数。

```julia
v = g(x)
t = (f(v) - f(a)) / (f(b) - f(a))
y = l + (h - l) * t
```

例如，以下映射先取绝对值，再用平方根尺度归一化，最后将结果插值到椭圆轴比范围 `[1, 5]`。

```julia
ratio = Source(:value, abs) => Scale(
    sqrt;
    domain = (0, 1),
    range = (1, 5)
)
```

连续尺度的基函数应在选定输入域上有定义、连续且严格单调。默认使用 `identity`、自动输入值域和输出范围 `(0, 1)`。交换输出端点可实现反向映射。输入端点重合时按[第 10 节](#10-输入值域与尺度共享)处理，避免除以零。

**平方根尺度与气泡面积。** [气泡的 `size`](L4-图元.md#5-内置图元与通用-marker) 控制直径。设观测为 `[1, 4, 9]`，输出范围为 `(0, 1)`。以下三种编码在同一尺寸参照下产生不同的直径比例。

| 编码意图 | 直径比例 | `x=1` | `x=4` | `x=9` |
|---|---|---:|---:|---:|
| 先开平方再按观测范围归一化 | `(sqrt(x) - 1) / 2` | 0 | 0.500 | 1 |
| 面积正比于相对下界 1 的增量 | `sqrt((x - 1) / 8)` | 0 | 0.612 | 1 |
| 面积正比于原始值 | `sqrt(x / 9)` | 0.333 | 0.667 | 1 |

第一种可写 `:value => sqrt`。第二种在已知下界为 1 时可写 `Source(:value, x -> x - 1) => Scale(sqrt; domain=(0, 8))`。第三种适用于非负数据，固定输入下界和输出起点为零，让上界随数据更新。

```julia
encode = (size = :value => Scale(sqrt; domain=(0, nothing), range=(0, 0.8)),)
```

这里把最大直径调整为短边的 80%。设有效最大值为 `b > 0`，则 `size = 0.8 * sqrt(x / b)`。短边均为 60 时，三个直径分别为 16、32、48，圆面积比为 `1:4:9`。若各格短边不同，只有面积除以各自短边的平方后才与原值成正比。跨格比较绝对面积需要相同的尺度和统一的尺寸参照。

## 4. 数据派生与尺度变换的区别

数据派生决定需要表达的数据性质，尺度变换决定该性质如何控制视觉参数。

```julia
A = [-1.0, -0.5, 0.0, 0.5, 1.0]
```

若直接写 `size = :value => abs`，连续尺度公式中的分母为 `abs(1) - abs(-1) = 0`。`abs` 在这个跨零输入域上不具备单调性。

应将绝对值运算放在数据来源侧。

```julia
size = Source(:value, abs) => Scale()
```

先得到派生数据 `[1.0, 0.5, 0.0, 0.5, 1.0]`，再根据派生数据确定输入值域 `[0, 1]`。取符号、绝对值、结构体字段提取及其他可能改变数据性质的操作均遵循这一原则。

## 5. 连续尺度 `Scale`

借鉴 Makie 坐标轴尺度的设计，允许用户直接提供 Julia 数学函数作为连续尺度的基函数。

| 写法 | 映射方式 |
|---|---|
| `:value => identity` | 线性归一化，等价于 `:value => Scale(identity)` 或 `:value => Scale()` |
| `:value => sqrt` | 平方根尺度 |
| `:value => log10` | 常用对数尺度，等价于 `:value => Scale(log10)` |
| `:value => log1p` | `log(1+x)` 尺度 |
| `:value => Makie.pseudolog10` | 伪对数尺度 |
| `:value => Makie.Symlog10(0.1)` | 对称对数尺度 |
| `:value => Scale(range=(1, 5))` | 指定输出范围 |

**显式指定输入值域与输出范围**

```julia
size = :n => Scale(
    log10;
    domain = (1, 10000),
    range = (0.1, 0.9)
)
```

| 输入值 | 1 | 10 | 100 | 1000 | 10000 |
|---|---|---|---|---|---|
| 输出值 | 0.1 | 0.3 | 0.5 | 0.7 | 0.9 |

反向映射只需交换输出端点，适用于表达距离、误差、不确定性等与视觉参数负相关的变量。

```julia
size = :n => Scale(log10; domain=(1, 10000), range=(0.9, 0.1))
```

**固定一个输入端点。** `domain` 中的 `nothing` 表示由有效观测确定该端点。例如 `domain=(0, nothing)` 固定下界、自动求最大值，`domain=(nothing, 100)` 自动求最小值、固定上界。端点的准备与退化情形见[第 10 节](#10-输入值域与尺度共享)。

**超出输入值域**

`outside` 控制超出已确定输入值域的值如何映射，默认采用 `:clamp`，对固定单端的值域同样适用。以 `Scale(domain=(0, 1), range=(0, 10), outside=:clamp)` 为例。

| 策略 | 输入 `1.2` 的结果 | 含义 |
|---|---|---|
| `:clamp` | `10` | 将输入截断至边界 |
| `:extend` | `12` | 按尺度继续外推 |
| `:error` | 报错 | 严格限制输入范围 |

内置 `Scale` 对无效观测直接返回 `missing`，不进入变换、截断或插值。对有限输入，基函数的数学定义域优先于 `outside` 策略。对数尺度收到非正数、平方根尺度收到负数时明确报错，不能截断或按缺失跳过。显式 `domain` 的端点也必须满足基函数定义域。

**自定义数学基函数**

用户可以直接定义连续基函数，也可以定义带参数的基函数构造器。

```julia
saturate(x) = x / (10 + x)
saturation(k) = x -> x / (k + x)

encode = (
    size = :value => saturate,
    alpha = :value => saturation(20)
)
```

对于需要反向变换的场景，允许使用 Makie 的 `ReversibleScale`。

```julia
s = Makie.ReversibleScale(log1p, expm1)
encode = (size = :value => s,)
```

用户提供基函数后，尺度准备、归一化和输出范围插值由 L3a 统一完成。

## 6. 离散映射 `Levels` 与 `Bins`

三类基础尺度都可以放在 `=>` 右侧。

| 尺度 | 输入 | 输出 | 方法 |
|---|---|---|---|
| `Scale` | 连续数据 | 连续参数 | 变换、归一化、插值 |
| `Levels` | 离散类别 | 任意参数 | 精确查表 |
| `Bins` | 连续数据 | 离散参数 | 阈值分段 |

**类别映射 `Levels`**

```julia
shape = Levels(
    0 => :rect,
    1 => :utriangle,
    2 => :circle
)

encode = (marker = :kind => shape,)
```

类别映射也可以控制颜色、角度及其他任意图元参数。

```julia
direction = Levels(
    :north => π/2,
    :east  => 0.0,
    :south => -π/2,
    :west  => π
)
```

输出值允许为目标图元能够接受的任意 Julia 对象。`Levels` 和 `Bins` 收到无效观测时直接返回 `missing`，不查表、不分段。`Levels` 收到有效但未知的类别时默认报错。

**阈值映射 `Bins`**

```julia
stars = Bins(
    [0.001, 0.01, 0.05],
    ["***", "**", "*", ""]
)

encode = (text = :p => stars,)
```

阈值严格递增，输出项数量比阈值数量多一。等于阈值的输入归入右侧区间。

| 输入范围 | 输出 |
|---|---|
| `p < 0.001` | `"***"` |
| `0.001 ≤ p < 0.01` | `"**"` |
| `0.01 ≤ p < 0.05` | `"*"` |
| `p ≥ 0.05` | `""` |

数值类别和阈值比较都视 `-0.0` 与 `0.0` 相等。`Levels` 中重复定义两种零会报错，`sign(-0.0)` 命中零类别。`Bins` 通过 `searchsortedlast(thresholds, x; lt=<)` 使两种零都进入零阈值的右档。同样的机制可以控制形状和线宽。

```julia
marker = :value => Bins(
    [-0.5, 0.5],
    [:dtriangle, :circle, :utriangle]
)

linewidth = :p => Bins(
    [0.01, 0.05],
    [3.0, 2.0, 0.5]
)
```

## 7. 映射参数的组合与覆写

`encode` 通常采用 `NamedTuple`，允许常量、显式尺度和逐通道函数混合使用。

```julia
encode = (
    color = :steelblue,
    size = :n => sqrt,
    angle = c -> sign(c.value) * π/4,
    linewidth = :p => Bins([0.05], [2.0, 0.5])
)
```

| 写法 | 求值方式 | 自动归一化 |
|---|---|---|
| `color = :red` | 常量原样传入 | 否 |
| `color = :value => identity` | 线性映射到默认输出范围 `(0, 1)` | 是 |
| `color = c -> c.value` | 直接返回数值，绘制时须指定 `colorrange` | 否 |
| `size = :n => sqrt` | 根据数据源及尺度计算 | 是 |
| `size = Source(c -> c.data.n) => sqrt` | 先求数据源函数，再应用连续尺度 | 是 |
| `marker = :kind => Levels(...)` | 类别查表 | 否 |
| `text = :p => Bins(...)` | 阈值分段 | 否 |
| `size = c -> sqrt(c.value)` | 直接计算数值，单位由图元参数决定 | 否 |
| `size = 12px` | 保留固定显示长度 | 否 |
| `size = c -> c.value * cs - 2px` | 返回延迟解析的混合长度 | 否 |

**尺寸参数。** L3a 保留普通数值和带单位的长度表达式。以气泡为例，`size = :n => sqrt` 输出的数值表示直径占短边的比例。显式写 `size = 0.5cw` 时改用格宽作为参照。普通数值的含义见 [L4 参数表](L4-图元.md#5-内置图元与通用-marker)。

Recipe 在合并 `glyph_style` 和 `channels` 时保留参数的原值和单位。`params` 表示已确定的图元参数，其中的长度仍可带单位。L3a 与 Recipe 均不预乘格子尺寸，图元在获得当前 `pen` 后使用 [L5 的 `resolve(x, pen, unit)`](L5-绘制.md#4-相对长度与单位解析) 完成换算。

**颜色参数。** `domain` 描述进入尺度的派生值，`range` 描述编码输出的两个端点，`colorrange` 指定色板起点和终点对应的数值。以 `color` 为例，`strokecolor` 等颜色通道独立遵循同一规则。

| 通道结果 | 如何确定色域 |
|---|---|
| 具体颜色，包括 `Levels`、`Bins` 或函数返回的具体颜色 | 直接使用，不经过连续色板 |
| 数值且尺度声明了输出端点 `(l, h)` | 使用 `minmax(l, h)`。显式 `colorrange` 与之不一致时报错 |
| 数值且没有已知输出范围，包括数值常量、逐通道函数、整体编码返回的数值 | 必须显式提供该通道的 `colorrange`，缺少时报告图层及通道名 |

例如，下面两种写法分别按实际观测范围和固定的理论范围为相关系数的绝对值着色。

```julia
matrixplot(R; glyph=Bubble(), encode=(color=Source(:value, abs) => identity,))
matrixplot(R; glyph=Bubble(), encode=(color=c -> abs(c.value),), colorrange=(0, 1))
```

若有效绝对值为 `[0.2, 0.5, 0.8]`，第一种输出 `[0, 0.5, 1]`，第二种保留 `[0.2, 0.5, 0.8]`。需要自动统计时使用 `Source` 和尺度。直接编码函数只在正常求值时调用，不为猜测色域额外扫描矩阵。

准备阶段校验已知的配置冲突。函数返回类型事先未知时，按下述缺失规则处理，在首次需要使用有效数值颜色时检查色域。返回具体颜色的通道无需色域。整体编码返回 `nothing` 时照常跳过该格。

**显式参数缺失。** 逐通道函数和整体 `encode(c)` 直接读取原始上下文。只检查当前图层实际给出的参数，不根据主矩阵是否缺失预先跳过单元格。

| 求值结果 | 当前图层的处理 |
|---|---|
| 未指定参数 | 沿用适用样式和图元默认值 |
| 用户已返回有效替代值 | 直接使用 |
| 已知颜色通道缺失 | 按 [M2 的 `missingcolor`](M2-样式.md#5-颜色与色板) 替代，未设置时跳过图元 |
| 其他显式参数为 `missing` 或非有限数值 | 跳过整个图元，即使同名参数有默认值 |
| 整体编码返回 `nothing`，或整组参数映射得到 `missing` | 跳过整个图元 |

例如，下例给缺失的尺寸指定固定比例。颜色仍由独立的尺度处理。

```julia
encode = (
    size = c -> ismissing(c.value) ? 0.3 : sqrt(c.value),
    color = :value => identity
)
```

使用 Julia 原生 `NamedTuple` 展开语法组合或覆写现有映射，无需额外设计继承机制。

```julia
base = (
    angle = Value(sign) => Levels(
        -1 => -π/4,
         0 => 0.0,
         1 => π/4
    ),
    ratio = Value(abs) => Scale(
        domain = (0, 1),
        range = (1, 5)
    ),
    color = Value(abs) => identity
)
```

替换颜色映射。

```julia
custom = (;
    base...,
    color = :p => Scale(
        log10;
        domain = (1e-6, 1),
        range = (1, 0)
    )
)
```

增加样本量映射。

```julia
with_n = (;
    base...,
    major = :n => Scale(
        sqrt;
        domain = (0, 100),
        range = (0, 0.86)
    )
)
```

## 8. 整体映射与多参数映射

多个图元参数共享相同的复杂计算时，允许使用整体映射函数 `encode(c)`，一次返回显式参数集合 `channels`。函数直接给出的通道值不再自动归一化。

```julia
function corr_encoding(c)
    r = c.value
    t = abs(r)

    return (
        angle = sign(r) * π/4,
        ratio = 1 + 4t,
        color = t
    )
end

matrixplot!(ax, A;
    glyph = ellipse!,
    encode = corr_encoding,
    colorrange = (0, 1)
)
```

整体编码函数返回 `NamedTuple` 或 `nothing`，其他返回类型明确报错。空参数和跳过有不同的含义。

| 整体编码结果 | 处理方式 |
|---|---|
| `nothing` | 跳过当前图层的这个单元格 |
| `NamedTuple()` | 继续绘制，使用适用样式及图元自身的默认值 |
| `(color=:red,)` | 覆盖同名样式，其余参数沿用默认值 |
| `(color=missing,)` 或 `(size=missing,)` | 按第 7 节检查显式通道，先处理缺失再合并样式 |
| `(size=0,)` 或 `(alpha=0,)` | 保留零值，由图元解释 |

例如，下列编码仅为显著的格子提供显式参数。

```julia
function significant_encoding(c)
    p = c.data.p
    (ismissing(p) || !isfinite(p) || p >= 0.05) && return nothing

    t = abs(c.value)

    return (
        angle = sign(c.value) * π/4,
        ratio = 1 + 4t,
        color = t,
        major = sqrt(c.data.n / 100)
    )
end
```

`significant_encoding` 与 `corr_encoding` 都直接返回相关系数的绝对值作为颜色参数，绘制时同样指定 `colorrange=(0, 1)`。结构性选择和可复用的过滤条件优先交由 L3b 处理。

此外，允许显式映射尺度直接返回一组图元参数，适用于实体关系、状态矩阵和具有固定视觉组合的类别数据。此类尺度因来源缺失而整组返回 `missing` 时，L3a 按第 7 节转为跳过信号 `nothing`。单个通道缺失仍保留在 `channels` 中，供后续检查。

```julia
style = Levels(
    0 => (marker=:rect, color=:gray, size=0.3),
    1 => (marker=:utriangle, color=:red, size=0.6),
    2 => (marker=:circle, color=:blue, size=0.9)
)

encode = :kind => style
```

## 9. 尺度准备与自定义尺度扩展

部分映射算法需要观察整组数据才能确定逐值映射规则，例如百分位排名、经验累积分布函数、分位数分段、Z-score 标准化、鲁棒归一化和根据类别频率分配视觉参数。

通过 Julia 多重分派提供开放的尺度准备接口 `MatrixMakie.prepare(scale, values)`。L3a 按 `Source` 的统计范围提供可迭代的有效派生值 `values`，保留观测重数。自定义尺度无需解析 `scope`。准备阶段生成可调用对象，逐格绘制阶段直接使用已经准备好的映射规则。

```text
尺度定义 + 输入数据集合
          │
          ▼
       prepare
          │
          ▼
      已准备的尺度
          │
          ├── value₁ → output₁
          ├── value₂ → output₂
          ├── value₃ → output₃
          └── ...
```

**基础扩展。** 用户实现 `MatrixMakie.prepare(scale, values)`，返回任意支持 `prepared(x)` 的对象，包括普通闭包。无需继承特定类型，也无需实现图例方法或逆函数。例如，用户可以自行实现百分位尺度。

```julia
struct Percentile end

function MatrixMakie.prepare(::Percentile, values)
    sorted = sort!([x for x in skipmissing(values) if isfinite(x)])
    isempty(sorted) && return (x -> missing)

    return x -> (ismissing(x) || !isfinite(x)) ? missing :
        searchsortedlast(sorted, x) / length(sorted)
end

encode = (
    size = Source(:value, abs) => Percentile(),
)
```

对于输入 `[-1.0, -0.5, 0.0, 0.5, 1.0]`，先取绝对值，再按百分位映射，结果为 `[1.0, 0.6, 0.2, 0.6, 1.0]`。

该实现采用右连续经验累积分布函数，相同数值具有相同的百分位。排序只在准备阶段执行一次，逐值求值通过二分查找完成。用户扩展尺度时无需修改图元、绘制系统或已有尺度的实现。

**可选扩展。** 需要自动色域或图例时，可将统计结果保存在可调用对象中，按需为它定义以下方法。四个方法独立可选，均属于 `MatrixMakie`。它们接收已准备的尺度 `s`，无需再读取矩阵。

| 方法 | 返回值 | 未提供时 |
|---|---|---|
| `MatrixMakie.domain(s)` | 尺度输入值域，即 `Source` 派生后的端点 | 不推测输入端点，可使用推荐刻度或手动代表值 |
| `MatrixMakie.outputrange(s)` | 声明的输出端点，保留方向 | 数值颜色须按[第 7 节](#7-映射参数的组合与覆写)显式提供 `colorrange` |
| `MatrixMakie.get_ticks(s)` | 尺度输入域中的推荐代表值 `xs` | M1 可从已知输入值域采样 |
| `MatrixMakie.get_ticklabels(s, xs)` | 与 `xs` 等长、顺序对应的标签 | M1 使用默认格式 |

例如，保留上面的 `Percentile` 类型，用下列实现替换返回闭包的 `prepare` 方法。`values` 已经只含有效派生值。先将本组观测收集为向量统一排序，再从中最多取五个位置去重，避免为每个观测生成一个图例项。

```julia
struct PreparedPercentile{V}
    sorted::V
end

MatrixMakie.prepare(::Percentile, values) = PreparedPercentile(sort!(vec(collect(values))))

function (s::PreparedPercentile)(x)
    (isempty(s.sorted) || ismissing(x) || !isfinite(x)) && return missing
    return searchsortedlast(s.sorted, x) / length(s.sorted)
end

function MatrixMakie.domain(s::PreparedPercentile)
    isempty(s.sorted) && return nothing
    return (first(s.sorted), last(s.sorted))
end

MatrixMakie.outputrange(::PreparedPercentile) = (0, 1)

function MatrixMakie.get_ticks(s::PreparedPercentile)
    n = length(s.sorted)
    n <= 5 && return unique(s.sorted)
    idx = round.(Int, range(1, n; length=5))
    return unique(s.sorted[idx])
end

MatrixMakie.get_ticklabels(::PreparedPercentile, xs) = string.(xs)
```

```julia
s = MatrixMakie.prepare(Percentile(), [1.0, 0.5, 0.0, 0.5, 1.0])
xs = MatrixMakie.get_ticks(s)
@assert MatrixMakie.domain(s) == (0.0, 1.0)
@assert MatrixMakie.outputrange(s) == (0, 1)
@assert xs == [0.0, 0.5, 1.0]
@assert s.(xs) == [0.2, 0.6, 1.0]
@assert MatrixMakie.get_ticklabels(s, xs) == ["0.0", "0.5", "1.0"]
```

`outputrange(s)` 描述尺度能输出的范围。上例最小观测的百分位是 `0.2`，色域仍为 `(0, 1)`。仅返回闭包的版本也能用作颜色映射，此时须显式指定 `colorrange=(0, 1)`。

未实现 `domain` 只表示缺少值域信息。L3a 另行保留观测是否有效的状态。上例在没有有效观测时返回可调用的空分布，`domain(s)` 为 `nothing`、推荐刻度为空、逐值结果为 `missing`。[M1](M1-图例.md#6-连续尺度刻度与分组归一化) 省略相应自动图例，已知输出范围不能替代缺失的输入值域。

该示例将全部有效观测收集到数组中排序。对大型稀疏矩阵，默认 `:all` 会包含每个隐式零的派生值，数组可能接近完整矩阵大小。若需要的是非零观测内的百分位，可写 `Source(:value, abs; scope=:nonzero) => Percentile()`。若需要完整分布，优化实现必须保留重复次数，不能为了节省内存改用非零分布。

## 10. 输入值域与尺度共享

`Scale` 独立确定输入值域的两个端点。自动端点取自[来源统计范围](#2-数据来源与派生变换)内的有效派生值，忽略 `missing`、`NaN` 和 `±Inf`。普通显示掩膜、视口裁剪和缩放不改变归一化范围。

| `domain` | 准备后的输入值域 | 有效观测为 `[1, 4, 9]` 时 |
|---|---|---|
| 省略或 `(nothing, nothing)` | 最小值到最大值 | `(1, 9)` |
| `(0, nothing)` | 0 到最大值 | `(0, 9)` |
| `(nothing, 100)` | 最小值到 100 | `(1, 100)` |
| `(0, 100)` | 两端固定，无需为求值域扫描数据 | `(0, 100)` |

分组时逐组求自动端点，共享输入值域时按联合观测求自动端点。数据变化时只重算受影响的自动端点。所有端点都须符合基函数的数学定义域。

- 若至少一端自动且没有有效观测，记录“无有效值域”，尺度返回 `missing`，[M1 图例](M1-图例.md#6-连续尺度刻度与分组归一化) 省略对应的连续尺度图例。两端均固定且合法时保留值域和图例，逐值求值仍传播缺失。
- 若下界大于上界，准备尺度时报错。例如 `domain=(5, nothing)` 遇到最大值 4 时不能交换端点。反向映射通过交换 `range` 的端点表达。
- 若两端重合，按端点来源直接取输出值。两端均自动或均固定时取输出中点。仅固定下界时取 `range` 的第一个值，仅固定上界时取第二个值，反向输出也遵循此顺序。

例如，第 3 节的气泡编码对全零观测给出直径 0。若观测全为 4，准备后的值域为 `(0, 4)`，直径比例均为 `0.8`。若省略 `domain`，这两组数据各自形成常量域，直径比例均为 `0.4`。

以 [L1 的稀疏矩阵](L1-数据.md#5-稀疏矩阵与存储) 为例，直接使用原值时，前两种统计范围的极值相同，零值在经验分布中所占的比例不同。

| 统计范围 | 参与统计的值 | 自动值域 | 零值占比 |
|---|---|---|---|
| `:all` | `[2, 5, 10, 0, 0, 0]` | `(0, 10)` | 1/2 |
| `:stored` | `[2, 5, 10, 0]` | `(0, 10)` | 1/4 |
| `:nonzero` | `[2, 5, 10]` | `(2, 10)` | 0 |

因此，对非空全零矩阵，默认线性尺度的值域为 `(0, 0)`，`:nonzero` 无有效值域，`:stored` 取决于是否存有显式零。对数尺度使用原值自动准备时，`:all` 中的隐式零同样触发定义域错误。即使 `:nonzero` 使准备阶段只收到正数，逐格求值时若仍向对数尺度传入零，也必须报错。

**按行、列或分组归一化**

`Scale` 的 `by` 参数决定在哪些数据范围内分别准备尺度。

| 写法 | 归一化范围 |
|---|---|
| `Scale(by=:global)` | 整个数据源（默认） |
| `Scale(by=:row)` | 每行独立 |
| `Scale(by=:col)` | 每列独立 |
| `Scale(by=:rowgroup)` | 每个行分组独立 |
| `Scale(by=:colgroup)` | 每个列分组独立 |
| `Scale(by=c -> c.data.group)` | 按函数返回的分组键分别归一化 |

`:rowgroup`、`:colgroup` 按 [L2 的分组标识](L2-布局.md#6-分块与间隙) 统计。同一标识的观测即使分散在多个连续块中，也按 `Source.scope` 在组内共同准备尺度。例如显示行分组为 `[:A, :B, :A]` 时，第 1、3 行共用 A 组尺度。块间距离不参与分组。

<a id="gap-scales"></a>
**分块扩展第二阶段**　[L2 首变字段](L2-布局.md#gap-layout)说明相邻块的间距来源。它不进入 `Scale(by=:rowgroup)` 或列侧的分组键。用户可用 [`gapvars` 的 `levels`](M3-坐标轴与交互.md#gapvars) 给原生分隔线配色。只改分类且组成员与数值未变时，分组尺度的域和值保持一致。显式读取该字段的映射仍按原协议更新。见[分组对照](../plan/分块扩展第二阶段-条件式间隙、间隙区域查询与多级分类间距.md#hierarchy)。

```julia
encode = (
    size = :value => Scale(sqrt; by=:row),
    color = :value => Scale(by=:global)
)
```

此时气泡大小表达行内相对大小，颜色表达该值在整个矩阵中的相对位置。各组的尺度信息应提供给 M1。

**同一数据源共享尺度**

相同数据源与相同尺度配置允许复用计算结果。判断来源是否相同时包含 `scope`，省略该参数与显式指定 `:all` 等价。例如，两个参数可以共用输入值域及变换规则。

```julia
strength = Scale(log10; domain=(1, 1000))

encode = (
    size = :weight => strength,
    alpha = :weight => strength
)
```

**不同数据源显式共享输入值域**

不同数据源默认独立准备尺度。即使配置相同或复用了同一个 `Scale` 变量，也不据此合并输入值域。用相同的 `share` 名称显式声明共享关系，作用范围限定在同一矩阵及其关联图层内。

例如，误差棒的下界、中心和上界需要使用统一的位置尺度。

```julia
pos = Scale(share=:position, range=(-0.45, 0.45))

encode = (
    lo = :lower => pos,
    mid = :estimate => pos,
    hi = :upper => pos
)
```

自动准备时，取三个数据源的联合有效值域，只计算一次共享输入范围，确保相同数值对应相同位置。若已知统一的理论范围，可以直接为 `pos` 指定 `domain=(-1, 1)`。

共享输入值域的通道仍可使用不同的输出范围。

```julia
encode = (
    size = :a => Scale(share=:strength, range=(0.2, 0.9)),
    alpha = :b => Scale(share=:strength, range=(0.3, 1.0))
)
```

**跨图层共享尺度**

上三角与下三角分别绘制气泡时，普通掩膜不改变输入值域。使用相同数据源和尺度的两个图层中，相同数值具有相同的编码结果。`:value` 等来源名在所属图层的数据绑定中解析。若两层分别使用 `R` 和 `P`，即使都写 `:value` 也不会因布局相同而自动合并值域。

同一 [`MatrixContext`](M3-坐标轴与交互.md#6-多图层布局共享) 内，不同数据源可用相同的 `share` 名称显式共享输入值域。添加或删除图层时维护共享关系，联合自动值域发生变化时同步更新受影响的图层和图例。比较不同上下文的矩阵时，可以通过统一的显式 `domain` 保持可比性。

**同名声明的兼容性（第六阶段 Q14，2026-12-28）**　同一上下文的所有同名通道须使用相同的 `by` 和逐端一致的 `domain`。函数键须复用同一函数。自动端点只能与自动端点匹配，固定端点须有相同数值。两层同时声明 `(0, nothing)` 时固定下界，并按各组的联合有效观测求上界。与全自动或 `(nothing, 10)` 混用均报错。允许不同来源、变换、输出范围和越界策略。联合端点须满足每个变换的定义域。

使用 `Makie.update!(p; encode=...)` 换映射。追加、换映射时先校验候选声明，冲突不发布。隐藏层仍参加统计，移除层或取消共享后重新准备受影响的域。普通掩膜和视口变化保留尺度。参见[双向追加与删除复验](../../test/shared_scales.jl)、[分组及自定义尺度](../../test/grouped_scales.jl)。

## 11. 映射与图例共享

L3a 在可调用对象之外保存原始 `Source`、尺度定义及参数绑定关系。下表列出供 M1 使用的信息。自定义尺度只需提供自身支持的[可选方法](#9-尺度准备与自定义尺度扩展)，无需保存来源、图层或图元信息。

| 信息 | 用途 |
|---|---|
| 原始数据来源、统计范围及量纲 | 识别实际表达的变量及尺度使用的观测 |
| 派生变换 | 区分原始值、绝对值、符号等含义 |
| 尺度基函数 | 确定数值与视觉参数的关系 |
| 逆变换函数（若有） | 从变换空间恢复原始数值 |
| 自定义尺度的推荐刻度与标签方法（若有） | 从本组已准备尺度取得代表值和标签，避免重复准备 |
| 输入端点的固定或自动设置、准备后的值域（含无有效值域状态）与输出范围 | 判断能否生成代表值，复现端点重合时的映射 |
| 类别或分段定义 | 生成离散图例项 |
| 图元参数绑定关系 | 识别联动通道 |
| 分组键及各组已准备的尺度 | 保证分组图例与矩阵映射一致 |
| 共享关系与已准备的尺度 | 复用矩阵实际使用的映射规则 |

对于每个图层的每个颜色通道，Recipe 将上述绑定信息与 [M2 的色板、显式色域及越界颜色](M2-样式.md#5-颜色与色板) 结合，按第 7 节确定最终色域。[L5 着色](L5-绘制.md#12-颜色数据与内存管理) 与 [M1 颜色条](M1-图例.md#6-连续尺度刻度与分组归一化) 共享这份描述。逐格 `channels` 中的颜色字段只存放具体颜色或编码数值。分组映射保留各组的输入值域和已准备尺度。

例如，相关系数同时控制椭圆方向、轴比和颜色。

```text
:value ── sign ── Levels ───────────────── angle
   │
   └───── abs ─── Scale(range=(1, 5)) ─── ratio
            │
            └──── Scale(range=(0, 1)) ─── color
```

虽然三个通道使用不同的变换和尺度，但来源于同一个原始变量，M1 可以将其组合为一组图例。原始变量样本和真实单元格样本复用所属图层的派生、已准备尺度和编码，不按图例样本重新归一化。分组时需能确定所用的组。真实单元格通过当前 `CellContext` 取得分组信息。

最终参数样本 `samples` 中的每个 `NamedTuple` 直接作为 `channels`，跳过数据提取、尺度求值和原图层编码。随后按[第 12 节](#12-映射执行与性能)检查缺失并合并样式。数值颜色沿用所属图层对应通道的色域，未知时按第 7 节显式指定 `colorrange`。

尺度变换、刻度生成和刻度格式化分别处理。普通基函数可以直接对原始数据域中的刻度执行正向映射。只有需要在变换空间中等距取值并恢复原始数值时，才依赖逆函数。

<a id="p6s-l3a"></a>
### 路径参数及其复用

[阶段 6S 已验证](../plan/第六阶段补充-图元自动绘制与矢量输出.md#p6s-contract)允许复用现有 `encode` 计算的归一化 `BezierPath`，也可只映射扫角等标量，由 [L4](L4-图元.md#p6s-l4)表达几何。固定路径可在函数外构造。颜色、外部缩放和位置独立于归一化形状。投影变化只重算相关显示几何，不能为尝试另一种绘制方式再次求值用户映射、准备尺度或扫描矩阵。

图层的 `pathmode` 拟作为绘制配置，不新增编码通道或共享尺度成员。现有函数映射、缺失处理、分组和 Q14 规则不变。换数据、通知、换源时按原依赖重新求值。用户路径不应依靠临时试绘合成的上下文。

## 12. 映射执行与性能

| 阶段 | 执行内容 |
|---|---|
| 图层准备 | L3a 解析映射、准备尺度与参数绑定，M2 解析适用的 `glyph_style` 和独立的 `missingcolor`。仅在相关依赖改变时更新 |
| 逐格求值 | 对 L3b 选中的格子执行已准备的编码，L3a 返回 `channels` 或 `nothing` |
| 参数处理 | Recipe 协调跳过、缺失处理及样式合并，将有效的 `params` 交给图元 |

**Recipe 协调的调用顺序。** `channels` 只包含显式编码结果，`glyph_style` 只包含 [M2 为当前图元准备的默认值](M2-样式.md#2-样式与映射的关系)。先排除主动跳过的格子，再按第 7 节处理缺失。替代后仍有无效参数时跳过，否则合并得到传给 [L4 图元](L4-图元.md#1-图元的输入与输出) 的 `params`。同名字段以显式值为准。

```julia
for cell in selected_cells
    channels = encode_cell(encoding, cell)
    isnothing(channels) && continue

    channels = resolve_missing(channels, missingcolor)
    isnothing(channels) && continue

    params = merge(glyph_style, channels)
    draw!(pen, glyph, params)
end
```

以上为逐格路径的伪代码。`pen` 对应当前格子，省略其构造。`encode_cell` 和 `resolve_missing` 表示内部职责，用户仍通过 `encode` 和 `style` 配置图层。[encoding.jl](../../src/encoding.jl) 中的 `encode_cells` 计算显式通道，`cell_parameters` 处理缺失和样式合并。矩阵与图例都调用 `cell_parameters`，图元支持的字段和默认值见[各图元文件](L4-图元.md#5-内置图元与通用-marker)。

避免在逐格循环中重复解析主题、计算值域、排序或执行整行整列统计。常量参数可复用，无需预先为整个矩阵构造参数数组。

**按存储结构自动优化。** 对命名数值矩阵求全局极值，普通与共享尺度的稠密遍历为 `O(mn)`，CSC 每个参与来源为 `O(nnz(A) + n)`。固定两端跳过极值扫描。各共享成员按自己的范围过滤原值，再做逐值派生和联合。内置行列与组键对每组分别扣除已占用槽位，含 NaN 所在位置。任意分组函数、上下文来源或收集完整分布的自定义准备仍可能逐格访问。见[重数对照](../../test/phase7_probe.jl)和[分组测试](../../test/phase7.jl)。

**视口与编码。** 视口没有接入尺度准备。可裁剪气泡层按原始线性号缓存已选格的显式通道，容量随本版本访问过的选中格并集增长。掩膜或其来源版本、图元、布局、映射及相关数据版本变化使缓存失效。纯平移对新格先选择再编码，交集命中缓存。曾缺失的格子在相关数据更新后重新求值。对外部闭包仍按整份绑定和共享元数据更新。

| 统计任务 | 隐式零的处理 |
|---|---|
| 最小值、最大值 | 存在隐式零时额外考虑一次零，完全存满时不补零 |
| 原值求和、均值、方差 | 零对原值之和贡献为零，均值和方差保留其观测次数 |
| 百分位、经验分布 | 按实际重复次数累计，保留其排序位置 |
| 可安全复用的逐值派生 `g` | 存在隐式零时计算一次 `g(0)`，按其有效性及重数参与统计 |

按行、列或分组准备时，各组分别计算隐式零数量。若上下文、分组键或派生函数使隐式位置无法合并，允许完整遍历。自定义尺度自行收集观测时也可能需要完整规模的存储。底层优化必须保持选定范围的统计结果。

### 图层配置与默认编码

`Layer` 保存可复用的绘制配置。图元是必填的位置参数，可以是内置图元、自定义函数或支持 `draw!` 的对象。基本写法及默认值如下。

```julia
Layer(glyph; encode=NamedTuple(), mask=nothing, style=NamedTuple())
```

| 参数 | 省略时的行为 |
|---|---|
| `encode` | 无显式通道，继续应用适用样式和图元默认值。仍缺少必需参数时报错 |
| `mask` | 不额外限制位置，所有格子均可参与选择 |
| `style` | 无图层级样式覆写 |
| `visible` | 本层可见，实际显示还受矩阵整体显隐控制 |

可选的 `colormap`、`colorrange`、`missingcolor`、`lowclip` 和 `highclip` 由 [M2 与 Recipe](M2-样式.md#5-颜色与色板) 处理。每次[使用配置绘制](M3-坐标轴与交互.md#2-recipe-与-axis-的职责划分)都创建独立的 `MatrixPlot`。修改已经绘制的图层不会改写原配置或其他实例。

**只有默认数值热图入口自动映射颜色。** 数值矩阵的 `matrixplot(A)` 等价于 `matrixplot(A; glyph=Tile(), encode=(color=:value => identity,))`。接入已有 Axis 的默认热图遵循同一规则。显式选择图元或传入 `Layer` 时，省略 `encode` 不会注入 `color`，也不会继承其他图层的编码。空编码与整体编码逐格返回 `nothing` 的跳过行为不同。

保留图元、编码函数、映射尺度和掩膜的具体类型，使 Julia 能够对逐格计算进行类型特化。在需要显式保留函数特化的执行入口中，可以采用以下写法。

```julia
function encode_batch(
    data,
    cells;
    glyph::G,
    encode::E
) where {G, E}
    # 逐格求值与图元调用
end
```

避免在逐元素计算中使用 `Dict{Symbol, Any}`、`Vector{Function}` 或 `Vector{AbstractGlyph}` 保存动态映射规则。

将已准备尺度及其依赖关系接入 ComputeGraph，使数据源、映射定义、相关统计量或依赖的布局属性变化时更新对应尺度。窗口缩放和显示比例变化不重新执行与投影无关的映射计算。

**数据替换与通知。** 按[数据绑定和字段](L1-数据.md#数据替换与原地通知)识别变化。例如仅替换 `:p` 时，可复用只依赖 `:value` 且布局依赖未变的尺度。用户先维护[外部统计量](L1-数据.md#4-统计量与派生数据)，包负责更新自身管理的统计量与已准备尺度。

**[共享元数据更新](L1-数据.md#元数据替换与原地通知)。** 按轴和字段识别依赖，更新受影响的来源、分组键、尺度和编码，覆盖独立绑定的图层。只依赖矩阵原值的尺度可复用。对无法判定读取字段的上下文函数、整组编码或闭包，保守地依赖本层整份绑定和共享元数据，任一相关输入变化时重新求值。

数据或稀疏存储变化时，按 `Source.scope` 重算受影响的统计量和自动端点，显式端点保持不变。若涉及 `share`，用本次提交后的全部相关来源重新计算联合自动值域，并向所有依赖它的图层和[图例](M1-图例.md#10-图例布局与响应式更新)提供同一结果。独立数据绑定也可能通过共享尺度受到影响。
