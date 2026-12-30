"""
    Lollipop()

Draw a signed stem and a marker with the same `height` and `direction` as
[`Bar`](@ref). The zero line defaults to `baselinestyle=:dash` and
`baselinelength=0.43`. Set `baselinecolor` or hide it with `baselinewidth=0`.
The solid stem uses `linewidth=2` and follows `color` unless `linecolor` is set.
The endpoint accepts `marker`, `dotsize` (0.14cs), `strokecolor` and `strokewidth`.
"""
struct Lollipop end

defaults(::Lollipop) = (direction=:y, height=0.4, dotsize=0.14, marker=Makie.Circle,
                        color=:steelblue, linecolor=Makie.automatic, linewidth=2,
                        strokecolor=:black, strokewidth=0, baselinecolor=:gray45,
                        baselinewidth=1, baselinelength=0.43, baselinestyle=:dash)

function draw!(pen, ::Lollipop, p)
    geometry = signed_geometry(pen, p)
    (; orient, h) = geometry
    draw_baseline!(pen, p, geometry)
    width = positive_length(p.linewidth, pen, "linewidth")
    tip = orient(h, 0)
    if !iszero(h) && width > 0
        color = p.linecolor === Makie.automatic ? p.color : p.linecolor
        Makie.linesegments!(pen, [(0,0), tip]; linewidth=width, color)
    end
    d = positive_length(p.dotsize, pen, "dotsize", cs)
    Makie.scatter!(pen, tip...; marker=p.marker, markersize=d, color=p.color,
                   strokecolor=p.strokecolor, strokewidth=p.strokewidth)
    return nothing
end

legend_channel(::Lollipop, ::Val{:signed}) = :height
