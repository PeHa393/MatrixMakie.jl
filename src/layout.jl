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
    uniform::Bool
end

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
    if gap isa AbstractVector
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
    # Keep the original weights for compatibility checks, independent of boundary rounding.
    widths = hi .- lo
    centers = lo .+ widths ./ 2
    uniform = allequal(ordered) && (length(blocks) == 1 || iszero(gap))
    return AxisLayout(perm, explicit, invperm(perm), lo, hi, centers, widths, ordered,
                      (0.0, total), blocks, source, groups, gap, uniform)
end

"""Layout with display-to-original permutations, X for columns and Y for rows."""
struct MatrixLayout
    x::AxisLayout
    y::AxisLayout
end

"""Permute each axis before splitting consecutive groups. Gaps separate blocks in data units."""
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

"""Locate a named anchor or a normalized (u, v) measured from the lower left."""
function cellanchor(L::MatrixLayout, row::Integer, col::Integer, anchor; index=:display)
    uv = anchor isa Symbol ? get(ANCHORS, anchor, nothing) : anchor
    uv isa Tuple{Real,Real} && all(x -> 0 <= x <= 1, uv) ||
        throw(ArgumentError("expected a named cell anchor or (u,v) in [0,1]"))
    r, c = display_indices(L, row, col, index)
    at(a,k,t) = isone(t) ? a.hi[k] : a.lo[k] + t * a.widths[k]
    return Makie.Point2d(at(L.x,c,uv[1]), at(L.y,r,uv[2]))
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
