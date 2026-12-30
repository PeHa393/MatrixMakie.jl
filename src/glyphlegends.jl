"""
    GlyphLegend(:value; values, fixed=(;), group=nothing, labels=nothing, title="")
    GlyphLegend(; cells, index=:display, labels=nothing, title="")
    GlyphLegend(; samples, labels=nothing, title="")

Build a reusable specification for complete glyphs. Choose one input:

- Supply raw `values` for the named field, other fields in `fixed` and a
  `group` for grouped scales. Each sample runs through the layer's encoding.
- Select real `cells` by displayed or `:original` index pairs. These samples
  follow data updates and must stay in bounds when resizing the matrix.
- Give final channel named tuples in `samples` to bypass the encoding.

Supply one label per input, even when some glyphs will be skipped.
Pass the result to `matrixplot(D; legend=spec)` or get a view with
`key = matrixlegend(position, p, spec; cellsize=32, vertical=false)`.
Set arrangement and `labelmode` on the view, separate from this specification.
Use `Makie.update!(key; spec=new_spec)` to replace the samples while keeping
the layout. Single-channel `preset` and `nsamples` belong to [`matrixlegend`](@ref).
"""
struct GlyphLegend
    source::Union{Symbol,Nothing}
    mode::Symbol
    items::Vector
    fixed::NamedTuple
    index::Symbol
    labels::Vector{String}
    title::String
    group
    function GlyphLegend(source=nothing; values=nothing, fixed=(;), cells=nothing, samples=nothing,
                         index=:display, labels=nothing, title="", group=nothing)
        isnothing(group) || !isnothing(values) || throw(ArgumentError("group is for value samples"))
        count(!isnothing, (values, cells, samples)) == 1 ||
            throw(ArgumentError("choose exactly one of values, cells and samples"))
        mode = !isnothing(values) ? :values : !isnothing(cells) ? :cells : :samples
        if mode === :values
            source isa Symbol && fixed isa NamedTuple && !haskey(fixed, source) ||
                throw(ArgumentError("values needs a named source distinct from fixed fields"))
        elseif !isnothing(source) || !isempty(fixed)
            throw(ArgumentError("source and fixed are only valid with values"))
        end
        index === :display || (mode === :cells && index === :original) ||
            throw(ArgumentError("index must be :display or :original for cells"))
        items = collect(something(values, cells, samples))
        items isa Vector || throw(ArgumentError("expected a list of legend items"))
        mode === :cells && !all(x -> x isa Tuple{Integer,Integer}, items) &&
            throw(ArgumentError("cells must contain index pairs"))
        mode === :samples && !all(x -> x isa NamedTuple, items) &&
            throw(ArgumentError("samples must contain named tuples"))
        names = isnothing(labels) ? (mode === :samples ? eachindex(items) : items) : labels
        length(names) == length(items) || throw(ArgumentError("one label is required per legend item"))
        new(source, mode, items, fixed, index, string.(collect(names)), title, group)
    end
end

# Raw values supply matrix fields only. No synthetic row or column is assumed.
struct SampleData
    fields::NamedTuple
end
struct SampleContext
    data::SampleData
    group
end
function group_key(by, c::SampleContext)
    key = getfield(c,:group)
    isnothing(key) && throw(ArgumentError("specify group or use real cells for grouped values"))
    return key
end
absent_field(k) = throw(ArgumentError("missing $k in legend input, supply fixed, cells or samples"))
function Base.getproperty(c::SampleContext, k::Symbol)
    k === :data && return getfield(c, :data)
    k === :value && return c.data.value
    return absent_field(k)
end
function Base.getproperty(d::SampleData, k::Symbol)
    fields = getfield(d, :fields)
    return haskey(fields, k) ? fields[k] : absent_field(k)
end
Base.getindex(d::SampleData, k::Symbol) = getproperty(d, k)
Base.propertynames(d::SampleData) = keys(getfield(d, :fields))

function legend_channels(p, spec::GlyphLegend)
    glyph, rules = p.glyph[], p.rules[]
    columns = p.binding[].data
    if spec.mode === :values
        haskey(columns, spec.source) || throw(ArgumentError("unknown legend source: $(spec.source)"))
    end
    return map(spec.items, spec.labels) do item, label
        if spec.mode === :samples
            check_channels(glyph, item)
            return (; channels=item, label)
        end
        c = if spec.mode === :cells
            L = p.geometry[]
            r, col = display_indices(L, item..., spec.index)
            CellContext(columns, p.metadata[].values, L, r, col)
        else
            SampleContext(SampleData((; spec.fixed..., spec.source => item)),spec.group)
        end
        return (; channels=explicit_channels(glyph, rules, c), label)
    end
