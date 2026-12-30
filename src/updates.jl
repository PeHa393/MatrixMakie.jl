function shared_options(datasets, current)
    proposed = (;)
    for D in datasets, (key, value) in pairs(D.sources)
        if key in (:rowdata, :coldata)
            names = keys(current[key])
            issetequal(keys(value), names) || throw(ArgumentError("$key fields must stay the same"))
            value = NamedTuple{names}(value)
        end
        if haskey(proposed, key)
            isequal(proposed[key], value) || throw(ArgumentError("conflicting $key"))
        else
            proposed = merge(proposed, (; key => value))
        end
    end
    return proposed
end

function patch_fields(current, patch, key)
    fields = get(patch, key, (;))
    fields isa NamedTuple || throw(ArgumentError("$key must be a named tuple"))
    issubset(keys(fields), keys(current)) || throw(ArgumentError("unknown $key field"))
    return merge(current, fields)
end

function candidate_metadata(old, patch, dims, olddims)
    isempty(patch) && dims == olddims && return old
    rows = patch_fields(old.values.rowdata, patch, :rowdata)
    cols = patch_fields(old.values.coldata, patch, :coldata)
    sources = merge(old.sources, patch, (rowdata=rows, coldata=cols))
    revision = old.revision + 1
    function version(key, axis, resized)
        source = get(sources, key, nothing)
        changed = resized || haskey(patch, key) ||
                  (source isa Symbol && haskey(get(patch, axis, (;)), source))
        return changed ? revision : old.versions[key]
    end
    function field_versions(key)
        changes = map(_ -> revision, get(patch, key, (;)))
        return merge(old.versions[key], changes)
    end
    r, c = dims .!= olddims
    versions = (rowdata=field_versions(:rowdata), coldata=field_versions(:coldata),
                rownames=version(:rownames, :rowdata, r), colnames=version(:colnames, :coldata, c),
                rowweights=version(:rowweights, :rowdata, r), colweights=version(:colweights, :coldata, c))
    values = resolve_metadata(dims, sources; previous=old.values,
                              rows_changed=versions.rowweights == revision,
                              cols_changed=versions.colweights == revision)
    return MetadataState(revision, sources, values, versions)
end

function matches_weights(axis, weights)
    # The caller can resubmit a modified vector that still aliases the shared input.
    return length(axis.perm) == length(weights) &&
           all(k -> axis.weights[k] == Float64(weights[axis.perm[k]]), eachindex(axis.perm))
end

function candidate_axis(axis, meta, topdown)
    w, fields = topdown ? (:rowweights, :rowdata) : (:colweights, :coldata)
    weights = meta.values[w]
    source = axis.group_source
    versions = meta.versions[fields]
    changed = source isa Symbol && versions[source] == meta.revision
    rule = axis.gap_rule
    if rule isa LevelGaps
        changed |= any(pair -> versions[first(pair)] == meta.revision, rule.levels)
    elseif rule isa Function
        changed |= any(==(meta.revision), versions)
    end
    if !changed && (meta.versions[w] != meta.revision || matches_weights(axis, weights))
        return axis
    end
    order = axis.explicit_perm ? axis.perm : Makie.automatic
    return AxisLayout(weights, order, topdown, meta.values[fields], source, gap_source(axis))
end

function candidate_geometry(old, meta, layout)
    if !isnothing(layout)
        check_layout(meta.values, layout)
        return layout
    end
    x = candidate_axis(old.x, meta, false)
    y = candidate_axis(old.y, meta, true)
    return MatrixLayout(x, y)
end

