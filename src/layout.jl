function check_matrices(data)
    haskey(data, :value) || throw(ArgumentError("expected a :value matrix"))
    for (name, A) in pairs(data)
        A isa AbstractMatrix || throw(ArgumentError("$name must be a matrix. Pass metadata after a positional matrix."))
        Base.require_one_based_indexing(A)
        isempty(A) && throw(ArgumentError("matrix must have at least one row and column"))
    end
    all(A -> size(A) == size(data.value), data) ||
        throw(DimensionMismatch("all matrices must have the same dimensions"))
end

function check_vector(w, n, name)
    w isa AbstractVector || throw(ArgumentError("$name must be a vector"))
    Base.require_one_based_indexing(w)
    length(w) == n || throw(DimensionMismatch("$name must have length $n"))
    return w
end

const META_KEYS = (:rowdata, :coldata, :rownames, :colnames, :rowweights, :colweights)

function check_fields(fields, n, axis)
    fields isa NamedTuple || throw(ArgumentError("$axis must be a named tuple"))
    for (key, v) in pairs(fields)
        check_vector(v, n, "$axis.$key")
    end
end

function resolve_vector(source, fields, n, name)
    if source isa Symbol
        haskey(fields, source) || throw(ArgumentError("unknown field :$source for $name"))
        return fields[source]
    end
    return check_vector(source, n, name)
end

function resolve_weights(sources, fields, n, name, changed, previous)
    changed || return check_vector(previous[name], n, name)
    source = get(() -> ones(n), sources, name)
    w = resolve_vector(source, fields, n, name)
    all(x -> x isa Real && isfinite(x) && x > 0, w) ||
        throw(ArgumentError("$name must contain finite positive weights"))
    return w
end

function resolve_metadata((m, n), sources; previous=nothing, rows_changed=true, cols_changed=true)
    issubset(keys(sources), META_KEYS) || throw(ArgumentError("unknown metadata option"))
    rows, cols = get(sources, :rowdata, (;)), get(sources, :coldata, (;))
    check_fields(rows, m, :rowdata)
    check_fields(cols, n, :coldata)
    return (rowdata=rows, coldata=cols,
            rownames=resolve_vector(get(sources, :rownames, Base.OneTo(m)), rows, m, :rownames),
            colnames=resolve_vector(get(sources, :colnames, Base.OneTo(n)), cols, n, :colnames),
            rowweights=resolve_weights(sources, rows, m, :rowweights, rows_changed, previous),
            colweights=resolve_weights(sources, cols, n, :colweights, cols_changed, previous))
end

"""
    MatrixData(A; rowdata=(;), coldata=(;), rownames, colnames, rowweights, colweights)
    MatrixData(value=A, ...)

Use a matrix or named matrices including `value`. Row and column fields are named
tuples of vectors in original order. Labels and positive weights accept vectors or
same-axis field names, e.g. `MatrixData(A; rowdata=(area=w,), rowweights=:area)`.
Without a positional argument all keywords name matrices.
"""
struct MatrixData{T,S,M}
    matrices::T
    sources::S
    metadata::M

    function MatrixData(data::NamedTuple; rowweights=Makie.automatic, colweights=Makie.automatic, kwargs...)
        check_matrices(data)
        sources = (; kwargs...)
        rowweights === Makie.automatic || (sources = merge(sources, (; rowweights)))
        colweights === Makie.automatic || (sources = merge(sources, (; colweights)))
        meta = resolve_metadata(size(data.value), sources)
        new{typeof(data),typeof(sources),typeof(meta)}(data, sources, meta)
    end
end
MatrixData(A::AbstractMatrix; kwargs...) = MatrixData((value=A,); kwargs...)
MatrixData(; kwargs...) = MatrixData((; kwargs...))
function MatrixData(D::MatrixData)
    check_matrices(D.matrices)
    resolve_metadata(size(D.value), D.metadata)
    return D
end
MatrixData(A; kwargs...) = throw(ArgumentError("expected a matrix or a named tuple of matrices"))
function Base.getproperty(D::MatrixData, k::Symbol)
    k === :value && return D.matrices.value
    k in META_KEYS && return getproperty(getfield(D, :metadata), k)
    return getfield(D, k)