end

function bin_labels(name, bins)
    t = bins.thresholds
    isempty(t) && return [string(name)]
    return ["$name < $(first(t))"; ["$(t[i-1]) ≤ $name < $(t[i])" for i in 2:length(t)];
            "$name ≥ $(last(t))"]
end

function legend_channels(p, spec::NamedTuple; refresh=false)
    rules = p.rules[]
    rule = rules isa NamedTuple ? get(rules, spec.channel, nothing) : spec.channel === :encode ? rules : nothing
    if !(rule isa PreparedChannel)
        refresh && return NamedTuple[]
        throw(ArgumentError("expected a mapped channel: $(spec.channel)"))
    end
    name, scale = rule.source.name, rule.prepared
    if !isnothing(spec.source) && spec.source !== name
        refresh && return NamedTuple[]
        throw(ArgumentError("channel is not mapped from $(spec.source)"))
    end
    if refresh && (continuous(rule) ? spec.preset === :swatches :
                   spec.preset === :size_range || !isnothing(spec.nsamples))
        return NamedTuple[]
    end
    if continuous(rule)
        ticks = tick_values(rule,nothing,spec.group,spec.values,spec.labels;
                            glyph=true, nsamples=spec.nsamples, preset=spec.preset, refresh)
        isnothing(ticks) && return NamedTuple[]
        return [(; channels=(; spec.channel => x), label) for (x,label) in zip(ticks...)]
    end
    isnothing(spec.nsamples) || throw(ArgumentError("nsamples requires a continuous channel"))
    variable = rule.source.transform === abs ? "|$name|" : name
    labels = scale isa Levels ? string.(scale.levels) : bin_labels(variable, scale)
    if !isnothing(spec.labels)
        if length(spec.labels) != length(labels)
            refresh && return NamedTuple[]
            throw(ArgumentError("one label is required per category"))
        end
        labels = string.(spec.labels)
    end
    return map(collect(scale.values), collect(labels)) do v, label
        channels = rules isa NamedTuple ? (; spec.channel => v) : whole_channels(p.glyph[], rules, v)
        return (; channels, label)
    end
end

mutable struct GlyphLegendView
    axis::Makie.Axis
    plot::MatrixPlot
    spec::Union{NamedTuple,GlyphLegend}
    cellsize::Float64
    layout::Union{Function,Nothing}
    size::Union{Tuple{Float64,Float64},Nothing}
    arrangement::NamedTuple
    inputs::Vector
    entries::Vector
end

legend_alive(view::GlyphLegendView) = !isnothing(view.axis.parent)
Base.delete!(view::GlyphLegendView) = delete!(view.axis)

function check_legend_cells(ctx, dims)
    for p in keys(ctx.layers)
        haskey(p, :matrix_legends) || continue
        for ref in p.matrix_legends[]
            view = ref.value
            view isa GlyphLegendView && legend_alive(view) || continue
            spec = view.spec
            spec isa GlyphLegend && spec.mode === :cells || continue
            for (r, c) in spec.items
                checkbounds(CartesianIndices(dims), r, c)
            end
        end
    end
end

function legend_entries(p, spec, inputs, side)
    side isa Real && 0 < Float64(side) < Inf || throw(ArgumentError("cellsize must be finite and positive"))
    style = spec isa NamedTuple ? merge(p.glyph_style[], spec.style) : p.glyph_style[]
    entries = NamedTuple[]
    for (channels, label) in inputs
        params = cell_parameters(channels, style, p.substitute[], p.glyph[])
        isnothing(params) && continue
        pen = legend_pen(side, side; pathmode=p.pathmode[])
        if p.glyph[] isa Tile
            Makie.scatter!(pen, 0, 0; marker=Makie.Rect, markersize=side, color=params.color)
        else
            try
                draw!(pen, p.glyph[], params)
            catch err
                err isa UndefKeywordError && isempty(channels) || rethrow()
                throw(ArgumentError("missing $(err.var) for legend glyph, provide samples, cells or raw values"))
            end
        end
        commands = map(pen.batches) do b
            fill = (p.marker_colorrange[], p.fill_map[], p.fill_low[], p.fill_high[])
            return (b, render_batch(b, Makie.Circle, nothing, nothing, fill, p.stroke_palette[]))
        end
        push!(entries, (; label, params, commands))
    end
    return entries
end

