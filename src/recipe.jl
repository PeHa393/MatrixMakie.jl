"""
    matrixplot(data; layout, glyph, encode, mask, style, legend=nothing, ...)
    matrixplot!(axis_or_layer, [data]; legend=nothing, ...)

Draw a numeric heatmap by default. An explicit glyph such as `Tile()` or
`Bubble()` uses its own defaults unless given an encoding. A mask selects
cells before encoding and leaves the scale domain unchanged.

Use `gridvisible=true` for cell borders and `blockvisible=true` for block outlines.
On the first layer, `blockmask=Diag` outlines diagonal blocks and `gridmask=Diag`
selects diagonal cells for the grid. Both default to `nothing` for full coverage.
See [`matrixblocks`](@ref) for block coordinates and [`matrixgrid!`](@ref) for updates.

    fig, ax, p = matrixplot([1 2 3; 4 5 6]; colormap=:viridis)
    matrixlegend(fig[1, 2], p; source=:value)
    matrixplot!(p; glyph=Marker(:star5), mask=c -> c.value == 6,
                encode=(size=0.3, color=:black))

The first layer's `style.glyph` supplies shared defaults. Appended layers
can override them locally. Pass another matrix to use an independent binding.

`matrixplot` returns a `FigureAxisPlot` and adds no legend by default. Use
`legend=Makie.automatic`, a [`GlyphLegend`](@ref), a named tuple of options,
or a tuple of requests placed in successive columns to the right. For a
Bubble with mapped color and continuous size, try
`legend=(Makie.automatic, (preset=:size_range, nsamples=5))`.
In a request, `source` with `values` replays the entire encoding unless
`channel` or `preset` selects a single channel. Use [`matrixlegend`](@ref)
separately to keep a handle for updates.

For custom glyphs, `pathmode=:auto` preserves Bezier paths on Cairo and chooses
a marker or adaptive geometry on GL. Use `:flatten` for straight segments, or
`:path` to require native support. A local command can override the layer.
"""
Makie.@recipe MatrixPlot (context, binding_key) begin
    glyph = nothing
    pathmode = :auto
    encode = NamedTuple()
    mask = nothing
    colormap = :viridis
    colorrange = Makie.automatic
    lowclip = Makie.automatic
    highclip = Makie.automatic
    missingcolor = nothing
    style = NamedTuple()
    Makie.mixin_generic_plot_attributes()...
end

mutable struct MatrixGrid
    options::NamedTuple
    plots::Vector{Makie.Plot}
    restored::Vector{Symbol}
end

struct MatrixContext
    axis::Makie.Axis
    graph::Makie.ComputeGraph
    layers::IdDict{MatrixPlot,Symbol}
    style::NamedTuple
    grid::MatrixGrid
    variables::Dict{Symbol,Makie.ComputeGraph}
    margins::Vector{Makie.Observables.ObserverFunction}
    picks::IdDict{Makie.Plot,Tuple{MatrixPlot,Int}}
end

struct DataBinding
    revision::Int
    data::NamedTuple
    versions::NamedTuple
end

const DataInput = Union{AbstractMatrix,NamedTuple,MatrixData}

"""Reusable drawing options for one layer. Explicit call keywords take precedence."""
struct Layer{T<:NamedTuple}
    options::T
    function Layer(glyph; kwargs...)
        check_pathmode(get(kwargs, :pathmode, :auto))
        options = (; glyph, kwargs...)
        new{typeof(options)}(options)
    end
end

matrixplot(data::DataInput, spec::Layer; kwargs...) = matrixplot(data; spec.options..., kwargs...)
matrixplot!(ax::Makie.Axis, data::DataInput, spec::Layer; kwargs...) =
    matrixplot!(ax, data; spec.options..., kwargs...)
matrixplot!(p::MatrixPlot, spec::Layer; kwargs...) = matrixplot!(p; spec.options..., kwargs...)
matrixplot!(p::MatrixPlot, data::DataInput, spec::Layer; kwargs...) =
    matrixplot!(p, data; spec.options..., kwargs...)