function publish!(plots, replacements; layout=nothing, metadata=nothing, fields=nothing)
    ctx = matrix_context(first(plots))
    targets = map(isnothing(metadata) ? plots : ()) do p
        matrix_context(p) === ctx || throw(ArgumentError("plots belong to different matrix contexts"))
        ctx.layers[p]
    end
    allunique(targets) || throw(ArgumentError("each binding must be specified only once"))

    old = ctx.graph.geometry[]
    olddims = (length(old.y.perm), length(old.x.perm))
    datasets = map(MatrixData, replacements)
    dims = isempty(datasets) ? olddims : size(first(datasets).value)
    if dims != olddims && !issubset(values(ctx.layers), targets)
        throw(DimensionMismatch("resizing requires every live binding, including hidden layers"))
    end

    changes = Pair{Symbol,Any}[]
    for (key, D) in zip(targets, datasets)
        current = ctx.graph[key][]
        issetequal(keys(D.matrices), keys(current.data)) || throw(ArgumentError("matrix names must stay the same"))
        size(D.value) == dims || throw(DimensionMismatch("bindings must have the same dimensions"))
        # Carry the revision with the storage through every child graph, even for equal matrices.
        revision = current.revision + 1
        names = isnothing(fields) ? keys(D.matrices) : fields
        versions = merge(current.versions, (; (k => revision for k in names)...))
        push!(changes, key => DataBinding(revision, D.matrices, versions))
    end
    current = ctx.graph.metadata[]
    patch = isnothing(metadata) ? shared_options(datasets, current.values) : metadata
    meta = candidate_metadata(current, patch, dims, olddims)
    meta === current || push!(changes, :metadata => meta)
    next = meta === current && isnothing(layout) ? old : candidate_geometry(old, meta, layout)
    if next !== old
        mask = ctx.grid.options.blockmask
        mask isa AbstractVector && check_block_indices(next, mask)
        push!(changes, :geometry => next)
    end
    all(change -> haskey(ctx.graph.inputs, first(change)), changes) || error("missing matrix input")
    dims == olddims || check_legend_cells(ctx, dims)
    if !isempty(ctx.graph.shared[])
        shared = shared_domains(ctx; changes, meta, layout=next)
        shared === ctx.graph.shared[] || push!(changes, :shared => shared)
    end
    next === old || invalidate_heatmap_grids!(ctx)
    Makie.update!(ctx.graph, changes)
    next === old || Makie.reset_limits!(ctx.axis)
    return first(plots)
end

function bound_data(p)
    ctx = matrix_context(p)
    return ctx.graph[ctx.layers[p]][].data
end

"""Replace a complete binding or just the matrices specified as keywords."""
updatedata!(p::MatrixPlot, data) = publish!((p,), (data,))
function updatedata!(p::MatrixPlot; kwargs...)
    data = merge(bound_data(p), (; kwargs...))
    return publish!((p,), (data,); fields=keys(kwargs))
end

"""Validate and commit one or more `plot => data` pairs with an optional shared layout."""
function updatedata!(pair::Pair{<:MatrixPlot}, rest::Pair{<:MatrixPlot}...; layout=nothing)
    pairs = (pair, rest...)
    return publish!(map(first, pairs), map(last, pairs); layout)
end

"""Re-evaluate layers sharing the specified binding or bindings after in-place edits."""
function notifydata!(p::MatrixPlot, names::Symbol...)
    data = bound_data(p)
    all(k -> haskey(data, k), names) || throw(ArgumentError("unknown matrix name"))
    return publish!((p,), (data,); fields=isempty(names) ? nothing : names)
end

function notifydata!(p::MatrixPlot, q::MatrixPlot, rest::MatrixPlot...)
    plots = (p, q, rest...)
    return publish!(plots, map(bound_data, plots))
end

"""
    updatemeta!(p; rowdata=(group=g,), rowweights=:area, ...)

Replace existing row or column fields and/or their label and weight sources
across all layers of the matrix. Omitted fields and sources are retained.
"""
updatemeta!(p::MatrixPlot; kwargs...) = publish!((p,), (); metadata=(; kwargs...))

"""
    notifymeta!(p)
    notifymeta!(p; rowdata=(:group,), coldata=(:name,))

Notify all layers after in-place edits. Specify tuples of field names for targeted
updates. Omit both keywords for direct vectors or storage shared by several uses.
"""
function notifymeta!(p::MatrixPlot; rowdata=nothing, coldata=nothing)
    sources = matrix_context(p).graph.metadata[].sources
    function select(fields, names)
        isnothing(names) && return (;)
        names isa Tuple{Vararg{Symbol}} && allunique(names) && issubset(names, keys(fields)) ||
            throw(ArgumentError("expected a tuple of existing metadata field names"))
        return NamedTuple{names}(fields)
    end
    patch = isnothing(rowdata) && isnothing(coldata) ? sources :
            (rowdata=select(sources.rowdata, rowdata), coldata=select(sources.coldata, coldata))
    return publish!((p,), (); metadata=patch)
end