function check_legend_size(layout, size)
    isnothing(layout) && isnothing(size) && return
    layout isa Function && size isa Tuple{Real,Real} && all(x -> 0 < Float64(x) < Inf, size) ||
        throw(ArgumentError("custom legends need a layout function and a finite positive size=(width,height)"))
end

function place_entry!(ax, entry, x, y)
    all(v -> v isa Real && isfinite(Float64(v)), (x,y)) ||
        throw(ArgumentError("legend coordinates must be finite"))
    offset = Makie.Point2d(x, y)
    for (b, attrs) in entry.commands
        data = batch_data(b, b.positions .+ Ref(offset))
        batch_plot(b.kind)(ax, data; attrs..., inspectable=false)
    end
    return nothing
end

function bubble_span(entry)
    batch, _ = only(entry.commands)
    return only(batch.bounds).widths[1]
end

function arrange_entries!(view)
    ax, side, entries = view.axis, view.cellsize, view.entries
    (; vertical, labelmode, labelposition, gap, labelgap) = view.arrangement
    n = length(entries)
    visible = label_indices(labelmode, n)
    ends = isnothing(labelposition) && labelmode === :ends && n > 1
    pos = something(labelposition, vertical ? :right : :bottom)
    inline = ends || vertical == (pos in (:top,:bottom))
    names = String[entries[i].label for i in visible]
    # A fixed legend must not determine a row or column shared with the matrix.
    main = Makie.GridLayoutBase.gridcontent(view.plot.context[].axis)
    key = Makie.GridLayoutBase.gridcontent(ax)
    shared = !isnothing(main) && !isnothing(key) && main.parent === key.parent
    ax.tellheight = !shared || key.span.rows != main.span.rows
    ax.tellwidth = !shared || key.span.cols != main.span.cols
    ax.xticks = ax.yticks = (Float64[], String[])
    ax.xticklabelsvisible = !inline && !vertical && !isempty(names)
    ax.yticklabelsvisible = !inline && vertical && !isempty(names)
    ax.xticklabelpad = ax.yticklabelpad = labelgap
    ticks = vertical ? ax.yticks : ax.xticks
    # Measure the actual text plot, including font fallback and line breaks.
    if isempty(names)
        boxes = ()
    elseif inline
        text = Makie.text!(ax, fill(Makie.Point2d(0), length(names)); text=names, align=(:center,:center),
                           fontsize=ax.yticklabelsize[], font=ax.yticklabelfont[], inspectable=false)
        boxes = Makie.fast_string_boundingboxes(text)
    else
        vertical ? (ax.yaxisposition = pos) : (ax.xaxisposition = pos)
        Makie.limits!(ax, 0,n+1, 0,n+1)
        ticks[] = (collect(visible), names)
        axis = vertical ? ax.yaxis : ax.xaxis
        boxes = Makie.fast_string_boundingboxes(axis.elements[:ticklabels])
    end

    along = vertical ? 2 : 1
    across = 3 - along
    compact = view.spec isa NamedTuple && view.spec.preset === :size_range
    spans = compact ? bubble_span.(entries) : fill(side,n)
    breadth = max(side, maximum(spans))
    offsets = spans ./ 2
    labelcenters = Float64[]
    for (i,box) in zip(visible,boxes)
        if isempty(entries[i].label)
            inline && push!(labelcenters, offsets[i])
            continue
        end
        len = ceil(box.widths[along])
        if inline
            breadth = max(breadth, ceil(box.widths[across]))
            before = ends ? i == 1 : pos in (:top,:left)
            push!(labelcenters, (before ? 0 : spans[i]+labelgap) + len/2)
            before && (offsets[i] += len + labelgap)
            spans[i] += len + labelgap
        else
            # Leave a small reading space when two long labels fill adjacent cells.
            spans[i] = max(spans[i],len+4)
            offsets[i] = spans[i]/2
        end
    end
    starts = cumsum([0.0; spans[1:end-1] .+ gap])
    extent = max(1, last(starts) + last(spans))
    w, h = vertical ? (breadth,extent) : (extent,breadth)
    ax.width, ax.height = w, h
    Makie.limits!(ax, 0,w, 0,h)
    point(t) = vertical ? Makie.Point2d(w/2,h-t) : Makie.Point2d(t,h/2)
    centers = starts .+ offsets
    if !isempty(names)
        if inline
            text[1] = point.(starts[visible] .+ labelcenters)
        else
            ticks[] = vertical ? (reverse(h .- centers[visible]), reverse(names)) : (centers[visible], names)
        end
    end
    for (entry,t) in zip(entries,centers)
        place_entry!(ax, entry, point(t)...)
    end
    return view
