"""A circular marker whose numeric size is a fraction of the projected cell's short side."""
struct Bubble end

defaults(::Bubble) = (size=0.8, color=:steelblue, strokecolor=:black, strokewidth=0)

function draw!(pen, ::Bubble, params)
    d = resolve(params.size, pen, cs)
    Makie.scatter!(pen, 0, 0; marker=Makie.Circle, markersize=d, color=params.color,
                   strokecolor=get(params,:strokecolor,:black), strokewidth=get(params,:strokewidth,0))
end

legend_channel(::Bubble, ::Val{:size_range}) = :size
preset_defaults(::Val{:size_range}) = (color=:black, strokewidth=0, labelmode=:ends, gap=5)
preset_error(::Val{:size_range}, rule) = continuous(rule) ? nothing : ":size_range requires continuous size"
preset_count(::Val{:size_range}) = 4

function legend_spans(::Val{:size_range}, entries, side)
    return map(entries) do entry
        batch, _ = only(entry.commands)
        only(batch.bounds).widths[1]
    end
end
