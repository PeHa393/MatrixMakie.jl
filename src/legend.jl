function install_matrix_ticks!(p, axis)
    ctx = matrix_context(p)
    for (key, dim, names) in ((:xticks, :x, :colnames), (:yticks, :y, :rownames))
        haskey(axis, key) && continue
        field = getproperty(ctx.axis, key)
        field[] === Makie.automatic || continue
        previous = Ref{Any}(field[])
        map!(ctx.graph, [:geometry, :metadata], key) do layout, meta
            side = getproperty(layout, dim)
            indices = dim === :y ? reverse(side.perm) : side.perm
            centers = dim === :y ? reverse(side.centers) : copy(side.centers)
            return (centers, [string(meta.values[names][i]) for i in indices])
        end
        ticks = Makie.ComputePipeline.get_observable!(ctx.graph[key]; use_deepcopy=false)
        Makie.on(ticks; update=true) do value
            # A later manual Axis assignment relinquishes management of this side.
            field[] === previous[] || return
            field[] = previous[] = value
        end
    end
end

function release_decorations!(p, ctx)
    if haskey(p, :matrix_legends)
        for ref in p.matrix_legends[]
            cb = ref.value
            legend_alive(cb) && delete!(cb)
        end
        delete!(p.attributes, :matrix_legends)
    end
    length(ctx.layers) == 1 || return
    release_grid!(ctx)
    for key in (:xticks, :yticks)
        haskey(ctx.graph, key) || continue
        field = getproperty(ctx.axis, key)
        field[] === ctx.graph[key][] && (field[] = Makie.automatic)
        delete!(ctx.graph, key)
    end
end

legend_alive(cb) = !isnothing(cb) && !isnothing(cb.parent)

function register_legend!(p, item)
    haskey(p, :matrix_legends) || Makie.add_input!(p.attributes, :matrix_legends, WeakRef[])
    refs = p.matrix_legends[]
    filter!(r -> legend_alive(r.value), refs)
    push!(refs, WeakRef(item))
    return item
end

# Relayout can change pixel_scale. Finish the graph's notification loop before drawing a legend.
function on_legend_update(f, scene, p, nodes)
    pending = Ref(false)
    inputs = map(n -> Makie.ComputePipeline.get_observable!(n; use_deepcopy=false), nodes)
    Makie.onany(scene, inputs...) do _...
        pending[] = true
    end
    Makie.on(scene, p.attributes.onchange; priority=-1) do _
        pending[] || return
        pending[] = false
        f()
    end
end

legend_rule(rules, key) = rules isa NamedTuple ? get(rules, key, nothing) : nothing

function group_label(rule, group)
    continuous(rule) && rule.prepared isa GroupedScale || return ""
    by = rule.prepared.scale.by
    label = by isa Function ? "group" : string(by)
    return isnothing(group) ? "Within $label" : "$label $group"
end

function check_sampling(values, nsamples)
    isnothing(nsamples) && return
    isnothing(values) || throw(ArgumentError("choose either values or nsamples"))
    nsamples isa Integer && nsamples >= 2 || throw(ArgumentError("nsamples must be an integer ≥ 2"))
end

function label_indices(mode, n)
    mode === :all && return 1:n
    mode === :none && return 1:0
    mode === :ends && return 1:max(1,n-1):n
    mode isa Integer && !(mode isa Bool) && mode > 0 && return 1:mode:n
    throw(ArgumentError("labelmode must be :all, :ends, :none or a positive integer"))
end

function legend_options(layout::Function; kwargs...)
    isempty(kwargs) || throw(ArgumentError("a custom layout controls its own labels and arrangement"))
    return (;)
end

function legend_options(::Nothing; vertical=true, labelmode=:all, labelposition=nothing,
                        gap=0, labelgap=4, kwargs...)
    isempty(kwargs) || throw(ArgumentError("unsupported legend options: $(keys(kwargs))"))
    vertical isa Bool || throw(ArgumentError("vertical must be a Bool"))
    label_indices(labelmode, 0)
    isnothing(labelposition) || (labelposition isa Symbol && labelposition in (:left,:right,:top,:bottom)) ||
        throw(ArgumentError("invalid labelposition"))
    for d in (gap, labelgap)
        d isa Real && !(d isa Bool) && 0 <= Float64(d) < Inf ||
            throw(ArgumentError("gap and labelgap must be finite and nonnegative"))
    end
    return (; vertical, labelmode, labelposition, gap, labelgap)
end

