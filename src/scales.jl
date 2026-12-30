"""A named matrix with optional transform, or a function of the full cell context. Scope limits statistics, not drawing."""
struct Source{F}
    name::Union{Symbol,Nothing}
    transform::F
    scope::Symbol

    function Source(name::Symbol, transform=identity; scope=:all)
        scope in (:all, :stored, :nonzero) || throw(ArgumentError("invalid source scope: $scope"))
        return new{typeof(transform)}(name, transform, scope)
    end

    function Source(f::Function; scope=:all)
        scope === :all || throw(ArgumentError("context sources require scope=:all"))
        return new{typeof(f)}(nothing, f, scope)
    end
end

invalid(x) = ismissing(x) || (x isa Number && !isfinite(x))

function (source::Source)(x)
    invalid(x) && return missing
    value = source.transform(x)
    return invalid(value) ? missing : value
end

"""Exact category mapping in definition order. Unknown categories are errors."""
struct Levels{L,V}
    levels::L
    values::V

    function Levels(entries::Pair...)
        levels, values = first.(entries), last.(entries)
        any(invalid, levels) && throw(ArgumentError("invalid category"))
        allunique(level_key, levels) || throw(ArgumentError("duplicate category"))
        return new{typeof(levels),typeof(values)}(levels, values)
    end
end

# Numeric zero is one category, including the result of sign(-0.0).
level_key(x) = x isa Real && iszero(x) ? 0 : x

function (s::Levels)(x)
    invalid(x) && return missing
    key = level_key(x)
    i = findfirst(k -> isequal(level_key(k), key), s.levels)
    isnothing(i) && throw(ArgumentError("unknown category: $x"))
    return s.values[i]
end

"""Map finite real values to bins. A threshold belongs to the bin on its right."""
struct Bins{T,V}
    thresholds::T
    values::V

    function Bins(thresholds::AbstractVector, values)
        values isa Union{AbstractVector,Tuple} || throw(ArgumentError("expected a vector or tuple of bin outputs"))
        Base.require_one_based_indexing(thresholds, values)
        length(values) == length(thresholds) + 1 ||
            throw(ArgumentError("expected one more output than thresholds"))
        all(x -> x isa Real && isfinite(x), thresholds) &&
            all(i -> thresholds[i-1] < thresholds[i], 2:length(thresholds)) ||
            throw(ArgumentError("thresholds must be finite and strictly increasing"))
        return new{typeof(thresholds),typeof(values)}(thresholds, values)
    end
end

function (s::Bins)(x)
    invalid(x) && return missing
    x isa Real || throw(ArgumentError("bins require real observations"))
    return s.values[searchsortedlast(s.thresholds, x; lt=<) + 1]
end

"""
    Scale(f=identity; domain=(nothing,nothing), range=(0,1), outside=:clamp,
          by=:global, share=nothing)

Transform observations and domain endpoints before normalization. Group by
original :row or :col, :rowgroup, :colgroup, or a cell function. A shared
name combines input domains within one matrix context. All members must
declare the same grouping and the same fixed or automatic endpoints.
"""
struct Scale{F,D,R,B}
    transform::F
    domain::D
    range::R
    outside::Symbol
    by::B
    share::Union{Symbol,Nothing}

    function Scale(f=identity; domain=(nothing, nothing), range=(0, 1), outside=:clamp,
                   by=:global, share=nothing)
        by isa Function || by in (:global, :row, :col, :rowgroup, :colgroup) ||
            throw(ArgumentError("invalid scale grouping: $by"))
        isnothing(share) || share isa Symbol || throw(ArgumentError("share must be a symbol"))
        f isa Function || !isempty(methods(f)) || throw(ArgumentError("expected a scale function"))
        outside in (:clamp, :extend, :error) || throw(ArgumentError("invalid outside policy: $outside"))
        finite(x) = x isa Real && isfinite(x)
        domain isa Tuple{Any,Any} && all(x -> isnothing(x) || finite(x), domain) ||
            throw(ArgumentError("expected two finite domain endpoints or nothing"))
        range isa Tuple{Any,Any} && all(finite, range) ||
            throw(ArgumentError("expected two finite range endpoints"))
        return new{typeof(f),typeof(domain),typeof(range),typeof(by)}(f, domain, range, outside, by, share)
    end
