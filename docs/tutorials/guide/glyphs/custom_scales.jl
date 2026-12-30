# # 自定义尺度
#en # Custom scales
#
# 比较 8 个服务在 12 个时段的响应延迟。几次突发慢请求会占满线性色板的大部分范围。想知道某个时段在全表中排得有多靠后，可以把毫秒数映射成经验累积分布值。
#en Compare response times for 8 services across 12 time slots. A few spikes take up most of a linear color scale. To show how a time slot ranks among all observations, map milliseconds to the empirical cumulative distribution.
#
# ## 先看线性映射
#en ## Start with a linear mapping
#
# 每格是一个时段请求延迟的第 95 百分位数，单位为毫秒。这里直接模拟这 96 个汇总值。接下来的排名针对这些格子，每格权重相同。
#en Each cell represents the 95th percentile of request latencies in a time slot, in milliseconds. Simulate these 96 summaries directly. The ranks below give each cell equal weight.

using CairoMakie, MatrixMakie, Random

rng = Xoshiro(501)
services = ["Search", "Cart", "Catalog", "Orders", "Login", "Media", "Billing", "Feed"]
typical = [75, 45, 90, 125, 40, 160, 130, 100]
latency = round.(Int, typical .* exp.(0.38 .* randn(rng, 8, 12)))
latency[2, 8] = 1100
latency[6, 9] = 1800
D = MatrixData(latency; rownames=services, colnames=string.(8:19, ":00"))
fig, ax, p = matrixplot(D; encode=(color=:value => Scale(domain=(0, 1800)),),
    legend=(values=0:300:1800, title="P95 (ms)"),
    colormap=:magma, axis=(xaxisposition=:top,),
    figure=(size=(890, 465),), gridvisible=true, gridcolor=:gray90)
fig
save("linear.png", fig); # hide

# ![两次延迟尖峰在深色矩阵中格外明亮，常规时段颜色相近](linear.png)
#en ![Two bright spikes dominate the linear heatmap and routine readings have similar colors.](../../../../generated/guide/glyphs/linear.png)
#
# ## 准备尺度并映射一个观测
#en ## Prepare the scale and map one observation
#
# `MatrixMakie.prepare` 接收尺度配置和有效观测集合。这里复制成浮点向量并排序一次。返回的对象要能像函数一样调用。对每个输入 `x`，二分查找不大于它的观测数量，再除以样本数。重复值保留次数，相同延迟得到相同颜色。
#en `MatrixMakie.prepare` receives a configuration and the valid observations. Copy the data to a floating-point vector and sort once. Return a callable object. For each input `x`, binary search counts observations at or below it. Divide by sample size. Repeated values retain their multiplicity and ties receive identical colors.

struct EmpiricalRank end
struct PreparedRank
    sorted::Vector{Float64}
end

function MatrixMakie.prepare(::EmpiricalRank, values)
    return PreparedRank(sort!(vec(Float64[x for x in values])))
end

function (scale::PreparedRank)(x)
    isempty(scale.sorted) && return missing
    return searchsortedlast(scale.sorted, x) / length(scale.sorted)
end

rank = MatrixMakie.prepare(EmpiricalRank(), [40, 60, 60, 180])
@assert rank(60) == 0.75
@assert rank(20) == 0 && rank(200) == 1
empty_rank = MatrixMakie.prepare(EmpiricalRank(), Float64[])
@assert ismissing(empty_rank(60))

# 配置用独立类型。直接写 `:value => f` 且 `f` 是普通函数时，包会使用 `Scale(f)`。只有需要依赖整批观测的规则，才需要像这里一样保存准备结果。
#en Use a distinct configuration type. A plain function in `:value => f` is interpreted as `Scale(f)`. Store a prepared result like this when a rule depends on the entire sample.
#
# ## 描述输入域、输出范围和颜色条
#en ## Describe bounds and colorbar ticks
#
# 下列四个接口都作用在准备后的对象上。`domain` 返回观测值上下限，空样本返回 `nothing`。`outputrange` 返回通道输出端点，颜色映射会用它确定 `colorrange`。如果不实现它，需要显式设置颜色范围。
#en These four hooks operate on the prepared object. `domain` returns observed bounds or `nothing` for no observations. `outputrange` returns output endpoints for the color range. If omitted, supply an explicit `colorrange` for numeric color.
#
# `get_ticks` 返回输入单位下的刻度。这里从排序后的样本中取五个位置，并合并重复读数。`get_ticklabels` 为每个刻度生成一条毫秒标签。图例会把刻度值再映射一次，不能提前把它们转成排名。
#en `get_ticks` returns ticks in input units. Select five positions in the sorted sample and merge duplicate readings. `get_ticklabels` formats each reading in milliseconds. The legend applies the scale to these ticks, so return readings directly.

