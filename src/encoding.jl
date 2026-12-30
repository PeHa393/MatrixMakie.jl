const CellColor = Union{Float64,Makie.RGBAf}
color_value(x::Real) = Float64(x)
color_value(x) = Makie.RGBAf(Makie.to_color(x))

channel(f::Function, c) = f(c)
channel(x, c) = x

# Makie wraps named recipe attributes and their fields in Attributes and Observables.
function fields_of(attrs)
    attrs isa Union{NamedTuple,Makie.Attributes} || throw(ArgumentError("expected a NamedTuple"))
    return (; (k => Makie.to_value(attrs[k]) for k in keys(attrs))...)
end

defaults(::Bubble) = (size=0.8, color=:steelblue, strokecolor=:black, strokewidth=0)
defaults(m::Marker) = (; defaults(Bubble())..., marker=m.shape, rotation=0)
defaults(::NumberGlyph) = (text="", fontsize=14, align=(:center, :center), color=:black)
defaults(::Tile) = (color=:steelblue,)
defaults(::Sector) = (fraction=1.0, radius=0.4, startangle=π/2, clockwise=true,
                      color=:steelblue, strokecolor=Makie.automatic, strokewidth=1)
defaults(::Bar) = (direction=:y, height=0.4, width=0.6, color=:steelblue,
                   strokecolor=:black, strokewidth=0, baselinecolor=:gray45,
                   baselinewidth=1, baselinelength=0.86, baselinestyle=:solid)
defaults(::Lollipop) = (direction=:y, height=0.4, dotsize=0.14, marker=Makie.Circle,
                        color=:steelblue, linecolor=Makie.automatic, linewidth=2,
                        strokecolor=:black, strokewidth=0, baselinecolor=:gray45,
                        baselinewidth=1, baselinelength=0.43, baselinestyle=:dash)
defaults(::Dial) = (angle=π/2, radius=0.4, startangle=0, endangle=π, arccolor=:gray65,
                    arcwidth=1.5, needleratio=0.85, color=:steelblue4, linewidth=2.5, dotsize=0.09)
defaults(glyph) = (;)

function check_channels(glyph, channels)
    glyph isa BuiltinGlyph || return
    for key in keys(channels)
        haskey(defaults(glyph), key) || throw(ArgumentError("$(typeof(glyph)) does not accept $key"))
    end
end

function glyph_defaults(glyph, shared, style)
    local_style = fields_of(get(fields_of(style), :glyph, (;)))
    check_channels(glyph, local_style)
    base = defaults(glyph)
    inherited = (; (k => shared[k] for k in keys(base) if haskey(shared, k))...)
    return merge(base, inherited, local_style)
end

function prepare_rules(glyph, binding, encode, previous, meta, L, shared)
    encode isa Function && return encode
    encode isa Pair && return prepare_channel(encode, binding, previous, :encode, meta, L, shared)
    rules = fields_of(encode)
    check_channels(glyph, rules)
    return map(NamedTuple{keys(rules)}(keys(rules))) do key
        rule = rules[key]
        rule isa Pair || return rule
        old = previous isa NamedTuple ? get(previous, key, nothing) : nothing
        return prepare_channel(rule, binding, old, key, meta, L, shared)
    end
end

continuous(rule) = rule isa PreparedChannel && !(rule.prepared isa Union{Levels,Bins})

function palette_field(value, key, fallback)
    value isa Union{NamedTuple,Makie.Attributes} || return value
    fields = fields_of(value)
    issubset(keys(fields), (:color,:strokecolor)) || throw(ArgumentError("unknown color channel"))
    return get(fields, key, fallback)
end

function color_limits(glyph, rules, ranges, key=:color)
    color = rules isa NamedTuple ? get(rules, key, nothing) : nothing
    limits = palette_field(ranges, key, Makie.automatic)
    if continuous(color)
        if applicable(outputrange, color.prepared)
            expected = minmax(outputrange(color.prepared)...)
            limits === Makie.automatic || limits == expected ||
                throw(ArgumentError("colorrange conflicts with $key scale output $expected"))
            limits = expected
        elseif limits === Makie.automatic
            throw(ArgumentError("$key requires colorrange for a custom scale without outputrange"))
        end
    end
    if limits === Makie.automatic
        color isa Real && !invalid(color) && throw(ArgumentError("$glyph numeric color requires colorrange"))
        return limits
    end
    limits isa Tuple{Real,Real} && all(isfinite, limits) && first(limits) < last(limits) ||
        throw(ArgumentError("color range must be finite and strictly increasing"))
    return Float64.(limits)
end

function explicit_channels(glyph, rules, c)
    rules isa NamedTuple && return map(rule -> channel(rule, c), rules)
    return whole_channels(glyph, rules, channel(rules, c))
end

function whole_channels(glyph, rules, channels)
    (isnothing(channels) || (rules isa PreparedChannel && ismissing(channels))) && return nothing
    channels isa NamedTuple || throw(ArgumentError("encode must return a NamedTuple or nothing"))
    check_channels(glyph, channels)
    return channels
end