end
Base.propertynames(D::MatrixData) = (:value, META_KEYS..., fieldnames(typeof(D))...)

"""
    LevelGaps(:region => 1, :team => 0.2; fallback=0)

Set `rowgap` or `colgap` in [`MatrixLayout`](@ref) using ordered metadata fields.
At each existing boundary compare the last item before it with the first after
it in display order. The first field that differs under `isequal` sets the gap,
even if its distance is zero. If all fields match, use `fallback`. Distances
must be finite and nonnegative. This rule never creates or merges blocks.
"""
struct LevelGaps
    levels::Tuple{Vararg{Pair{Symbol,Float64}}}
    fallback::Float64

    function LevelGaps(levels...; fallback=0)
        isempty(levels) && throw(ArgumentError("LevelGaps needs at least one field => distance"))
        checked = map(levels) do pair
            pair isa Pair{Symbol} || throw(ArgumentError("expected :field => distance, got $pair"))
            key = first(pair)
            key => checked_gap(last(pair), "gap for :$key")
        end
        allunique(first, checked) || throw(ArgumentError("duplicate LevelGaps field in $levels"))
        new(checked, checked_gap(fallback, "fallback gap"))
    end
end

struct AxisLayout
    perm::Vector{Int}
    explicit_perm::Bool
    inverse::Vector{Int}
    lo::Vector{Float64}
    hi::Vector{Float64}
    centers::Vector{Float64}
    widths::Vector{Float64}
    weights::Vector{Float64}
    limits::Tuple{Float64,Float64}
    blocks::Vector{UnitRange{Int}}
    group_source::Union{Nothing,Symbol,AbstractVector}
    groups::Union{Nothing,AbstractVector}
    gap::Union{Float64,Vector{Float64}}
    gap_rule::Union{Nothing,Function,LevelGaps}
    gap_levels::Union{Nothing,Vector{Union{Nothing,Symbol}}}
    uniform::Bool
end

gap_source(a) = isnothing(a.gap_rule) ? a.gap : a.gap_rule

function checked_gap(x, label)
    if x isa Real && !(x isa Bool) && x >= 0
        w = Float64(x)
        isfinite(w) && (iszero(x) || w > 0) && return w
    end
    throw(ArgumentError("$label must be a finite nonnegative distance representable as Float64"))
end

function rule_gaps(rule, axis, blocks, groups, perm, data)
    function side(index)
        indices = blocks[index]
        return (; index, group=groups[first(indices)], indices, originalindices=view(perm,indices))
    end
    gaps = Vector{Float64}(undef, length(blocks)-1)
    for k in eachindex(gaps)
        e = (; axis, index=k, before=side(k), after=side(k+1), data)
        gaps[k] = checked_gap(rule(e), "$axis gap at boundary $k")
    end
    return gaps, nothing
end

function rule_gaps(rule::LevelGaps, axis, blocks, groups, perm, data)
    for (key, _) in rule.levels
        haskey(data,key) || throw(ArgumentError("unknown $axis gap field :$key"))
    end
    gaps = fill(rule.fallback, length(blocks)-1)
    levels = Vector{Union{Nothing,Symbol}}(nothing, length(gaps))
    for k in eachindex(gaps)
        i, j = perm[last(blocks[k])], perm[first(blocks[k+1])]
        for (key, width) in rule.levels
            values = data[key]
            isequal(values[i], values[j]) && continue
            gaps[k], levels[k] = width, key
            break
        end
    end
    return gaps, levels
end

# Use the facing cell edges after rounding and row reversal.
gap_bounds(lo, hi, i, row) = row ? (hi[i+1], lo[i]) : (hi[i], lo[i+1])

