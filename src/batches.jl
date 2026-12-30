Base.@kwdef struct GlyphBatch
    kind::Symbol
    positions::Vector{Makie.Point2d} = Makie.Point2d[]
    colors::Vector{CellColor} = CellColor[]
    indices::Vector{Int} = Int[]
    diameters::Vector{Makie.Vec2f} = Makie.Vec2f[]
    markers::Vector{Any} = Any[]
    rotations::Vector{Float32} = Float32[]
    widths::Vector{Float32} = Float32[]
    faces::Vector{Makie.GLTriangleFace} = Makie.GLTriangleFace[]
    vertices::Vector{Int} = Int[]
    strokes::Vector{CellColor} = CellColor[]
    texts::Vector{String} = String[]
    fontsizes::Vector{Float32} = Float32[]
    aligns::Vector{Tuple} = Tuple[]
    bounds::Vector{Makie.Rect2d} = Makie.Rect2d[]
    paths::Vector{Tuple{Makie.BezierPath,Float64}} = Tuple{Makie.BezierPath,Float64}[]
    mode::Symbol = :auto
    linestyle::Symbol = :solid
    stroke_palette::Bool = false
    projection::Makie.Vec2d = Makie.Vec2d(1)
end

mutable struct Pen
    center::Makie.Point2d
    cw::Float64
    ch::Float64
    cs::Float64
    px::Float64
    scale::Makie.Vec2d
    index::Int
    batches::Vector{GlyphBatch}
    stage::Int
    pathmode::Symbol
end

legend_pen(w, h; center=Makie.Point2d(0), pathmode=:auto) =
    Pen(center, w, h, min(w, h), 1, Makie.Vec2d(1), 0, GlyphBatch[], 0, pathmode)

function local_position(pen, x, y)
    offset = Makie.Vec2d(resolve(x, pen, px), resolve(y, pen, px))
    all(isfinite, offset) || throw(ArgumentError("invalid local position"))
    (iszero(offset) || any(iszero, pen.scale)) && return pen.center
    return pen.center + offset ./ pen.scale
end

positive_length(value, pen, name) = Float32(positive_length(value, pen, name, px))
function positive_length(value, pen, name, unit)
    d = resolve(value, pen, unit)
    d >= 0 && isfinite(Float32(d)) || throw(ArgumentError("invalid $name"))
    return d
end

# Circle and Rect are both type objects, but GL chooses one shape per draw call.
marker_class(m::AbstractVector) = marker_class(first(m))
marker_class(m) = m isa Union{Type,Makie.Shape} ? m : typeof(m)

# Merge at the same stage only when passing later commands cannot change the image.
function next_batch!(pen, kind, center, extent, marker=nothing; mode=:auto, linestyle=:solid, stroke_palette=false)
    box = Makie.Rect2d(center .* pen.scale .- extent ./ 2, extent)
    slot = length(pen.batches) + 1
    for i in length(pen.batches):-1:(pen.stage + 1)
        b = pen.batches[i]
        if b.kind === kind && b.mode === mode && b.linestyle === linestyle && b.stroke_palette == stroke_palette &&
                (isnothing(marker) || marker_class(first(b.markers)) === marker_class(marker))
            slot = i
            i == pen.stage + 1 && break
        end
        if any(r -> all(minimum(r) .<= maximum(box)) && all(minimum(box) .<= maximum(r)), b.bounds)
            break
        end
    end
    slot > length(pen.batches) && push!(pen.batches, GlyphBatch(; kind, mode, linestyle, stroke_palette, projection=pen.scale))
    pen.stage = slot
    b = pen.batches[slot]
    push!(b.bounds, box)
    return b
end

function Makie.scatter!(pen::Pen, x, y; marker=Makie.Circle, markersize, rotation=0, color,
                        strokecolor=:black, strokewidth=0)
    pos = local_position(pen, x, y)
    size = markersize isa Union{Tuple,AbstractVector} ? markersize : (markersize, markersize)
    length(size) == 2 || throw(ArgumentError("expected a scalar or pair for markersize"))
    name = marker === Makie.Circle ? "bubble diameter" : "marker size"
    d = Makie.Vec2f(positive_length(size[1], pen, name), positive_length(size[2], pen, name))
    isfinite(Float32(rotation)) || throw(ArgumentError("invalid marker rotation"))
    s, c = abs.(sincos(rotation))
    stroke = positive_length(strokewidth, pen, "strokewidth")
    marker = Makie.to_spritemarker(marker)
    extent = d
    if marker isa Makie.BezierPath
        box = marker.boundingbox
        extent = 2d .* max.(abs.(minimum(box)), abs.(maximum(box)))
    end
    b = next_batch!(pen, :scatter, pos, (c * extent + s * reverse(extent)) .+ 2stroke, marker)
    push!(b.strokes, color_value(strokecolor))
    push!(b.widths, stroke)
    push!(b.positions, pos)
    push!(b.diameters, d)
    push!(b.colors, color_value(color))
    push!(b.markers, marker)
    push!(b.rotations, rotation)
    push!(b.indices, pen.index)
    return nothing