end

function render_legend!(view)
    ax, entries = view.axis, view.entries
    foreach(disconnect_children!, ax.scene.plots)
    empty!(ax)
    isempty(entries) && return Makie.hide!(ax)
    Makie.unhide!(ax)
    ax.title = view.spec.title
    place!(entry, x, y) = place_entry!(ax, entry, x, y)
    if !isnothing(view.layout)
        w, h = view.size
        ax.width, ax.height = w, h
        Makie.limits!(ax, -w/2, w/2, -h/2, h/2)
        return view.layout(ax, entries, place!)
    end
    return arrange_entries!(view)
end

function Makie.update!(view::GlyphLegendView; spec=view.spec, cellsize=view.cellsize, size=view.size,
                       nsamples=nothing, labels=nothing, kwargs...)
    legend_alive(view) || throw(ArgumentError("legend has been deleted"))
    check_legend_size(view.layout, size)
    options = legend_options(view.layout; view.arrangement..., kwargs...)
    if !isnothing(nsamples)
        spec isa NamedTuple || throw(ArgumentError("nsamples requires a continuous channel"))
        spec = merge(spec, (; nsamples))
    end
    p = view.plot
    reuse = spec === view.spec && !isempty(view.inputs)
    if !isnothing(labels)
        names = string.(collect(labels))
        if spec isa NamedTuple
            spec = merge(spec, (labels=names,))
        else
            spec = GlyphLegend(spec.source; spec.mode => spec.items, spec.fixed, spec.index,
                               spec.group, spec.title, labels=names)
        end
    end
    inputs = if isnothing(labels) && spec === view.spec
        view.inputs
    elseif !isnothing(labels) && reuse
        length(names) == length(view.inputs) || throw(ArgumentError("one label is required per legend item"))
        [(; input.channels, label) for (input,label) in zip(view.inputs,names)]
    else
        legend_channels(p, spec)
    end
    entries = legend_entries(p, spec, inputs, cellsize)
    view.spec, view.cellsize, view.inputs, view.entries = spec, cellsize, inputs, entries
    view.size = size
    view.arrangement = options
    render_legend!(view)
    return view
end

function glyph_legend(position, p, spec, cellsize, layout, size; kwargs...)
    matrix_context(p)
    check_legend_size(layout, size)
    options = legend_options(layout; kwargs...)
    inputs = legend_channels(p, spec)
    entries = legend_entries(p, spec, inputs, cellsize)
    ax = Makie.Axis(position; yaxisposition=:right, ygridvisible=false, yticksvisible=false, tellheight=false,
                    titlesize=15, titlealign=isnothing(layout) ? :left : :center, yticklabelsize=14, xticklabelsize=14)
    Makie.hidexdecorations!(ax)
    isnothing(layout) || Makie.hideydecorations!(ax)
    Makie.hidespines!(ax)
    view = GlyphLegendView(ax, p, spec, cellsize, layout, size, options, inputs, entries)
    try
        render_legend!(view)
        # A coordinated data/metadata publication can notify several observables.
        state() = (p.binding[], p.geometry[], p.metadata[], p.rules[])
        previous = Ref{Any}(state())
        nodes = (p.binding, p.geometry, p.metadata, p.rules, p.glyph_style, p.substitute, p.pathmode,
                 p.marker_colorrange, p.fill_map, p.fill_low, p.fill_high, p.stroke_palette)
        on_legend_update(ax.blockscene, p, nodes) do
            current = state()
            if previous[] !== current
                previous[] = current
                view.inputs = view.spec isa NamedTuple ? legend_channels(p, view.spec; refresh=true) :
                              legend_channels(p, view.spec)
            end
            Makie.update!(view)
        end
    catch
        delete!(ax)
        rethrow()
    end
    return register_legend!(p, view)
end

function matrixlegend(position, p::MatrixPlot, spec::GlyphLegend; cellsize=32, layout=nothing, size=nothing, kwargs...)
    return glyph_legend(position, p, spec, cellsize, layout, size; kwargs...)
end

function matrixlegend(position, p::MatrixPlot, field::Symbol; values=nothing, fixed=(;),
                      group=nothing, labels=nothing, title="", cellsize=32, layout=nothing, size=nothing, kwargs...)
    spec = GlyphLegend(field; values, fixed, group, labels, title)
    return glyph_legend(position, p, spec, cellsize, layout, size; kwargs...)
end