function check_layout(D, L)
    L isa MatrixLayout || throw(ArgumentError("expected a MatrixLayout"))
    for (axis, weights, fields, topdown) in ((L.y, D.rowweights, D.rowdata, true),
                                             (L.x, D.colweights, D.coldata, false))
        length(axis.perm) == length(weights) || throw(DimensionMismatch("layout size does not match matrix"))
        expected = AxisLayout(weights, axis.perm, topdown, fields, axis.group_source, gap_source(axis))
        if !isnothing(axis.gap_rule)
            dim = topdown ? :row : :col
            length(axis.gap) == length(expected.gap) ||
                throw(ArgumentError("$dim gap count does not match groups"))
            for k in eachindex(axis.gap)
                axis.gap[k] == expected.gap[k] ||
                    throw(ArgumentError("$dim gap at boundary $k does not match metadata"))
                if !isnothing(axis.gap_levels) && axis.gap_levels[k] !== expected.gap_levels[k]
                    throw(ArgumentError("$dim gap level at boundary $k does not match metadata"))
                end
            end
        end
        for key in (:inverse, :lo, :hi, :centers, :widths, :weights, :limits, :blocks, :groups, :uniform)
            isequal(getfield(axis, key), getfield(expected, key)) ||
                throw(ArgumentError("layout $key does not match weights, groups and permutation"))
        end
    end
end

# Keep a stable graph output type even when a vector or its element type changes.
struct MetadataState
    revision::Int
    sources::NamedTuple
    values::NamedTuple
    versions::NamedTuple
end

function MetadataState(D::MatrixData)
    sources = merge((rowdata=(;), coldata=(;)), D.sources)
    versions = (rowdata=map(_ -> 0, D.rowdata), coldata=map(_ -> 0, D.coldata),
                rownames=0, colnames=0, rowweights=0, colweights=0)
    return MetadataState(0, sources, D.metadata, versions)
end

function MatrixContext(ax::Makie.Axis, D::MatrixData, layout, style, grid)
    L = isnothing(layout) ? MatrixLayout(D) : layout
    isnothing(layout) || check_layout(D, L)
    options = checked_grid(grid.options)
    grid.options = merge(options, (blockmask=checked_blockmask(L, options.blockmask),))
    graph = Makie.ComputeGraph()
    Makie.add_input!(graph, :geometry, L)
    Makie.add_input!(graph, :shared, Dict{Symbol,NamedTuple}())
    Makie.add_input!(graph, :metadata, MetadataState(D))
    Makie.add_input!(graph, :matrix_visible, true)
    Makie.add_input!(graph, :pixel_area, ax.scene.viewport)
    Makie.add_input!(graph, :axis_limits, ax.finallimits)
    map!(graph, [:pixel_area, :axis_limits], :pixel_scale) do area, limits
        Makie.widths(area) ./ Makie.widths(limits)
    end
    return MatrixContext(ax, graph, IdDict{MatrixPlot,Symbol}(), style, grid,
                         Dict{Symbol,Makie.ComputeGraph}(), Makie.Observables.ObserverFunction[],
                         IdDict{Makie.Plot,Tuple{MatrixPlot,Int}}())
end

# Form a candidate from inputs only. No layer reads another layer's prepared rules.
function shared_domains(ctx; layer=nothing, encode=nothing, removing=false,
                        changes=(), meta=ctx.graph.metadata[], layout=ctx.graph.geometry[])
    old = ctx.graph.shared[]
    groups = Dict{Symbol,NamedTuple}()
    bindings = Dict{Symbol,Any}(changes)
    function register(p, key, encoding)
        encoding isa Function && return
        rules = encoding isa Pair ? (; encode=encoding) : fields_of(encoding)
        for (channel, rule) in pairs(rules)
            rule isa Pair && last(rule) isa Scale || continue
            scale = last(rule)
            name = scale.share
            isnothing(name) && continue
            binding = get!(() -> ctx.graph[key][], bindings, key)
            src = source_of(first(rule), binding)
            group = get!(groups, name) do
                (; by=scale.by, domain=scale.domain, channel, members=Dict{Tuple{UInt,Symbol},Tuple}())
            end
            if group.by !== scale.by || group.domain != scale.domain
                throw(ArgumentError("share=:$name requires identical by and domain declarations " *
                                    "for channels $(group.channel) and $channel"))
            end
            version = source_version(src, scale.by, binding, meta, layout)
            group.members[(objectid(p),channel)] = (key,src,version,scale)
        end
    end
    for (p,key) in ctx.layers
        p === layer || register(p, key, p.encode[])
    end
    isnothing(layer) || removing || register(layer, layer.binding_key[], encode)
    for (name, group) in groups
        if haskey(old,name) && isequal(old[name].members, group.members)
            groups[name] = old[name]
            continue
        end
        bounds = Dict{Any,Tuple}()
        for (key,src,_,scale) in values(group.members)
            add_extrema!(bounds, scale, src, bindings[key], meta, layout)
        end
        # Validate every transform against the union before updating existing layers.
        prepared = Dict{Scale,Union{GroupedScale,PreparedScale}}()
        for (_,_,_,scale) in values(group.members)
            get!(() -> from_extrema(scale,bounds), prepared, scale)
        end
        groups[name] = (; group..., bounds, prepared)
    end
    return isequal(groups,old) ? old : groups