end

function local_points(pen, points)
    return map(points) do pt
        length(pt) == 2 || throw(ArgumentError("expected a pair of local coordinates"))
        local_position(pen, pt...)
    end
end

function point_batch!(pen, kind, coords, width; linestyle=:solid)
    lo, hi = reduce((a, b) -> min.(a, b), coords), reduce((a, b) -> max.(a, b), coords)
    return next_batch!(pen, kind, (lo + hi) / 2, (hi - lo) .* pen.scale .+ width; linestyle)
end

function Makie.lines!(pen::Pen, points; linewidth=1, color)
    width = positive_length(linewidth, pen, "linewidth")
    coords = local_points(pen, points)
    length(coords) < 2 && return
    b = point_batch!(pen, :path, coords, width)
    if !isempty(b.positions)
        push!(b.positions, Makie.Point2d(NaN))
        push!(b.vertices, 0)
        push!(b.colors, last(b.colors))
        push!(b.widths, last(b.widths))
    end
    append!(b.positions, coords)
    append!(b.vertices, fill(pen.index, length(coords)))
    append!(b.colors, fill(color_value(color), length(coords)))
    append!(b.widths, fill(width, length(coords)))
    push!(b.indices, pen.index)
    return nothing
end

function Makie.poly!(pen::Pen, rect::Makie.Rect2; color)
    size = Makie.widths(rect)
    any(iszero, size) && return
    center = rect.origin + size/2
    Makie.scatter!(pen, center...; marker=Makie.Rect, markersize=abs.(size), color)
end

function Makie.poly!(pen::Pen, points; color)
    coords = local_points(pen, points)
    length(coords) > 1 && first(coords) == last(coords) && pop!(coords)
    length(coords) < 3 && return
    faces = Makie.GeometryBasics.earcut_triangulate([coords])
    isempty(faces) && return
    b = point_batch!(pen, :mesh, coords, 0)
    offset = length(b.positions)
    for face in faces
        push!(b.faces, Makie.GLTriangleFace(convert.(Int, Tuple(face)) .+ offset))
    end
    append!(b.positions, coords)
    append!(b.vertices, fill(pen.index, length(coords)))
    append!(b.colors, fill(color_value(color), length(coords)))
    push!(b.indices, pen.index)
    return nothing
end

function Makie.linesegments!(pen::Pen, points; linewidth=1, color, linestyle=:solid)
    linestyle in (:solid, :dash) || throw(ArgumentError("linestyle must be :solid or :dash"))
    iseven(length(points)) || throw(ArgumentError("linesegments! needs pairs of endpoints"))
    isempty(points) && return nothing
    width = positive_length(linewidth, pen, "linewidth")
    coords = local_points(pen, points)
    b = point_batch!(pen, :line, coords, width; linestyle)
    append!(b.positions, coords)
    for _ in 1:2:length(coords)
        push!(b.colors, color_value(color))
        push!(b.widths, width)
        push!(b.indices, pen.index)
    end
    return nothing
end

function Makie.text!(pen::Pen, x, y; text, fontsize=14, align=(:center, :center), color)
    str = string(text)
    isempty(str) && return nothing
    pos = local_position(pen, x, y)
    size = positive_length(fontsize, pen, "fontsize")
    Makie.validate_text_align(align)
    extent = Makie.Vec2d(textwidth(str), count(==('\n'), str) + 1) * size
    b = next_batch!(pen, :text, pos, align == (:center, :center) ? extent : 2extent)
    push!(b.positions, pos)
    push!(b.texts, str)
    push!(b.aligns, Tuple(align))
    push!(b.fontsizes, size)
    push!(b.colors, color_value(color))
    push!(b.indices, pen.index)
    return nothing
end