function AxisLayout(weights, order, topdown, fields, source, gap)
    n = length(weights)
    explicit = order !== Makie.automatic
    explicit || (order = Base.OneTo(n))
    order isa AbstractVector || throw(ArgumentError("permutation must be a vector"))
    Base.require_one_based_indexing(order)
    length(order) == n || throw(DimensionMismatch("expected $n permutation entries"))
    all(k -> k isa Integer && 1 <= k <= n, order) && isperm(order) ||
        throw(ArgumentError("expected a permutation of 1:$n"))
    perm = collect(Int, order)
    ordered = Float64[weights[i] for i in perm]
    groups = isnothing(source) ? nothing : resolve_vector(source, fields, n, :groups)[perm]
    blocks = UnitRange{Int}[]
    start = 1
    if !isnothing(groups)
        for i in 2:n
            isequal(groups[i-1], groups[i]) && continue
            push!(blocks, start:i-1)
            start = i
        end
    end
    push!(blocks, start:n)
    valid(x) = x isa Real && isfinite(Float64(x)) && x >= 0
    axis = topdown ? :row : :col
    rule = gap isa Union{Function,LevelGaps} ? gap : nothing
    levels = nothing
    if !isnothing(rule)
        gap, levels = rule_gaps(rule, axis, blocks, groups, perm, fields)
    elseif gap isa AbstractVector
        check_vector(gap, length(blocks)-1, :gap)
        all(valid, gap) || throw(ArgumentError("gaps must be finite and nonnegative"))
        gap = collect(Float64, gap)
    else
        valid(gap) || throw(ArgumentError("gap must be finite and nonnegative"))
        gap = Float64(gap)
    end
    lo, hi = similar(ordered), similar(ordered)
    total = 0.0
    for (k, block) in enumerate(blocks)
        k > 1 && (total += gap isa Real ? gap : gap[k-1])
        for i in block
            lo[i] = total
            total += ordered[i]
            hi[i] = total
        end
    end
    # Only the row intervals run top to bottom. The Axis keeps its usual Y direction.
    if topdown
        lo, hi = total .- hi, total .- lo
    end
    isfinite(total) && all(lo .< hi) || throw(ArgumentError("invalid or collapsed cell bounds"))
    if !isnothing(rule)
        for k in eachindex(gap)
            lower, upper = gap_bounds(lo, hi, last(blocks[k]), topdown)
            if gap[k] > 0 && lower >= upper
                throw(ArgumentError("$axis gap at boundary $k collapsed in data coordinates"))
            end
        end
    end
    # Keep the original weights for compatibility checks, independent of boundary rounding.
    widths = hi .- lo
    centers = lo .+ widths ./ 2
    uniform = allequal(ordered) && (length(blocks) == 1 || iszero(gap))
    return AxisLayout(perm, explicit, invperm(perm), lo, hi, centers, widths, ordered,
                      (0.0, total), blocks, source, groups, gap, rule, levels, uniform)
end

"""
    MatrixLayout(D; rowperm, colperm, rowgroups, colgroups, rowgap=0, colgap=0)

Permute each axis from display to original indices, then split consecutive
equal group labels into blocks. X holds columns and Y holds rows. Set each gap
in data units with a scalar, a vector of one distance per internal boundary,
a function or [`LevelGaps`](@ref).

A function receives a read-only boundary with `axis` (`:row` or `:col`), `index`,
`before`, `after` and same-axis metadata `data`. Each side supplies the display
block `index`, `group`, display `indices` and `originalindices` in display order.
Return a finite nonnegative real distance, e.g. `rowgap=e -> e.index / 4`.
The function runs once per boundary per axis construction or validation.
Keep it deterministic. Updates to any named field on that axis re-evaluate
the function. For changes to captured state, submit a new layout explicitly.
"""
struct MatrixLayout
    x::AxisLayout
    y::AxisLayout
end

function MatrixLayout(D::MatrixData; rowperm=Makie.automatic, colperm=Makie.automatic,
                      rowgroups=nothing, colgroups=nothing, rowgap=0, colgap=0)
    return MatrixLayout(AxisLayout(D.colweights, colperm, false, D.coldata, colgroups, colgap),
                        AxisLayout(D.rowweights, rowperm, true, D.rowdata, rowgroups, rowgap))
end

original_index(L, r, c) = L.y.perm[r] + (L.x.perm[c] - 1) * length(L.y.perm)

function display_indices(L, row, col, index)
    index === :display && return row, col
    index === :original && return L.y.inverse[row], L.x.inverse[col]
    throw(ArgumentError("index must be :display or :original"))