function tick_values(rule, limits, group, values, labels; glyph=false, nsamples=nothing,
                     preset=nothing, refresh=false)
    check_sampling(values, nsamples)
    if !isnothing(values) && !isnothing(labels) && length(values) != length(labels)
        throw(ArgumentError("one label is required per tick"))
    end
    p = continuous(rule) ? rule.prepared : identity
    if p isa GroupedScale
        if isnothing(group)
            isnothing(values) || throw(ArgumentError("specify group or use real cells for grouped values"))
            any(s -> !isnothing(domain(s)), Base.values(p.groups)) || return nothing
            lo,hi = outputrange(p)
            n = something(nsamples, preset === :size_range ? 4 : 3)
            percent(t) = string(isinteger(t) ? Int(t) : round(t; sigdigits=5), "%")
            names = isnothing(labels) ? percent.(range(0,100; length=n)) : string.(collect(labels))
            if length(names) != n
                refresh && return nothing
                throw(ArgumentError("one label is required per tick"))
            end
            return (collect(range(lo,hi; length=n)), names)
        end
        p = get(p.groups, group, nothing)
        isnothing(p) && return nothing
    end
    if p !== identity && !rule.observed
        return nothing
    end
    bounds = applicable(domain,p) ? domain(p) : nothing
    p isa PreparedScale && isnothing(bounds) && return nothing
    if !isnothing(values)
        if p !== identity && isnothing(rule.source.name)
            throw(ArgumentError("context sources require real cells or final samples"))
        end
        xs = p === identity ? collect(values) : rule.source.(values)
    elseif isnothing(nsamples) && applicable(get_ticks,p)
        xs = collect(get_ticks(p))
    else
        if !isnothing(nsamples) && p !== identity &&
           (isnothing(bounds) || length(bounds) != 2 || !all(x -> x isa Real && isfinite(x), bounds))
            throw(ArgumentError("nsamples requires a finite numeric domain, supply values instead"))
        end
        if isnothing(bounds)
            glyph && throw(ArgumentError("supply values or explicit glyph samples"))
            bounds, p = limits, identity
        end
        a,b = bounds
        count = glyph ? (preset === :size_range ? 4 : 3) : (a < 0 && b == -a ? 5 : 6)
        n = something(nsamples, count)
        xs = a == b ? [a] : collect(range(a,b; length=n))
        if isnothing(nsamples) && preset === :signed && a < 0 < b
            xs = [a,zero(a),b]
        end
        isnothing(nsamples) && p isa PreparedScale && (xs = scale_ticks(p, xs))
    end
    isempty(xs) && return nothing
    if isnothing(labels)
        labels = if !isnothing(values)
            string.(values)
        elseif applicable(get_ticklabels,p,xs)
            get_ticklabels(p,xs)
        else
            Makie.get_ticklabels(Makie.automatic,xs)
        end
    end
    if length(labels) != length(xs)
        refresh && return nothing
        throw(ArgumentError("one label is required per tick"))
    end
    return (p.(xs),string.(collect(labels)))
end

function legend_ticks(rule, limits, group, values, labels, nsamples, labelmode; refresh=false)
    ticks = tick_values(rule, limits, group, values, labels; nsamples, refresh)
    isnothing(ticks) && return nothing
    pos, names = ticks
    order = filter(i -> !invalid(pos[i]), sortperm(pos))
    isempty(order) && return nothing
    visible = label_indices(labelmode, length(order))
    return (pos[order], [i in visible ? names[k] : "" for (i,k) in enumerate(order)])
end