end

struct PreparedScale{S,D,T}
    scale::S
    domain::D
    transformed::T
end

"""Return the input bounds of a prepared scale, or `nothing` for an empty automatic domain."""
domain(s::PreparedScale) = s.domain
"""Return the pair of output endpoints of a prepared scale, in mapping order."""
outputrange(s::PreparedScale) = s.scale.range
colorrange(s::PreparedScale) = minmax(outputrange(s)...)

function scale_ticks(s::PreparedScale, values)
    s.scale.transform === log10 && length(values) > 1 || return values
    lo, hi = s.transformed
    step = max(1, ceil(Int, (hi - lo) / 6))
    powers = floor(Int, lo)+1:step:ceil(Int, hi)-1
    ten = oftype(float(first(values)), 10)
    return [first(values); ten .^ powers; last(values)]
end

function transformed(scale, x)
    x isa Real || throw(ArgumentError("expected real observations"))
    y = scale.transform(x)
    y isa Real && isfinite(y) || throw(DomainError(x, "scale transform must return a finite real"))
    return y
end

"""
    MatrixMakie.prepare(scale, values)

Extend for a custom scale. Return a callable mapping one valid observation to
its channel value. The input collection can be empty and can contain repeats.
"""
function prepare(scale::Scale, values)
    a, b = scale.domain
    if isnothing(a) || isnothing(b)
        lo = hi = nothing
        for v in values
            invalid(v) && continue
            v isa Real || throw(ArgumentError("expected real observations"))
            lo = isnothing(lo) ? v : min(lo, v)
            hi = isnothing(hi) ? v : max(hi, v)
        end
        if isnothing(lo)
            # A fixed endpoint must be valid even when the data are all missing.
            isnothing(a) || transformed(scale, a)
            isnothing(b) || transformed(scale, b)
            return PreparedScale(scale, nothing, nothing)
        end
        a = something(a, lo)
        b = something(b, hi)
    end
    a <= b || throw(ArgumentError("domain lower bound exceeds upper bound"))
    fa, fb = transformed(scale, a), transformed(scale, b)
    a != b && fa == fb && throw(ArgumentError("transformed endpoints must be distinct"))
    return PreparedScale(scale, (a, b), (fa, fb))
end

scale_delta(x, y) = x - y
function scale_delta(x::Integer, y::Integer)
    # Subtract nearby large integers exactly, avoiding signed overflow and unsigned wrap.
    signbit(x) != signbit(y) && return float(x) - float(y)
    return x < y ? -float(y - x) : float(x - y)
end

function (s::PreparedScale)(v)
    (isnothing(s.domain) || invalid(v)) && return missing
    a, b = s.domain
    fa, fb = s.transformed
    fv = transformed(s.scale, v)
    l, h = outputrange(s)
    if v < a || v > b
        s.scale.outside === :error && throw(DomainError(v, "outside scale domain"))
        s.scale.outside === :clamp && (fv = v < a ? fa : fb)
    end
    if a == b
        auto_lower, auto_upper = isnothing.(s.scale.domain)
        auto_lower == auto_upper && return l / 2 + h / 2
        return auto_lower ? h : l
    end
    delta, span = scale_delta(fv, fa), scale_delta(fb, fa)
    t = isfinite(delta) && isfinite(span) ? delta / span : (fv / 2 - fa / 2) / (fb / 2 - fa / 2)
    return (1 - t) * l + t * h
end