end

"""Return the cell center in data coordinates, using display indices by default."""
function cellcenter(L::MatrixLayout, row::Integer, col::Integer; index=:display)
    r, c = display_indices(L, row, col, index)
    return Makie.Point2d(L.x.centers[c], L.y.centers[r])
end

"""Return the cell rectangle in data coordinates, using display indices by default."""
function cellrect(L::MatrixLayout, row::Integer, col::Integer; index=:display)
    r, c = display_indices(L, row, col, index)
    return Makie.Rect2d(L.x.lo[c], L.y.lo[r], L.x.widths[c], L.y.widths[r])
end

const ANCHORS = (bottomleft=(0,0), bottom=(0.5,0), bottomright=(1,0),
                 left=(0,0.5), center=(0.5,0.5), right=(1,0.5),
                 topleft=(0,1), top=(0.5,1), topright=(1,1))

function anchor_uv(anchor)
    uv = anchor isa Symbol ? get(ANCHORS, anchor, nothing) : anchor
    uv isa Tuple{Real,Real} && all(x -> 0 <= x <= 1, uv) ||
        throw(ArgumentError("expected a named anchor or (u,v) in [0,1]"))
    return uv
end

anchor_at(lo, hi, t) = isone(t) ? hi : lo + t * (hi - lo)

"""Locate a named anchor or a normalized (u, v) measured from the lower left."""
function cellanchor(L::MatrixLayout, row::Integer, col::Integer, anchor; index=:display)
    u, v = anchor_uv(anchor)
    r, c = display_indices(L, row, col, index)
    return Makie.Point2d(anchor_at(L.x.lo[c],L.x.hi[c],u), anchor_at(L.y.lo[r],L.y.hi[r],v))
end

struct AxisBlock
    axis::AxisLayout
    index::Int
end

struct AxisBlocks <: AbstractVector{AxisBlock}
    axis::AxisLayout
end

Base.size(v::AxisBlocks) = size(v.axis.blocks)
function Base.getindex(v::AxisBlocks, i::Int)
    @boundscheck checkbounds(v, i)
    return AxisBlock(v.axis, i)
end

Base.propertynames(::AxisBlock) = (:index, :group, :indices, :originalindices, :lo, :hi, :center, :width)
function Base.getproperty(b::AxisBlock, k::Symbol)
    a = getfield(b, :axis)
    k === :indices && return a.blocks[getfield(b, :index)]
    k === :group && return isnothing(a.groups) ? nothing : a.groups[first(b.indices)]
    k === :originalindices && return view(a.perm, b.indices)
    k === :width && return b.hi - b.lo
    k === :center && return b.lo + b.width / 2
    # Rows descend and columns ascend. Only the two endpoints can be extrema.
    if k === :lo || k === :hi
        i, j = first(b.indices), last(b.indices)
        return k === :lo ? min(a.lo[i], a.lo[j]) : max(a.hi[i], a.hi[j])
    end
    return getfield(b, k)
end

struct BlockContext
    rowblock::AxisBlock
    colblock::AxisBlock
end

Base.propertynames(::BlockContext) = (:row, :col, :rowblock, :colblock, :rows, :cols,
    :originalrows, :originalcols, :rowgroup, :colgroup, :rect, :center)
function Base.getproperty(b::BlockContext, k::Symbol)
    y, x = getfield(b, :rowblock), getfield(b, :colblock)
    k === :row && return y.index
    k === :col && return x.index
    k === :rows && return y.indices
    k === :cols && return x.indices
    k === :originalrows && return y.originalindices
    k === :originalcols && return x.originalindices
    k === :rowgroup && return y.group
    k === :colgroup && return x.group
    k === :rect && return Makie.Rect2d(x.lo, y.lo, x.width, y.width)
    k === :center && return Makie.Point2d(x.center, y.center)
    return getfield(b, k)
end

struct MatrixBlocks <: AbstractMatrix{BlockContext}
    layout::MatrixLayout
end