end

Makie.update!(p::MatrixPlot, options::AbstractDict{Symbol}) = Makie.update!(p; options...)

function Makie.update!(p::MatrixPlot; kwargs...)
    haskey(kwargs, :pathmode) && check_pathmode(kwargs[:pathmode])
    if haskey(kwargs, :encode)
        ctx = matrix_context(p)
        shared = shared_domains(ctx; layer=p, encode=kwargs[:encode])
        if shared !== ctx.graph.shared[]
            all(k -> haskey(p.attributes.inputs,k), keys(kwargs)) || throw(ArgumentError("unknown layer attribute"))
            # Mark both graphs dirty before either publishes the new encoding.
            Makie.ComputePipeline._setproperty!(ctx.graph, :shared, shared)
            try
                Makie.update!(p.attributes; kwargs...)
            finally
                Makie.ComputePipeline.update_observables!(ctx.graph)
            end
            return
        end
    end
    Makie.update!(p.attributes; kwargs...)
    return
end

function Base.setproperty!(p::MatrixPlot, key::Symbol, value::NamedTuple)
    Makie.update!(p; key => value)
    return value
end

function Base.setproperty!(p::MatrixPlot, key::Symbol, value::Symbol)
    key === :pathmode && check_pathmode(value)
    return invoke(setproperty!, Tuple{Makie.Plot,Symbol,Any}, p, key, value)
end

function Base.setproperty!(p::MatrixPlot, key::Symbol, value::Union{Pair,Function})
    key === :encode || return invoke(setproperty!, Tuple{Makie.Plot,Symbol,Any}, p, key, value)
    Makie.update!(p; encode=value)
    return value
end

function add_layer!(ctx, key::Symbol; glyph=nothing, encode=Makie.automatic, style=(;), legend=nothing, kwargs...)
    requests = legend isa Tuple ? legend : isnothing(legend) ? () : (legend,)
    for item in requests
        pos = item isa NamedTuple ? get(item, :position, nothing) : item
        pos isa LegendPosition || throw(ArgumentError("provide a legend position on an existing axis"))
    end
    if encode === Makie.automatic
        encode = isnothing(glyph) ? (color=:value => identity,) : (;)
    end
    p = matrixplot!(ctx.axis, ctx, key; glyph=something(glyph, Tile()), encode, style, kwargs...)
    ctx.layers[p] = key
    try
        for request in requests
            layer_legend!(p, request)
        end
    catch
        delete!(ctx.axis, p)
        rethrow()
    end
    return p
end

function add_layer!(ctx, data::NamedTuple; kwargs...)
    key = gensym(:binding)
    Makie.add_input!(ctx.graph, key, DataBinding(0, data, map(_ -> 0, data)))
    try
        return add_layer!(ctx, key; kwargs...)
    catch
        haskey(ctx.graph, key) && delete!(ctx.graph, key)
        isempty(ctx.layers) && empty!(ctx.graph)
        rethrow()
    end
end