function glyph_batches(glyph, L, encoded, scale, pathmode)
    batches = GlyphBatch[]
    sectors = glyph isa Sector ? Dict{Tuple{Float64,Float64,Bool},Makie.BezierPath}() : nothing
    for (k, pos) in enumerate(encoded.cells)
        row, col = Tuple(pos)
        w, h = L.x.widths[col] * scale[1], L.y.widths[row] * scale[2]
        pen = Pen(cellcenter(L, row, col), w, h, min(w, h), 1, scale,
                  original_index(L, row, col), batches, 0, pathmode)
        if glyph isa Sector
            draw!(pen, glyph, encoded.params[k], sectors)
        else
            draw!(pen, glyph, encoded.params[k])
        end
    end
    return batches
end

function disconnect_children!(p)
    for child in p.plots
        disconnect_children!(child)
        Makie.ComputePipeline.unsafe_disconnect_from_parents!(child.attributes)
    end
end

function release_batches!(p)
    delete!(p.attributes, :marker_colors; force=true)
    delete!(p.attributes, :batches; force=true)
    Makie.add_input!(p.attributes, :batch_indices, Vector{Int}[])
end

function batch_arguments(b, color, shape, strokes)
    if b.kind === :scatter
        marker = isempty(b.markers) ? shape :
                 all(isequal(first(b.markers)), b.markers) ? first(b.markers) : b.markers
        # WGLMakie binds stroke width as a uniform, including when the stroke is invisible.
        width = isempty(b.widths) ? 0f0 : allequal(b.widths) ? first(b.widths) : b.widths
        return (; marker, markersize=b.diameters, rotation=b.rotations, color,
                strokewidth=width, strokecolor=strokes, markerspace=:pixel)
    elseif iscurve(b)
        return (; color)
    elseif b.kind === :mesh
        return (; color, shading=Makie.NoShading)
    elseif b.kind === :path
        return (; color, linewidth=b.widths, joinstyle=:round)
    elseif b.kind === :line
        # Cairo needs the same width and color at both ends of each segment.
        return (; linewidth=repeat(b.widths; inner=2), color=repeat(color; inner=2),
                linestyle=b.linestyle === :solid ? nothing : b.linestyle)
    end
    return (; text=b.texts, align=b.aligns, fontsize=b.fontsizes, color)
end

function render_batch(b, shape, glyph, rules, fill, stroke)
    palette = b.stroke_palette ? stroke : fill
    colors = plot_colors(glyph, b.colors, rules, palette...)
    strokes = plot_colors(nothing, b.strokes, nothing, stroke...)
    return batch_arguments(b, colors, shape, strokes)
end

function batch_data(b, positions=b.positions)
    iscurve(b) && return PathData(b, positions)
    return b.kind === :mesh ? Makie.GeometryBasics.Mesh(positions, b.faces) : positions
end
function batch_plot(kind)
    kind in (:fillpath, :strokepath) && return cellpaths!
    kind === :scatter && return Makie.scatter!
    kind === :line && return Makie.linesegments!
    kind === :path && return Makie.lines!
    kind === :mesh && return Makie.mesh!
    kind === :text && return Makie.text!
    error("unknown glyph batch $kind")
end

function compatible(child, b, args)
    iscurve(b) && return child isa CellPaths
    if b.kind === :scatter
        child isa Makie.Scatter || return false
        (child.strokewidth[] isa Real) == (args.strokewidth isa Real) || return false
        marker = Makie.to_spritemarker(args.marker)
        typeof(child.marker[]) === typeof(marker) && marker_class(child.marker[]) === marker_class(marker) || return false
    elseif b.kind === :line
        child isa Makie.LineSegments || return false
        # Makie's GL pattern input cannot switch between Linestyle and Nothing in place.
        isnothing(child.linestyle[]) == isnothing(args.linestyle) || return false
    elseif b.kind === :path
        child isa Makie.Lines || return false
    elseif b.kind === :mesh
        child isa Makie.Mesh || return false
    else
        child isa Makie.Text || return false
    end
    return (eltype(child.color[]) <: Real) == (eltype(args.color) <: Real)
end

function sync_draw_order!(scene)
    for screen in scene.current_screens
        # GLMakie 0.13 appends new children and stable-sorts by Z. Restore ties in this Axis only.
        nameof(parentmodule(typeof(screen))) === :GLMakie || continue
        order = IdDict(plot => i for (i,plot) in enumerate(Makie.collect_atomic_plots(scene.plots)))
        rank(entry) = get(order,screen.cache2plot[entry[3].id],0)
        slots = findall(entry -> rank(entry) != 0,screen.renderlist)
        sort!(view(screen.renderlist,slots);by=rank)
    end
end

