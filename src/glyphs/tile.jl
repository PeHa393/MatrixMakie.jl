"""A rectangle filling the entire cell in data coordinates."""
struct Tile end

defaults(::Tile) = (color=:steelblue,)

# Internal comparison path used by the rectangle and pixel tests.
force_rectangles!(p) = Makie.update!(p.attributes; allow_heatmap=false)

function invalidate_heatmap_grids!(ctx)
    # CairoMakie 0.15 caches each axis as a range or vector on first draw. New weights can switch types.
    for layer in keys(ctx.layers), child in layer.plots
        child isa Makie.Heatmap || continue
        haskey(child, :cairo_attributes) && haskey(child, :grid_x) || continue
        delete!(child.attributes, :cairo_attributes)
        delete!(child.attributes, :grid_x; force=true)
    end
end

function tile_nodes!(p)
    Makie.add_input!(p.attributes, :allow_heatmap, true)
    inputs = [:geometry, :encoded, :rules, :marker_colorrange, :fill_map, :fill_low, :fill_high, :allow_heatmap]
    outputs = [:positions, :diameters, :marker_colors, :indices, :use_heatmap, :heat_x, :heat_y, :heat_z]
    map!(p, inputs, outputs) do L, encoded, rules, limits, colormap, lowclip, highclip, allow
        colors = plot_colors(Tile(), encoded.colors, rules, limits, colormap, lowclip, highclip)
        m, n = length(L.y.perm), length(L.x.perm)
        full = allow && length(colors) == m * n && length(L.x.blocks) == length(L.y.blocks) == 1
        positions = Makie.Point2d[]
        sizes = Makie.Vec2f[]
        indices = Vector{Int}(undef, length(colors))
        if full
            x = [L.x.lo; last(L.x.hi)]
            y = [reverse(L.y.lo); first(L.y.hi)]
            z = Matrix{eltype(colors)}(undef, n, m)
            for (k, pos) in enumerate(encoded.cells)
                r, c = Tuple(pos)
                # Makie uses X first and increasing Y. Color and pick index share this permutation.
                h = c + (m - r) * n
                z[h] = colors[k]
                indices[h] = original_index(L, r, c)
            end
            return positions, sizes, similar(colors, 0), indices, true, x, y, z
        end
        for (k, pos) in enumerate(encoded.cells)
            r, c = Tuple(pos)
            push!(positions, cellcenter(L, r, c))
            push!(sizes, Makie.Vec2f(L.x.widths[c], L.y.widths[r]))
            indices[k] = original_index(L, r, c)
        end
        return positions, sizes, colors, indices, false, [0.0], [0.0], similar(colors, 0, 0)
    end
    map!(p, [:layer_visible, :use_heatmap], [:show_rectangles, :show_heatmap]) do visible, heat
        return visible && !heat, visible && heat
    end
    map!(p, [:layer_visible, :use_heatmap, :indices],
         [:index_map, :rectangle_indices, :heatmap_indices]) do visible, heat, indices
        active = visible ? indices : Int[]
        return active, heat ? Int[] : active, heat ? active : Int[]
    end
end

function tile_plot!(p)
    tile_nodes!(p)
    # Resolve user colors before registering a child so invalid layers leave no subscriptions.
    p.marker_colors[]
    attrs = (; Makie.generic_plot_attributes(p)..., colormap=p.fill_map,
             colorrange=p.marker_colorrange, colorscale=identity,
             lowclip=p.fill_low, highclip=p.fill_high, nan_color=p.nan_color)
    Makie.scatter!(p, p.positions; attrs..., marker=Makie.Rect,
                   markerspace=:data, markersize=p.diameters,
                   color=p.marker_colors, strokewidth=0,
                   visible=p.show_rectangles)
    # GL rejects zero-size textures even on hidden plots. Keep the logical batch empty.
    map!(p, [:heat_x,:heat_y,:heat_z], [:texture_x,:texture_y,:texture_z]) do x,y,z
        isempty(z) ? ([0.,1.], [0.,1.], fill(zero(eltype(z)),1,1)) : (x,y,z)
    end
    Makie.heatmap!(p, p.texture_x, p.texture_y, p.texture_z; attrs...,
                   interpolate=false, visible=p.show_heatmap)
    for (i,child) in enumerate(p.plots)
        p.context[].picks[child] = (p,i)
    end
end

# Only legend cells use a Pen. Matrix tiles use the heatmap or rectangle path above.
function draw!(pen, ::Tile, params)
    Makie.scatter!(pen, 0, 0; marker=Makie.Rect, markersize=pen.cw, color=params.color)
end

legend_channel(::Tile, ::Val{:swatches}) = :color
preset_error(::Val{:swatches}, rule) = continuous(rule) ? "preset swatches requires Levels or Bins" : nothing