"""
    matrixplot!(ax::Makie.Axis, data; legend=nothing, ...)
    matrixplot!(p::MatrixPlot, [data]; legend=nothing, ...)

Return a new `MatrixPlot` on an existing axis or in the layout of layer `p`.
Supply a position for each legend, e.g.
`legend=(position=fig[2, 1], preset=:size_range, labelposition=:bottom)`.
A bare position with `label` draws one symbol. Use `spec` for a reusable
[`GlyphLegend`](@ref). Each legend belongs to the returned layer.
See [`matrixplot`](@ref) for the other drawing options.
"""
function matrixplot!(ax::Makie.Axis, data::DataInput; layout=nothing, matrixticks=false, kwargs...)
    D = MatrixData(data)
    theme = Makie.theme(ax.scene, :MatrixPlot; default=(;))
    inherited = fields_of(get(fields_of(get(theme, :style, (;))), :glyph, (;)))
    style = fields_of(get(kwargs, :style, (;)))
    # Private keywords of a custom glyph belong only to that layer.
    shared = get(kwargs, :glyph, nothing) isa Union{Nothing,BuiltinGlyph} ?
             merge(inherited, fields_of(get(style, :glyph, (;)))) : inherited
    grid = MatrixGrid(grid_options(theme, style, kwargs), Makie.Plot[], Symbol[])
    ctx = MatrixContext(ax, D, layout, shared, grid)
    layer = (; (k => v for (k,v) in kwargs if !(k in GRID_KEYS))...)
    p = add_layer!(ctx, D.matrices; layer...)
    try
        install_grid!(ctx)
        matrixticks && install_matrix_ticks!(p, (;))
    catch
        delete!(ax, p)
        rethrow()
    end
    return p
end

function matrixplot(data::DataInput; axis=(;), figure=(;), legend=nothing, matrixticks=true, kwargs...)
    fig = Makie.Figure(; figure...)
    ax = Makie.Axis(fig[1, 1]; xautolimitmargin=(0, 0), yautolimitmargin=(0, 0), axis...)
    if !isnothing(legend)
        items = legend isa Tuple ? legend : (legend,)
        legend = ntuple(length(items)) do i
            item = items[i]
            item isa LegendPosition && return item
            opts = item isa NamedTuple ? item : (; spec=item)
            return (; position=fig[1,i+1], opts...)
        end
    end
    p = matrixplot!(ax, data; legend, kwargs...)
    matrixticks && install_matrix_ticks!(p, axis)
    return Makie.FigureAxisPlot(fig, ax, p)
end

function matrix_context(p::MatrixPlot)
    ctx = p.context[]
    haskey(ctx.layers, p) && any(q -> q === p, ctx.axis.scene.plots) ||
        throw(ArgumentError("matrix plot has been deleted"))
    return ctx
end

function append_context(p, kwargs)
    ctx = matrix_context(p)
    for name in (:layout, :axis, :figure, META_KEYS..., :rowperm, :colperm,
                 :rowgroups, :colgroups, :rowgap, :colgap, :grid, :matrixticks, GRID_KEYS...)
        haskey(kwargs, name) && throw(ArgumentError("cannot set $name on an appended layer"))
    end
    style = fields_of(get(kwargs, :style, (;)))
    any(k -> haskey(style,k), (:grid,:block)) &&
        throw(ArgumentError("grid and block styles belong to the shared context"))
    return ctx
end

function matrixplot!(p::MatrixPlot; kwargs...)
    ctx = append_context(p, kwargs)
    return add_layer!(ctx, ctx.layers[p]; kwargs...)
end

function matrixplot!(p::MatrixPlot, data; kwargs...)
    ctx = append_context(p, kwargs)
    D = MatrixData(data)
    meta = ctx.graph.metadata[]
    size(D.value) == size(p.binding[].data.value) || throw(DimensionMismatch("layer size does not match layout"))
    for (key, proposed) in pairs(D.sources)
        if key in (:rowdata, :coldata)
            fields = meta.values[key]
            for (name, v) in pairs(proposed)
                haskey(fields, name) && isequal(fields[name], v) ||
                    throw(ArgumentError("conflicting $key.$name"))
            end
        else
            isequal(get(meta.sources, key, meta.values[key]), proposed) ||
                throw(ArgumentError("conflicting $key"))
        end
    end
    return add_layer!(ctx, D.matrices; kwargs...)
end

"""Set visibility for the whole matrix without changing individual layer settings."""
function matrixvisible!(p::MatrixPlot, flag::Bool)
    ctx = matrix_context(p)
    Makie.update!(ctx.graph; matrix_visible=flag)
    return p
end

