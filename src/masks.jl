abstract type CellMask end

struct Region{F} <: CellMask
    compare::F
end
"""Strict upper triangle in display order."""
const Upper = Region(<)
"""Strict lower triangle in display order."""
const Lower = Region(>)
"""Main diagonal in display order."""
const Diag = Region(==)

"""
    Where(f)

Select a cell when `f(c)` returns `true`. For `blockmask`, the predicate receives
a block from [`matrixblocks`](@ref) with layout information only. In either
case `false` and `missing` skip the item. Other results are invalid.
Combine masks with `&`, `|` and `!`. Use structural regions for `gridmask`.
"""
struct Where{F} <: CellMask
    predicate::F
end

"""
    Nonzero(name::Symbol)

Select finite, nonzero numbers in the named matrix of this layer. Missing
values and both signs of zero are excluded. Other values are an error.
Combine with `&`, `|` or `!`. This mask does not change the scale domain.
"""
struct Nonzero <: CellMask
    name::Symbol
end

finite_nonzero(x::Number) = isfinite(x) && !iszero(x)
finite_nonzero(::Missing) = false
finite_nonzero(x) = throw(ArgumentError("Nonzero requires numeric data, got $(typeof(x))"))
selected(m::Nonzero, c) = finite_nonzero(c.data[m.name])

struct Combination{F,A,B} <: CellMask
    op::F
    a::A
    b::B
end

Base.:&(a::CellMask, b::CellMask) = Combination(&, a, b)
Base.:|(a::CellMask, b::CellMask) = Combination(|, a, b)
Base.:!(a::CellMask) = Combination(!, a, nothing)

structural(mask) = false
structural(::Union{Nothing,Region}) = true
structural(m::Combination) = structural(m.a) && structural(m.b)

block_filter(::Union{Nothing,Region}) = true
block_filter(w::Where) = !(w.predicate isa CellMask) || block_filter(w.predicate)
block_filter(m::Combination) = block_filter(m.a) && block_filter(m.b)
block_filter(mask) = false

function check_block_indices(L, coords)
    dims = size(matrixblocks(L))
    for rc in coords
        rc isa Tuple{Integer,Integer} && !any(x -> x isa Bool, rc) &&
            1 <= rc[1] <= dims[1] && 1 <= rc[2] <= dims[2] ||
            throw(ArgumentError("invalid block coordinate $rc for block matrix $dims"))
    end
end

function checked_blockmask(L, mask)
    if mask isa AbstractVector
        check_block_indices(L, mask)
        return unique!(NTuple{2,Int}[rc for rc in mask])
    end
    block_filter(mask) || throw(ArgumentError("expected block coordinates or a combination of regions and Where for blockmask"))
    return mask
end

selected_blocks(B, coords::AbstractVector) = (B[r,c] for (r,c) in coords)
selected_blocks(B, ::typeof(Diag)) = (B[i,i] for i in 1:min(size(B)...))
selected_blocks(B, mask) = (b for b in B if selected(mask, b))

mask_version(::Union{Nothing,Region}, binding, meta) = ()
function mask_version(m::Nonzero, binding, meta)
    haskey(binding.versions,m.name) || throw(ArgumentError("unknown matrix source: $(m.name)"))
    return binding.versions[m.name]
end
mask_version(m::Combination, b, meta) = (mask_version(m.a,b,meta), mask_version(m.b,b,meta))
mask_version(mask, binding, meta) = (binding.revision,meta.revision)

local_mask(::Union{Nothing,Region,Nonzero}) = true
local_mask(m::Combination) = local_mask(m.a) && local_mask(m.b)
local_mask(mask) = false

selected(::Nothing, c) = true
selected(r::Region, c) = r.compare(c.row, c.col)
selected(w::Where, c) = selected(w.predicate, c)
function selected(m::Combination, c)
    m.op === (!) && return !selected(m.a, c)
    m.op === (&) && return selected(m.a, c) && selected(m.b, c)
    return selected(m.a, c) || selected(m.b, c)
end

function selected(f, c)
    result = f(c)
    ismissing(result) && return false
    result isa Bool || throw(ArgumentError("mask must return Bool or missing"))
    return result
end

# Resolve sources once, including branches which short-circuit in selected.
candidate_source(mask, data) = mask
function candidate_source(mask::Nonzero, data)
    haskey(data, mask.name) || throw(ArgumentError("unknown matrix source: $(mask.name)"))
    A = data[mask.name]
    typeintersect(eltype(A), Union{Number,Missing}) === Union{} &&
        throw(ArgumentError("Nonzero requires numeric data"))
    return A isa SparseMatrixCSC ? A : nothing
end
candidate_source(m::Combination, data) =
    Combination(m.op, candidate_source(m.a,data), candidate_source(m.b,data))

candidate_rows(mask, L, rows, col, slots) = rows
candidate_rows(::typeof(Upper), L, rows, col, slots) = intersect(rows, 1:col-1)
candidate_rows(::typeof(Lower), L, rows, col, slots) = intersect(rows, col+1:last(rows))
candidate_rows(::typeof(Diag), L, rows, col, slots) = intersect(rows, col:col)

function candidate_rows(A::SparseMatrixCSC, L, rows, col, slots)
    ks = nzrange(A,L.x.perm[col])
    ii, vv = rowvals(A), nonzeros(A)
    if !L.y.explicit_perm
        if length(rows) != size(A,1) && !isempty(ks)
            colrows = view(ii,ks)
            ks = ks[searchsortedfirst(colrows,first(rows)):searchsortedlast(colrows,last(rows))]
        end
        slots[] += length(ks)
        return (Int(ii[k]) for k in ks if finite_nonzero(vv[k]))
    end
    slots[] += length(ks)
    return sort!([L.y.inverse[ii[k]] for k in ks if L.y.inverse[ii[k]] in rows && finite_nonzero(vv[k])])
end

function candidate_rows(m::Combination, L, rows, col, slots)
    m.op === (!) && return rows
    a = candidate_rows(m.a,L,rows,col,slots)
    b = candidate_rows(m.b,L,rows,col,slots)
    if m.op === (&)
        a isa AbstractRange && b isa AbstractRange && return intersect(a,b)
        a isa AbstractRange && return (r for r in b if r in a)
        b isa AbstractRange && return (r for r in a if r in b)
        return intersect(collect(a),collect(b))
    end
    (a === rows || b === rows) && return rows
    return unique!(sort!([collect(a); collect(b)]))
end