"""
    rowblocks(layout_or_plot)

Return a read-only vector of contiguous row blocks in display order. Each block has
an `index`, a `group` (`nothing` on an ungrouped axis), display `indices`, and a
view of `originalindices` in display order. Treat these indices as read-only.
The data coordinates `lo`, `hi`, `center` and `width` exclude gaps. For rows,
`width` measures height. Query again after changing the layout.
"""
rowblocks(L::MatrixLayout) = AxisBlocks(L.y)

"""Return the contiguous column blocks of a layout or layer. See [`rowblocks`](@ref)."""
colblocks(L::MatrixLayout) = AxisBlocks(L.x)

struct AxisGap
    axis::Symbol
    index::Int
    before::AxisBlock
    after::AxisBlock
    lo::Float64
    hi::Float64
    width::Float64
    center::Float64
    rect::Makie.Rect2d
    level::Union{Nothing,Symbol}
end

struct AxisGaps <: AbstractVector{AxisGap}
    axis::Symbol
    blocks::AxisBlocks
    limits::Tuple{Float64,Float64}
end

Base.size(gs::AxisGaps) = (length(gs.blocks)-1,)
function gap_bounds(gs::AxisGaps, k)
    a = gs.blocks.axis
    return gap_bounds(a.lo, a.hi, last(a.blocks[k]), gs.axis === :row)
end

function Base.getindex(gs::AxisGaps, k::Int)
    @boundscheck checkbounds(gs, k)
    a, b = gs.blocks[k], gs.blocks[k+1]
    row = gs.axis === :row
    lo, hi = gap_bounds(gs, k)
    start, stop = gs.limits
    width = hi - lo
    rect = row ? Makie.Rect2d(start,lo,stop-start,width) : Makie.Rect2d(lo,start,width,stop-start)
    levels = gs.blocks.axis.gap_levels
    level = isnothing(levels) ? nothing : levels[k]
    return AxisGap(gs.axis, k, a, b, lo, hi, width, lo + width/2, rect, level)
end

"""
    rowgaps(layout_or_plot)

Return a read-only snapshot of horizontal strips between consecutive row blocks.
Each strip has an `axis`, display boundary `index`, adjacent blocks `before` and
`after`, numeric endpoints `lo` and `hi`, `width` (height), scalar `center` and
a `rect` spanning the matrix. A single block gives an empty vector. Zero-width
strips retain their indices. The `level` is the first differing field for
[`LevelGaps`](@ref), or `nothing` for a fallback or another source.
Query again after a layout change.
"""
rowgaps(L::MatrixLayout) = AxisGaps(:row, rowblocks(L), L.x.limits)

"""Return vertical gap strips from left to right. See [`rowgaps`](@ref)."""
colgaps(L::MatrixLayout) = AxisGaps(:col, colblocks(L), L.y.limits)

function gap_at(gs, t)
    left, right = 1, length(gs)
    while left <= right
        k = (left + right) >>> 1
        lo, hi = gap_bounds(gs, k)
        lo <= t < hi && return gs[k]
        if gs.axis === :row ? t < lo : t >= hi
            left = k + 1
        else
            right = k - 1
        end
    end
    return nothing
end

"""
    gapat(layout_or_plot, x, y)
    gapat(layout_or_plot, xy)

Find gaps at a data coordinate, ignoring masks and visibility. Return
`(row=…, col=…)` with both strips at a crossing and `nothing` for an absent
strip. Return `nothing` for a cell or a point outside the matrix. A strip covers
`lo ≤ t < hi` across its width and includes both ends of its long dimension.
"""
function gapat(L::MatrixLayout, x::Real, y::Real)
    0 <= x <= last(L.x.limits) && 0 <= y <= last(L.y.limits) || return nothing
    row, col = gap_at(rowgaps(L), y), gap_at(colgaps(L), x)
    return isnothing(row) && isnothing(col) ? nothing : (; row, col)
end
gapat(L::MatrixLayout, xy) = gapat(L, xy[1], xy[2])