function Base.delete!(scene::Makie.Scene, p::MatrixPlot)
    ctx = matrix_context(p)
    scene === ctx.axis.scene || throw(ArgumentError("matrix plot belongs to a different scene"))
    shared = shared_domains(ctx; layer=p, removing=true)
    release_decorations!(p, ctx)
    for child in p.plots
        delete!(ctx.picks,child)
    end
    disconnect_children!(p)
    invoke(delete!, Tuple{Makie.Scene,Makie.AbstractPlot}, scene, p)
    # Discard pending work without resolving a user mask or encoding during deletion.
    empty!(p.plots)
    # Detach leaves first: recursive removal mutates ComputePipeline's sibling list.
    delete!(p.attributes, :index_map; force=true)
    if haskey(p, :use_heatmap)
        delete!(p.attributes, :show_heatmap; force=true)
    else
        release_batches!(p)
    end
    delete!(p.attributes, :encoded; force=true, recursive=true)
    delete!(p.attributes, :channels)
    delete!(p.attributes, :binding; force=true, recursive=true)
    delete!(p.attributes, :metadata)
    delete!(p.attributes, :shared)
    Makie.add_input!(p.attributes, :index_map, Int[])
    key = pop!(ctx.layers, p)
    shared === ctx.graph.shared[] || Makie.update!(ctx.graph; shared)
    if !(key in values(ctx.layers))
        release_variables!(ctx,key)
        delete!(ctx.graph, key)
    end
    if isempty(ctx.layers)
        release_variables!(ctx,:metadata)
        release_margins!(ctx)
        delete!(ctx.graph, :metadata)
        empty!(ctx.graph)
    end
    return nothing
end

"""Delete just the layers of the matrix containing `p`."""
function deletematrix!(p::MatrixPlot)
    ctx = matrix_context(p)
    for layer in collect(keys(ctx.layers))
        delete!(ctx.axis, layer)
    end
    return ctx.axis
end

"""
    matrixlayout(p::MatrixPlot)

Return the current shared layout of a live layer. Query it again after changes to
weights, groups or ordering. Use `cellcenter(p, i, j; index=:original)` to locate a data entry.
"""
matrixlayout(p::MatrixPlot) = matrix_context(p).graph.geometry[]
rowblocks(p::MatrixPlot) = rowblocks(matrixlayout(p))
colblocks(p::MatrixPlot) = colblocks(matrixlayout(p))
matrixblocks(p::MatrixPlot) = matrixblocks(matrixlayout(p))
rowgaps(p::MatrixPlot) = rowgaps(matrixlayout(p))
colgaps(p::MatrixPlot) = colgaps(matrixlayout(p))
gapat(p::MatrixPlot, xy) = gapat(matrixlayout(p), xy)
gapat(p::MatrixPlot, x::Real, y::Real) = gapat(matrixlayout(p), x, y)

function Makie.data_limits(p::MatrixPlot)
    L = p.geometry[]
    return Makie.Rect3d(0, 0, 0, last(L.x.limits), last(L.y.limits), 0)
end

Makie.boundingbox(p::MatrixPlot, space::Symbol=:data) =
    Makie.apply_transform_and_model(p, Makie.data_limits(p))