function submit_batches!(p, rendered)
    attrs = (; Makie.generic_plot_attributes(p)..., visible=p.layer_visible,
             colormap=p.fill_map, colorrange=p.marker_colorrange, colorscale=identity,
             lowclip=p.fill_low, highclip=p.fill_high, nan_color=p.nan_color)
    indices = Vector{Int}[]
    inserted = false
    for (i, (b, args)) in enumerate(rendered)
        if i <= length(p.plots) && !compatible(p.plots[i], b, args)
            remove_tail!(p, i - 1)
        end
        child = if i <= length(p.plots)
            Makie.update!(p.plots[i]; arg1=batch_data(b), args...)
            if iscurve(b)
                for screen in p.context[].axis.scene.current_screens
                    Base.invokelatest(refresh_paths!, screen, p.plots[i])
                end
            end
            p.plots[i]
        elseif iscurve(b)
            cellpaths!(p, batch_data(b); Makie.generic_plot_attributes(p)..., visible=p.layer_visible, args...)
        else
            batch_plot(b.kind)(p, batch_data(b); attrs..., args...)
        end
        ctx = p.context[]
        if haskey(ctx.layers,p) && !haskey(ctx.picks,child)
            # A nested plot added after display is not pushed through Scene.push!.
            for screen in ctx.axis.scene.current_screens
                Base.invokelatest(insert!,screen,ctx.axis.scene,child)
                inserted = true
            end
        end
        ctx.picks[child] = (p,i)
        picks = if b.kind === :text
            Int[idx for (idx, block) in zip(b.indices, child.text_blocks[]) for _ in block]
        elseif b.kind === :line
            repeat(b.indices; inner=2)
        elseif iscurve(b)
            child.native_ids[]
        elseif b.kind in (:mesh, :path)
            b.vertices
        else
            b.indices
        end
        push!(indices, picks)
    end
    remove_tail!(p, length(rendered))
    inserted && sync_draw_order!(p.context[].axis.scene)
    return indices
end

function remove_tail!(p, n)
    while length(p.plots) > n
        child = pop!(p.plots)
        delete!(p.context[].picks,child)
        disconnect_children!(child)
        delete!(p.context[].axis.scene, child)
    end
end

function glyph_nodes!(p)
    inputs = [:glyph, :geometry, :encoded, :pixel_scale, :pathmode]
    outputs = [:batches, :positions, :diameters, :indices]
    Makie.register_computation!(p, inputs, outputs) do args, _, cached
        batches = glyph_batches(args...)
        if any(iscurve, batches)
            ax = p.context[].axis
            ax.xscale[] === ax.yscale[] === identity ||
                throw(ArgumentError("local paths require linear Axis scales"))
            p.rasterize[] != false && any(b -> b.mode === :path, batches) &&
                throw(ArgumentError("pathmode=:path requires rasterize=false"))
        end
        if isempty(batches)
            if !isnothing(cached)
                append!(batches, (GlyphBatch(; b.kind, b.mode, b.linestyle, b.stroke_palette) for b in cached.batches))
            elseif args.glyph isa Union{Bubble,Marker,NumberGlyph}
                push!(batches, GlyphBatch(; kind=args.glyph isa NumberGlyph ? :text : :scatter))
            end
        end
        if length(batches) == 1
            b = only(batches)
            return batches, b.positions, b.diameters, b.indices
        end
        positions = Makie.Point2d[pt for b in batches for pt in b.positions]
        diameters = Makie.Vec2f[d for b in batches for d in b.diameters]
        indices = Int[idx for b in batches for idx in b.indices]
        return batches, positions, diameters, indices
    end
    inputs = [:batches, :glyph, :rules, :marker_colorrange, :fill_map, :fill_low, :fill_high, :stroke_palette]
    map!(p, inputs, [:raw_batch_indices, :marker_colors]) do batches, glyph, rules, limits, cmap, low, high, palette
        shape = glyph isa Marker ? glyph.shape : Makie.Circle
        rendered = Tuple{GlyphBatch, NamedTuple}[]
        for b in batches
            push!(rendered, (b, render_batch(b, shape, glyph, rules, (limits, cmap, low, high), palette)))
        end
        colors = length(rendered) == 1 ? first(rendered)[2].color :
                 CellColor[c for (_, args) in rendered for c in args.color]
        return submit_batches!(p, rendered), Ref{Any}(colors)
    end
    map!(p, [:layer_visible, :indices, :raw_batch_indices], [:index_map, :batch_indices]) do visible, ids, picks
        visible ? (ids, picks) : (Int[], Vector{Int}[])
    end
    # Resolve submissions on each graph publication, even if nobody reads the picks.
    Makie.ComputePipeline.get_observable!(p.raw_batch_indices; use_deepcopy=false)
end