"""
    matrixblocks(layout_or_plot)

Return a lazy, read-only matrix of blocks for the layout at query time.
`b = matrixblocks(p)[r,c]` pairs `rowblock` and `colblock` with display block
numbers `row` and `col`, group labels `rowgroup` and `colgroup`, and display
ranges `rows` and `cols`. Read the corresponding input values with
`view(A, b.originalrows, b.originalcols)`. Treat both index views as read-only.
`b.rect`, `b.center` and [`blockanchor`](@ref) use data coordinates.
"""
matrixblocks(L::MatrixLayout) = MatrixBlocks(L)
Base.size(B::MatrixBlocks) = (length(B.layout.y.blocks), length(B.layout.x.blocks))
Base.getindex(B::MatrixBlocks, r::Int, c::Int) =
    BlockContext(rowblocks(B.layout)[r], colblocks(B.layout)[c])

"""Locate a [`matrixblocks`](@ref) entry's anchor in data coordinates using the names
or normalized lower-left coordinates of [`cellanchor`](@ref)."""
function blockanchor(b::BlockContext, anchor)
    u, v = anchor_uv(anchor)
    x, y = b.colblock, b.rowblock
    return Makie.Point2d(anchor_at(x.lo,x.hi,u), anchor_at(y.lo,y.hi,v))
end

# Positive-area intersection. A point on a shared edge still uses interval_index.
function visible_intervals(axis, lo, hi, topdown)
    lo < hi || return 1:0
    if topdown
        first = searchsortedlast(axis.lo,hi; rev=true, lt=<) + 1
        last = searchsortedfirst(axis.hi,lo; rev=true, lt=<) - 1
    else
        first = searchsortedlast(axis.hi,lo; lt=<) + 1
        last = searchsortedfirst(axis.lo,hi; lt=<) - 1
    end
    return first:last
end

function interval_index(a, x, reversed)
    0 <= x <= last(a.limits) || return nothing
    iszero(x) && (x = 0.0) # searchsorted distinguishes signed zeros.
    if a.uniform
        n = length(a.perm)
        k = min(n, floor(Int, x / first(a.weights)) + 1)
        reversed && (k = n + 1 - k)
        # Division at a shared edge can round to the adjacent interval.
        step = reversed ? -1 : 1
        x < a.lo[k] && (k -= step)
        x >= a.hi[k] && x < last(a.limits) && (k += step)
        return k
    end
    k = reversed ? searchsortedfirst(a.lo, x; rev=true) : searchsortedlast(a.lo, x)
    return x < a.hi[k] || x == last(a.limits) ? k : nothing
end

struct AxisEntry{T}
    fields::T
    index::Int
end

Base.getproperty(a::AxisEntry, k::Symbol) = getproperty(getfield(a, :fields), k)[getfield(a, :index)]
Base.propertynames(a::AxisEntry) = keys(getfield(a, :fields))

struct CellContext{T,M,R,C}
    data::T
    metadata::M
    i::Int
    j::Int
    row::Int
    col::Int
    width::Float64
    height::Float64
    rowgroup::R
    colgroup::C
end

CellContext(D::MatrixData, L::MatrixLayout, row, col) = CellContext(D.matrices, D.metadata, L, row, col)

function CellContext(data, meta, L::MatrixLayout, row, col)
    i, j = L.y.perm[row], L.x.perm[col]
    return CellContext(map(A -> A[i, j], data), meta, i, j, row, col, L.x.widths[col], L.y.widths[row],
                       isnothing(L.y.groups) ? nothing : L.y.groups[row],
                       isnothing(L.x.groups) ? nothing : L.x.groups[col])
end

function Base.getproperty(c::CellContext, k::Symbol)
    k === :value && return c.data.value
    k === :rowdata && return AxisEntry(c.metadata.rowdata, c.i)
    k === :coldata && return AxisEntry(c.metadata.coldata, c.j)
    k === :rowname && return c.metadata.rownames[c.i]
    k === :colname && return c.metadata.colnames[c.j]
    k === :rowweight && return c.metadata.rowweights[c.i]
    k === :colweight && return c.metadata.colweights[c.j]
    return getfield(c, k)
end
Base.propertynames(::CellContext) = (:value, :data, :i, :j, :row, :col, :width, :height,
                                    :rowdata, :coldata, :rowname, :colname, :rowweight, :colweight,
                                    :rowgroup, :colgroup)