function Makie.plot!(p::MatrixPlot)
    check_pathmode(p.pathmode[])
    graph = p.context[].graph
    Makie.add_input!(p.attributes, :binding, graph[p.binding_key[]])
    Makie.add_input!(p.attributes, :geometry, graph.geometry)
    Makie.add_input!(p.attributes, :shared, graph.shared)
    Makie.add_input!(p.attributes, :metadata, graph.metadata)
    Makie.add_input!(p.attributes, :pixel_scale, graph.pixel_scale)
    Makie.add_input!(p.attributes, :axis_limits, graph.axis_limits)
    Makie.add_input!(p.attributes, :allow_culling, true)
    Makie.add_input!(p.attributes, :matrix_visible, graph.matrix_visible)
    try
        # Keep scalar and per-channel attribute configurations interchangeable.
        for key in (:encode, :colormap, :lowclip, :highclip, :colorrange)
            if p[key][] isa Makie.Attributes && haskey(p.attributes.inputs, key)
                initial = fields_of(p[key][])
                delete!(p.attributes, key)
                Makie.add_input!((_, x) -> Ref{Any}(x), p.attributes, key, initial)
            end
        end
        for (key, fill, fallback) in ((:colormap,:fill_map,:viridis), (:lowclip,:fill_low,Makie.automatic),
                                      (:highclip,:fill_high,Makie.automatic))
            map!(x -> Ref{Any}(palette_field(x, :color, fallback)), p, key, fill)
        end
        candidate = shared_domains(p.context[]; layer=p, encode=p.encode[])
        pending = Ref{Any}(candidate)
        inputs = [:glyph, :binding, :encode, :colorrange, :metadata, :geometry, :shared]
        Makie.register_computation!(p, inputs,
                                    [:rules, :marker_colorrange]) do inputs, changed, cached
            glyph, binding, encode, limits, meta, layout, shared = inputs
            previous = isnothing(cached) ? nothing : cached.rules
            rules = prepare_rules(glyph, binding, encode, previous, meta, layout, something(pending[], shared))
            reuse = !changed.encode && rules === previous
            reuse && !changed.colorrange && return nothing
            limits = color_limits(glyph, rules, limits)
            return (reuse ? nothing : Ref{Any}(rules), Ref{Any}(limits))
        end
        inputs = [:glyph, :rules, :colorrange, :colormap, :lowclip, :highclip]
        map!(p, inputs, :stroke_palette) do glyph, rules, ranges, cmap, low, high
            limits = color_limits(glyph, rules, ranges, :strokecolor)
            Ref{Tuple}((limits, palette_field(cmap, :strokecolor, :viridis),
                        palette_field(low, :strokecolor, Makie.automatic),
                        palette_field(high, :strokecolor, Makie.automatic)))
        end
        map!(p, [:glyph, :style], :glyph_style) do glyph, style
            Ref{NamedTuple}(glyph_defaults(glyph, p.context[].style, style))
        end
        map!(p, :missingcolor, :substitute) do color
            isnothing(color) && return Ref{Any}(nothing)
            color isa Real && throw(ArgumentError("missingcolor must be a concrete color"))
            return Ref{Any}(color_value(color))
        end
        cache = Dict{Int,Union{Nothing,NamedTuple}}()
        previous_mask = Ref{Any}(nothing)
        previous_window = Ref{Union{Nothing,Tuple{UnitRange{Int},UnitRange{Int}}}}(nothing)
        inputs = [:glyph, :binding, :metadata, :geometry, :mask, :rules, :glyph_style,
                  :axis_limits, :pixel_scale, :allow_culling, :model, :space]
        Makie.register_computation!(p, inputs, [:channels]) do args, changed, cached
            glyph, binding, meta, layout, mask, rules, style, limits, scale, allow, model, space = args
            ax = p.context[].axis
            window = if allow && glyph isa Bubble && space === :data && isone(model) &&
                        ax.xscale[] === ax.yscale[] === identity
                bubble_window(layout,limits,scale,mask,rules,style)
            end
            version = mask_version(mask,binding,meta)
            custom = rules isa Function || (rules isa NamedTuple && any(x -> x isa Function, rules))
            reset = isnothing(cached) || changed.rules || changed.geometry || changed.mask ||
                    changed.glyph || version != previous_mask[] || (custom && (changed.binding || changed.metadata))
            !reset && window == previous_window[] && return nothing
            (reset || isnothing(window)) && empty!(cache)
            result = if isnothing(window)
                encode_cells(glyph,binding.data,meta.values,layout,mask,rules)
            else
                encode_cells(glyph,binding.data,meta.values,layout,mask,rules,window...,cache)
            end
            previous_mask[] = version
            previous_window[] = window
            return (result,)
        end
        map!(style_cells, p, [:glyph, :channels, :glyph_style, :substitute], :encoded)
        map!(&, p, [:visible, :matrix_visible], :layer_visible)
        map!(x -> something(x, Makie.RGBAf(0,0,0,0)), p, :substitute, :nan_color)
        if !(p.glyph[] isa Tile)
            glyph_nodes!(p)
        else
            tile_plot!(p)
        end
        pending[] = nothing
        candidate === graph.shared[] || Makie.update!(graph; shared=candidate)
    catch
        for child in p.plots
            delete!(p.context[].picks,child)
        end
        disconnect_children!(p)
        Makie.ComputePipeline.unsafe_disconnect_from_parents!(p.attributes)
        Makie.free(p)
        rethrow()
    end
    return p
end
