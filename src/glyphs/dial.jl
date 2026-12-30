"""
    Dial()

Draw an open arc from `startangle=0` to `endangle=π`, a needle at `angle=π/2`
and a central dot. Angles are radians counterclockwise from positive x.
The needle length is `radius` (0.4cs) times `needleratio` (0.85). Use
`arccolor` and `arcwidth` for the arc, `linewidth` for the needle, `dotsize`
for the dot and `color` for both needle and dot.
"""
struct Dial end

defaults(::Dial) = (angle=π/2, radius=0.4, startangle=0, endangle=π, arccolor=:gray65,
                    arcwidth=1.5, needleratio=0.85, color=:steelblue4, linewidth=2.5, dotsize=0.09)

const DIAL_ARC = Makie.BezierPath([unit_arc(0, π)])

function draw!(pen, ::Dial, p)
    r = positive_length(p.radius, pen, "radius", cs)
    arcwidth = positive_length(p.arcwidth, pen, "arcwidth")
    width = positive_length(p.linewidth, pen, "linewidth")
    d = positive_length(p.dotsize, pen, "dotsize", cs)
    p.needleratio isa Real && p.needleratio >= 0 || throw(ArgumentError("invalid needleratio"))
    if arcwidth > 0 && p.startangle != p.endangle
        arc = p.startangle == 0 && p.endangle == π ? DIAL_ARC :
              Makie.BezierPath([unit_arc(p.startangle, p.endangle)])
        Makie.lines!(pen, arc; scale=2r, color=p.arccolor, linewidth=arcwidth)
    end
    len = r * p.needleratio
    if len > 0 && width > 0
        tip = (len*cos(p.angle), len*sin(p.angle))
        Makie.linesegments!(pen, [(0,0), tip]; color=p.color, linewidth=width)
    end
    d > 0 && Makie.scatter!(pen, 0, 0; markersize=d, color=p.color)
    return nothing
end

legend_channel(::Dial, ::Val{:angles}) = :angle