extrema_values(A, scope) = A
function extrema_values(A::SparseMatrixCSC, scope)
    # One implicit zero suffices for extrema, even when many cells are unstored.
    stored = nonzeros(A)
    if scope === :all && nnz(A) < length(A)
        return Iterators.flatten((stored, (zero(eltype(A)),)))
    end
    return stored
end

function prepare(scale::Scale, source::Source, A)
    !any(isnothing, scale.domain) && return prepare(scale, ())
    values = extrema_values(A, source.scope)
    return prepare(scale, (source(x) for x in values if
                           source.scope !== :nonzero || (!invalid(x) && !iszero(x))))
end

"""Extend `MatrixMakie.get_ticks(prepared)` to supply input values for a custom color scale."""
function get_ticks end
"""Extend `MatrixMakie.get_ticklabels(prepared, ticks)` to label a custom scale's input ticks."""
function get_ticklabels end

struct PreparedChannel{S,P,V,C}
    source::S
    prepared::P
    version::V
    config::C
    observed::Bool
end

struct GroupedScale
    scale::Scale
    groups::Dict{Any,PreparedScale}
end
outputrange(s::GroupedScale) = s.scale.range

function group_key(by, c)
    by === :global && return nothing
    by === :row && return c.i
    by === :col && return c.j
    by isa Function && return by(c)
    key = getproperty(c, by)
    isnothing(key) && throw(ArgumentError("$by requires a grouped layout"))
    return key
end

function source_of(key, binding)
    src = key isa Symbol ? Source(key) : key
    src isa Source || throw(ArgumentError("expected a matrix or context source"))
    isnothing(src.name) || haskey(binding.data, src.name) ||
        throw(ArgumentError("unknown matrix source: $(src.name)"))
    return src
end

function source_version(src, by, binding, meta, L)
    if isnothing(src.name) || by isa Function
        return (binding.revision, meta.revision, L)
    end
    v = binding.versions[src.name]
    by in (:rowgroup, :colgroup) || return v
    axis, fields = by === :rowgroup ? (L.y, meta.versions.rowdata) : (L.x, meta.versions.coldata)
    isnothing(axis.groups) && throw(ArgumentError("$by requires a grouped layout"))
    revision = axis.group_source isa Symbol ? fields[axis.group_source] : 0
    return (v, axis.group_source, revision, axis.groups[axis.inverse])
end

function observation_indices(A, scope)
    if A isa SparseMatrixCSC && scope !== :all
        return (CartesianIndex(rowvals(A)[k], j) for j in axes(A,2) for k in nzrange(A,j))
    end
    return CartesianIndices(A)
end

# Select stored positions and raw zeros before deriving values. Preserve every occurrence.
function observations!(visit, src, by, binding, meta, L)
    data = binding.data
    A = data[something(src.name, :value)]
    for pos in observation_indices(A, src.scope)
        i,j = Tuple(pos)
        if !isnothing(src.name)
            x = A[pos]
            (invalid(x) || (src.scope === :nonzero && iszero(x))) && continue
        end
        c = isnothing(src.name) || by !== :global ?
            CellContext(data, meta.values, L, L.y.inverse[i], L.x.inverse[j]) : nothing
        value = src(isnothing(src.name) ? c : x)
        invalid(value) || visit(group_key(by, c), value)
    end
end

function group_keys(by, binding, meta, L)
    by === :global && return (nothing,)
    by === :row && return axes(binding.data.value,1)
    by === :col && return axes(binding.data.value,2)
    by === :rowgroup && return unique(L.y.groups[L.y.inverse])
    by === :colgroup && return unique(L.x.groups[L.x.inverse])
    return unique(by(CellContext(binding.data, meta.values, L, r, c))
                  for r in eachindex(L.y.perm) for c in eachindex(L.x.perm))
end

function include_extreme!(bounds, k, x)
    invalid(x) && return
    x isa Real || throw(ArgumentError("expected real observations"))
    old = bounds[k]
    bounds[k] = isempty(old) ? (x,x) : (min(old[1],x),max(old[2],x))
end

