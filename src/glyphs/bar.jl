"""
    Bar()

Draw a signed bar from the cell center. With `direction=:y`, `height=0.4`
points up and `width=0.6` spans 60% of the cell width. Use `:x` to point right
and swap the default units. Set `color`, `strokecolor` and `strokewidth` for
the body. The solid zero line has `baselinelength=0.86`, `baselinecolor=:gray45`
and `baselinewidth=1`. Use zero width to hide it or `baselinestyle=:dash`.
"""
struct Bar end

defaults(::Bar) = (direction=:y, height=0.4, width=0.6, color=:steelblue,
                   strokecolor=:black, strokewidth=0, baselinecolor=:gray45,
                   baselinewidth=1, baselinelength=0.86, baselinestyle=:solid)

function draw!(pen, ::Bar, p)
    geometry = signed_geometry(pen, p)
    (; orient, h, across) = geometry
    w = positive_length(p.width, pen, "width", across)
    stroke = positive_length(p.strokewidth, pen, "strokewidth")
    if !iszero(h) && !iszero(w)
        Makie.scatter!(pen, orient(h/2, 0)...; marker=Makie.Rect, markersize=orient(abs(h), w),
                       color=p.color, strokecolor=p.strokecolor, strokewidth=stroke)
    end
    draw_baseline!(pen, p, geometry)
    return nothing
end

legend_channel(::Bar, ::Val{:signed}) = :height