MatrixMakie.domain(s::PreparedRank) = isempty(s.sorted) ? nothing : extrema(s.sorted)
MatrixMakie.outputrange(::PreparedRank) = (0.0, 1.0)

function MatrixMakie.get_ticks(s::PreparedRank)
    isempty(s.sorted) && return Float64[]
    indices = round.(Int, range(1, length(s.sorted); length=5))
    return unique(s.sorted[indices])
end

MatrixMakie.get_ticklabels(::PreparedRank, ticks) = string.(round.(Int, ticks), " ms")
@assert MatrixMakie.domain(rank) == (40, 180)
@assert MatrixMakie.get_ticks(rank) == [40, 60, 180]
@assert isnothing(MatrixMakie.domain(empty_rank))
@assert isempty(MatrixMakie.get_ticks(empty_rank))

# ## 换入自定义尺度并检查刻度
#en ## Apply the custom scale and verify the ticks

fig2, ax2, q = matrixplot(D; glyph=Tile(), encode=(color=:value => EmpiricalRank(),),
    colormap=:magma, axis=(xaxisposition=:top,), figure=(size=(890, 465),),
    gridvisible=true, gridcolor=:gray90)
bar = matrixlegend(fig2[1, 2], q; title="P95")
prepared = MatrixMakie.prepare(EmpiricalRank(), latency)
ticks = MatrixMakie.get_ticks(prepared)
@assert first(bar.ticks[]) ≈ prepared.(ticks)
@assert last(bar.ticks[]) == MatrixMakie.get_ticklabels(prepared, ticks)
fig2
save("rank.png", fig2); # hide

# ![应用经验排名后，中间时段的差异显现，颜色条按排名放置毫秒刻度](rank.png)
#en ![Empirical ranks separate typical readings. Tick positions show ranks and labels show milliseconds.](../../../../generated/guide/glyphs/rank.png)
#
# 颜色位置 `0.75` 表示全表中 75% 的时段读数小于或等于该值。色差反映排名距离，不能把它当成毫秒差。需要比较绝对耗时或跨月份固定阈值时，优先使用固定输入域的 [`Scale`](scales.md)。
#en A color position of `0.75` means 75% of all cell readings are at or below that observation. Color differences reflect ranks, so they cannot be read as millisecond differences. For absolute durations or fixed thresholds across months, use a [`Scale`](scales.md) with fixed bounds.
#
# ## 更新数据
#en ## Update the data
#
# 把两处尖峰换成复测值。`updatedata!` 会重新准备尺度，现有颜色条随之更新。`Source` 的变换和 `scope` 会影响传入 `prepare` 的样本，普通 `mask` 不会。
#en Replace both spikes with repeat measurements. `updatedata!` prepares the scale again and updates the existing colorbar. The `Source` transform and `scope` affect the sample supplied to `prepare`. A regular `mask` does not.

rechecked = copy(latency)
rechecked[2, 8], rechecked[6, 9] = 64, 172
updatedata!(q, rechecked)
@assert last(last(bar.ticks[])) == string(maximum(rechecked), " ms")
fig2
save("rank_update.png", fig2); # hide

# ![复测两处延迟后，颜色条最大毫秒刻度和矩阵颜色一起更新](rank_update.png)
#en ![The largest tick and matrix colors update after retesting both spikes.](../../../../generated/guide/glyphs/rank_update.png)
#
# API 速查　[`MatrixMakie.prepare`](@ref) · [`MatrixMakie.domain`](@ref) · [`MatrixMakie.outputrange`](@ref) · [`MatrixMakie.get_ticks`](@ref) · [`MatrixMakie.get_ticklabels`](@ref)
#en API reference　[`MatrixMakie.prepare`](@ref) · [`MatrixMakie.domain`](@ref) · [`MatrixMakie.outputrange`](@ref) · [`MatrixMakie.get_ticks`](@ref) · [`MatrixMakie.get_ticklabels`](@ref)