# Count occupied slots, including invalid values, before adding a group's implicit zero.
function sparse_extrema!(bounds, src, by, A, L)
    if by === :global
        for x in extrema_values(A,src.scope)
            invalid(x) && continue
            src.scope === :nonzero && iszero(x) && continue
            include_extreme!(bounds,nothing,src(x))
        end
        return
    end
    rowwise = by in (:row,:rowgroup)
    axis = rowwise ? L.y : L.x
    key(i) = by in (:row,:col) ? i : axis.groups[axis.inverse[i]]
    remaining = Dict{Any,Int}()
    implicit = src.scope === :all && nnz(A) < length(A)
    if implicit
        for i in eachindex(axis.perm)
            k = key(i)
            remaining[k] = get(remaining,k,0) + size(A,rowwise ? 2 : 1)
        end
    end
    for j in axes(A,2), t in nzrange(A,j)
        k = key(rowwise ? rowvals(A)[t] : j)
        implicit && (remaining[k] -= 1)
        x = nonzeros(A)[t]
        invalid(x) && continue
        src.scope === :nonzero && iszero(x) && continue
        include_extreme!(bounds,k,src(x))
    end
    for (k,n) in remaining
        n > 0 && include_extreme!(bounds,k,src(zero(eltype(A))))
    end
end

function add_extrema!(bounds, scale, src, binding, meta, L)
    for k in group_keys(scale.by, binding, meta, L)
        get!(bounds, k, ())
    end
    any(isnothing, scale.domain) || return
    if !isnothing(src.name) && scale.by isa Symbol
        A = binding.data[src.name]
        A isa SparseMatrixCSC && return sparse_extrema!(bounds,src,scale.by,A,L)
    end
    observations!(src, scale.by, binding, meta, L) do k, x
        include_extreme!(bounds,k,x)
    end
end

function from_extrema(scale, bounds)
    scale.by === :global && return prepare(scale, bounds[nothing])
    return GroupedScale(scale, Dict{Any,PreparedScale}(k => prepare(scale,v) for (k,v) in bounds))
end

function prepare_channel(rule::Pair, binding, previous, keyname, meta, L, shared)
    key, config = rule
    src = source_of(key, binding)
    scale = config isa Function ? Scale(config) : config
    by = scale isa Scale ? scale.by : :global
    group = scale isa Scale && !isnothing(scale.share) ? shared[scale.share] : nothing
    version = source_version(src, by, binding, meta, L)
    isnothing(group) || (version = (version, group.bounds))
    if previous isa PreparedChannel && previous.source === src && previous.config === scale &&
       isequal(previous.version, version)
        return previous
    end
    observed = true
    prepared = try
        if scale isa Union{Levels,Bins}
            scale
        elseif !isnothing(group)
            group.prepared[scale]
        elseif scale isa Scale && by === :global && !isnothing(src.name)
            prepare(scale, src, binding.data[src.name])
        elseif scale isa Scale
            bounds = Dict{Any,Tuple}()
            add_extrema!(bounds, scale, src, binding, meta, L)
            from_extrema(scale, bounds)
        else
            values = Any[]
            observations!(src, by, binding, meta, L) do _, x
                push!(values, x)
            end
            observed = !isempty(values)
            applicable(prepare, scale, values) || throw(ArgumentError("expected a scale with a prepare method"))
            prepare(scale, values)
        end
    catch err
        err isa ArgumentError && err.msg == "expected real observations" || rethrow()
        throw(ArgumentError("$keyname: expected real values from source $(src.name)"))
    end
    return PreparedChannel(src, prepared, version, scale, observed)
end

function channel(rule::PreparedChannel, c)
    src, p = rule.source, rule.prepared
    x = src(isnothing(src.name) ? c : c.data[src.name])
    invalid(x) && return missing
    if p isa GroupedScale
        p = get(p.groups, group_key(p.scale.by, c), nothing)
        isnothing(p) && return missing
    end
    return p(x)
end