function cell_parameters(channels, style, substitute, glyph=nothing)
    isnothing(channels) && return nothing
    composite = glyph isa Union{Sector,Bar,Lollipop,Dial}
    composite && (channels = merge(style, channels))
    colors = composite ? (:color, :strokecolor, :baselinecolor, :linecolor, :arccolor) : (:color, :strokecolor)
    for key in colors
        if haskey(channels, key) && invalid(channels[key])
            isnothing(substitute) && return nothing
            channels = merge(channels, (; key => substitute))
        end
    end
    any(invalid, channels) && return nothing
    if composite
        for key in (:baselinecolor, :linecolor, :arccolor)
            get(channels, key, nothing) isa Real && throw(ArgumentError("$key requires a concrete color"))
        end
    end
    return composite ? channels : merge(style, channels)
end

# Delay only known, bounded mappings. Arbitrary callbacks retain full evaluation.
function local_rule(rule)
    rule isa Function && return false
    rule isa PreparedChannel || return true
    src, p = rule.source, rule.prepared
    return !isnothing(src.name) && (src.transform === identity || src.transform === abs) &&
           p isa PreparedScale && p.scale.outside === :clamp &&
           (p.scale.transform === identity || (p.scale.transform === sqrt && src.transform === abs))
end

function bubble_window(L, limits, scale, mask, rules, style)
    local_mask(mask) && rules isa NamedTuple && all(local_rule,rules) || return nothing
    size = get(rules,:size,style.size)
    size isa PreparedChannel && (size = maximum(outputrange(size.prepared)))
    stroke = get(rules,:strokewidth,style.strokewidth)
    stroke isa Real && isfinite(stroke) && stroke >= 0 || return nothing
    if size isa LocalLength
        w,h,d,pixels = size.coeffs
        iszero(w) && iszero(h) && pixels >= 0 || return nothing
    elseif size isa Real
        d,pixels = size,0.0
    else
        return nothing
    end
    0 <= d <= 1 || return nothing
    all(x -> isfinite(x) && x > 0,scale) || return (1:0,1:0)
    function span(axis,k)
        # The shorter side also bounds the diameter on each axis. Allow two pixels for AA.
        inset = axis.uniform ? (1-d)*first(axis.widths)/2 : 0.0
        pad = max(0.0,(pixels/2 + stroke + 2)/scale[k] - inset)
        return visible_intervals(axis,minimum(limits)[k]-pad,maximum(limits)[k]+pad,k==2)
    end
    return span(L.y,2),span(L.x,1)
end

function encode_cells(glyph, data, meta, layout, mask, rules,
                      rows=1:size(data.value,1), cols=1:size(data.value,2), cache=nothing)
    source = candidate_source(mask,data)
    return encode_candidates(glyph, data, meta, layout, mask, rules, rows, cols, source, cache)
end

function encode_candidates(glyph, data, meta, layout, mask, rules, rows, cols, source, cache)
    cells = CartesianIndex{2}[]
    channels = NamedTuple[]
    slots = Ref(0)
    candidates = calls = hits = 0
    mask === Diag && (cols = intersect(rows,cols))
    isempty(rows) && (cols = 1:0)
    for col in cols, row in candidate_rows(source, layout, rows, col, slots)
        candidates += 1
        id = original_index(layout,row,col)
        if !isnothing(cache) && haskey(cache,id)
            hits += 1
            values = cache[id]
        else
            c = CellContext(data, meta, layout, row, col)
            selected(mask, c) || continue
            calls += 1
            values = explicit_channels(glyph, rules, c)
            isnothing(cache) || (cache[id] = values)
        end
        isnothing(values) && continue
        push!(cells, CartesianIndex(row, col))
        push!(channels, values)
    end
    resident = isnothing(cache) ? 0 : length(cache)
    return (; cells, channels, work=(; rows, cols, slots=slots[], candidates, calls, hits, resident))
end

function style_cells(glyph, encoded, style, substitute)
    cells = CartesianIndex{2}[]
    sizes = Union{Real,LocalLength,Tuple,AbstractVector}[]
    colors = CellColor[]
    params = NamedTuple[]
    for (pos, channels) in zip(encoded.cells, encoded.channels)
        values = cell_parameters(channels, style, substitute, glyph)
        isnothing(values) && continue
        push!(cells, pos)
        glyph isa Tile || push!(params, values)
        glyph isa Union{Bubble,Marker} && push!(sizes, values.size)
        glyph isa BuiltinGlyph && push!(colors, color_value(values.color))
    end
    return (; cells, sizes, colors, params)
end

function plot_colors(glyph, colors, rules, limits, colormap, lowclip, highclip)
    if glyph isa Union{Tile,Bubble,Marker,NumberGlyph} && rules isa NamedTuple && continuous(get(rules, :color, nothing))
        # Only explicitly replaced missing cells reach this batch. Makie paints them with nan_color.
        return Float64[x isa Real ? x : NaN for x in colors]
    end
    if any(x -> x isa Real, colors)
        limits === Makie.automatic && throw(ArgumentError("$glyph numeric color requires colorrange"))
        cmap = Makie.to_colormap(colormap)
        low = lowclip === Makie.automatic ? first(cmap) : color_value(lowclip)
        high = highclip === Makie.automatic ? last(cmap) : color_value(highclip)
        return Makie.RGBAf[x isa Real ? Makie.sample_color(cmap, x, Makie.Vec2f(limits), low, high) : x
                           for x in colors]
    end
    return convert(Vector{Makie.RGBAf}, colors)
end