function colorbar_endpoints!(cb, gap)
    scene = cb.blockscene
    layout = cb.layoutobservables
    names = Makie.Observable(["",""])
    Makie.onany(scene, cb.ticks, cb.limits, scene.visible; update=true) do ticks, limits, shown
        outside = shown && ticks isa Tuple && length(ticks[1]) > 1 &&
                  first(ticks[1]) ≈ first(limits) && last(ticks[1]) ≈ last(limits)
        cb.ticklabelsvisible[] = shown && !outside
        names[] = outside ? ticks[2][[1,end]] : ["",""]
    end
    positions = Makie.lift(scene, layout.computedbbox, cb.vertical; ignore_equal_values=true) do rect, vertical
        lo, hi = minimum(rect), maximum(rect)
        x, y = (lo + hi) / 2
        vertical ? Makie.Point2f[(x,lo[2]-gap),(x,hi[2]+gap)] :
                   Makie.Point2f[(lo[1]-gap,y),(hi[1]+gap,y)]
    end
    align = Makie.lift(scene, cb.vertical) do vertical
        vertical ? [(:center,:top),(:center,:bottom)] : [(:right,:center),(:left,:center)]
    end
    text = Makie.text!(scene, positions; text=names, align, markerspace=:data,
                       fontsize=cb.ticklabelsize, font=cb.ticklabelfont, color=cb.ticklabelcolor,
                       inspectable=false)
    # Keep the native axis margin and add only the two measured end labels.
    Makie.onany(scene, cb.axis.protrusion, cb.vertical, cb.flipaxis, cb.size,
                names, cb.ticklabelsize, cb.ticklabelfont; update=true) do pad, vertical, flip, size, labels, _...
        boxes = Makie.fast_string_boundingboxes(text)
        extent(i, d) = isempty(labels[i]) ? 0 : ceil(boxes[i].widths[d])
        along = vertical ? 2 : 1
        extra = max(0, (max(extent(1,3-along),extent(2,3-along)) - size)/2)
        axis = flip ? (extra,max(extra,pad)) : (max(extra,pad),extra)
        margins = ntuple(i -> isempty(labels[i]) ? 0 : extent(i,along) + gap, 2)
        sides = vertical ? (axis..., margins...) : (margins..., axis...)
        desired = Makie.GridLayoutBase.RectSides{Float32}(sides...)
        layout.protrusions[] == desired || (layout.protrusions[] = desired)
    end
end

legend_channel(::Bubble, ::Val{:size_range}) = :size
legend_channel(::Tile, ::Val{:swatches}) = :color
legend_channel(::Marker, ::Val{:shapes}) = :marker
legend_channel(::NumberGlyph, ::Val{:grades}) = :text
legend_channel(::Sector, ::Val{:fractions}) = :fraction
legend_channel(::Union{Bar,Lollipop}, ::Val{:signed}) = :height
legend_channel(::Dial, ::Val{:angles}) = :angle
legend_channel(glyph, ::Val{preset}) where preset =
    throw(ArgumentError("preset $preset is not available for $(typeof(glyph))"))

function legend_preset(p, preset, channel; vertical=false, labelmode=preset === :size_range ? :ends : :all,
                       gap=preset === :size_range ? 5 : 0, labelposition=nothing, labelgap=4, kwargs...)
    preset isa Symbol || throw(ArgumentError("expected a legend preset name"))
    glyph = p.glyph[]
    key = legend_channel(glyph, Val(preset))
    isnothing(channel) || channel === key || throw(ArgumentError("preset $preset requires channel=$key"))
    rule = legend_rule(p.rules[], key)
    rule isa PreparedChannel ||
        throw(ArgumentError("preset $preset requires a mapped $key channel, or use cells or samples"))
    bubble = preset === :size_range
    bubble && !continuous(rule) && throw(ArgumentError(":size_range requires continuous size"))
    if preset === :swatches && continuous(rule)
        throw(ArgumentError("preset $preset requires Levels or Bins"))
    end
    style = bubble ? (color=:black,strokewidth=0) : (;)
    for (name, v) in kwargs
        name === :markersize && glyph isa Marker && (name = :size)
        name !== key && haskey(defaults(glyph),name) ||
            throw(ArgumentError("preset $preset does not accept $name"))
        style = merge(style, (;name=>v))
    end
    options = (; vertical, labelposition, labelgap, gap, labelmode)
    return key, style, options
end

"""
    matrixlegend(position, p; channel, source, group, preset, values, nsamples,
                 labels, labelmode, vertical, labelposition, gap, labelgap, title="", cellsize=32)
    matrixlegend(position, p, field::Symbol; values, fixed=(;), ...)
    matrixlegend(position, p, spec::GlyphLegend; ...)

Explain one layer at a grid position. Continuous numeric `color` (the usual
default) and `strokecolor` return a Makie `Colorbar`. A color without a
numeric range can return `nothing`. A glyph key returns a view. Select a
mapped `channel` and optionally check its `source`. A positional field
replays the full encoding. See [`GlyphLegend`](@ref) for complete samples.

- `values` supplies raw observations before the source transform. Alternatively,
  `nsamples=n` (integer ≥ 2) spaces values evenly across the prepared continuous
  input domain, including its endpoints. A constant domain gives one value.
  With neither option, ordinary scales use three glyphs or six color ticks
  (five on a symmetric range). Log and custom scales can recommend ticks.
  Grouped scales show relative percentages unless you select a `group`.
  `Levels` and `Bins` enumerate their categories or intervals.
- Supply one `labels` string per input. After skipping invalid glyphs or
  sorting ticks by position, `labelmode` shows `:all` (default), `:ends`,
  `:none` or indices `1, 1+k, …` for a positive integer `k`. All samples remain.
- Ordinary glyphs form a column with labels on the right. Use `vertical=false`
  for a row with labels below. Set `labelposition` to `:left`, `:right`, `:top`
  or `:bottom`. Colorbars accept only left/right when vertical and top/bottom
  when horizontal. With no side, `:ends` puts two labels beyond the ends when
  the samples span the key. Interior color ticks keep their positions.
  Glyph gaps default to `gap=0` between items and `labelgap=4` before text
  in logical pixels. Use finite nonnegative gaps.

Presets select a channel and default to a row. Use `:size_range` for continuous
Bubble size (normally four black circles without strokes, `gap=5`, `:ends`),
`:swatches` for discrete Tile colors, `:shapes` for Marker, `:grades` for
NumberGlyph, `:fractions` for Sector, `:signed` for Bar or Lollipop, and
`:angles` for Dial. Override other glyph parameters on the key, e.g.
`markersize` for Marker. A preset excludes complete samples and custom layouts.

Use `layout=f` or a do block with `size=(width, height)` to draw a glyph key
with `f(ax, items, place!)`. Call `place!(item, x, y)` relative to the center
and draw `item.label` yourself. Omit automatic arrangement and label options.

Use `Makie.update!(key; labels, cellsize, ...)` to change a glyph view.
Automatic layouts also accept arrangement options. Only continuous channel
keys without fixed values accept a new `nsamples`. Recreate a colorbar to
change its sampling policy. Both kinds follow the layer. `delete!(key)`
removes one legend and deleting the layer removes all of its legends.
"""
function matrixlegend(position, p::MatrixPlot; source=nothing,
                      channel=nothing, title="", cellsize=32, group=nothing,
                      values=nothing, labels=nothing, label=nothing,
                      cells=nothing, samples=nothing, index=nothing, fixed=nothing,
                      layout=nothing, size=nothing, nsamples=nothing, preset=nothing, kwargs...)
    matrix_context(p)
    check_sampling(values, nsamples)
    isnothing(fixed) || throw(ArgumentError("fixed requires a positional legend source"))
    isnothing(index) || !isnothing(cells) || throw(ArgumentError("index requires cells"))
    style = (;)
    if !isnothing(preset)
        all(isnothing, (layout, size, label, cells, samples)) ||
            throw(ArgumentError("presets cannot be combined with a custom layout or explicit samples"))
        channel, style, kwargs = legend_preset(p, preset, channel; kwargs...)
    end
    if !isnothing(label) || !isnothing(cells) || !isnothing(samples)
        all(isnothing, (channel, source, values, group, nsamples)) ||
            throw(ArgumentError("explicit legend samples cannot be combined with a channel or source"))
        if !isnothing(label)
            all(isnothing, (labels, cells, samples)) ||
                throw(ArgumentError("label supplies a single symbol, use labels with explicit samples"))
            samples, labels = [(;)], [label]
        end
        spec = GlyphLegend(; cells, samples, index=something(index, :display), labels, title)
        return glyph_legend(position, p, spec, cellsize, layout, size; kwargs...)
    end
    rules = p.rules[]
    key = something(channel,:color)
    rule = legend_rule(rules,key)
    if isnothing(channel) && isnothing(rule)
        if rules isa PreparedChannel && !continuous(rules)
            channel = :encode
        elseif rules isa NamedTuple
            choices = [k for (k, r) in pairs(rules) if r isa PreparedChannel && !continuous(r) &&
                       (isnothing(source) || source === r.source.name)]
            length(choices) == 1 && (channel = only(choices))
        end
    end
    automatic_title = isempty(title)
    automatic_title && (title = group_label(rule,group))
    if (!isnothing(channel) && !(channel in (:color,:strokecolor))) ||
       (rule isa PreparedChannel && !continuous(rule))
        spec = (; channel=something(channel, :color), source, title, group, values, labels, nsamples, preset, style)
        return glyph_legend(position, p, spec, cellsize, layout, size; kwargs...)
    end
    isnothing(layout) && isnothing(size) || throw(ArgumentError("a colorbar has no glyph layout"))
    (; vertical, labelmode, labelposition, labelgap) = legend_options(layout; kwargs...)
    sides = vertical ? (:left,:right) : (:bottom,:top)
    isnothing(labelposition) || labelposition in sides ||
        throw(ArgumentError("colorbar labelposition must be one of $sides"))
    if !isnothing(source)
        source isa Symbol && haskey(p.binding[].data, source) ||
            throw(ArgumentError("unknown legend source: $source"))
        if rule isa PreparedChannel && source !== rule.source.name
            throw(ArgumentError("$key is not mapped from $source"))
        end
    end
    nodes = key === :color ? (p.marker_colorrange,p.fill_map,p.fill_low,p.fill_high) : (p.stroke_palette,)
    palette() = key === :color ? map(n -> n[],nodes) : p.stroke_palette[]
    limits,cmap,low,high = palette()
    limits === Makie.automatic && return nothing
    if !continuous(rule)
        key === :strokecolor && !haskey(p,:batches) && return nothing
        colors = key === :color ? p.encoded[].colors :
                 [x for b in p.batches[] for x in (b.stroke_palette ? b.colors : b.strokes)]
        !isempty(colors) && !any(x -> x isa Real, colors) && return nothing
    end
    ticks = legend_ticks(rule, limits, group, values, labels, nsamples, labelmode)
    options = isnothing(labelposition) ? (;) : (flipaxis=labelposition === last(sides),)
    haskey(kwargs,:labelgap) && (options = merge(options, (ticklabelpad=labelgap,)))
    cb = Makie.Colorbar(position; limits, vertical, ticks=something(ticks, Makie.automatic),
                        colormap=cmap, lowclip=low, highclip=high, label=title,
                        ticklabelsvisible=labelmode !== :none, options...)
    isnothing(ticks) && Makie.hide!(cb)
    if labelmode === :ends && isnothing(labelposition)
        try
            colorbar_endpoints!(cb, labelgap)
        catch
            delete!(cb)
            rethrow()
        end
    end
    on_legend_update(cb.blockscene, p, (p.rules,nodes...)) do
        range,cmap,low,high = palette()
        cb.colormap[] == cmap || (cb.colormap[] = cmap)
        cb.lowclip[] == low || (cb.lowclip[] = low)
        cb.highclip[] == high || (cb.highclip[] = high)
        current = legend_rule(p.rules[],key)
        if range === Makie.automatic || (!isnothing(source) && current isa PreparedChannel &&
                                       current.source.name !== source)
            return Makie.hide!(cb)
        end
        if automatic_title && current isa PreparedChannel && group_label(current,group) != title
            title = group_label(current,group)
            cb.label[] = title
        end
        result = legend_ticks(current,range,group,values,labels,nsamples,labelmode; refresh=true)
        isnothing(result) && return Makie.hide!(cb)
        cb.limits[] == range || (cb.limits[] = range)
        cb.ticks[] == result || (cb.ticks[] = result)
        Makie.unhide!(cb)
    end
    return register_legend!(p, cb)
end

function matrixlegend(pos, p::MatrixPlot, ::typeof(Makie.automatic); layout=nothing, size=nothing,
                      cellsize=32, nsamples=nothing, kwargs...)
    legend_options(nothing; kwargs...)
    return matrixlegend(pos, p; layout, size, cellsize, nsamples, kwargs...)
end

function matrixlegend(layout::Function, pos, p::MatrixPlot, args...; kwargs...)
    haskey(kwargs, :layout) && throw(ArgumentError("choose either layout or a do block"))
    return matrixlegend(pos, p, args...; layout, kwargs...)
end

const LegendPosition = Union{Makie.GridPosition,Makie.GridSubposition}

function layer_legend!(p, pos::LegendPosition)
    label = haskey(p, :label) ? p.label[] : nothing
    return matrixlegend(pos, p; label)
end

layer_legend!(p, opts::NamedTuple) = layer_legend!(p; opts...)

function layer_legend!(p; position, spec=nothing, source=nothing, kwargs...)
    if !isnothing(spec)
        isnothing(source) && (spec isa GlyphLegend || spec === Makie.automatic) ||
            throw(ArgumentError("expected GlyphLegend or Makie.automatic without a source"))
        return matrixlegend(position, p, spec; kwargs...)
    end
    if !isnothing(source) && haskey(kwargs, :values) && !haskey(kwargs, :channel) && !haskey(kwargs, :preset)
        source isa Symbol || throw(ArgumentError("expected a named legend source"))
        return matrixlegend(position, p, source; kwargs...)
    end
    return matrixlegend(position, p; source, kwargs...)
end
