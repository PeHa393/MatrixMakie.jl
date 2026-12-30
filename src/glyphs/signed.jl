function signed_geometry(pen, p)
    p.direction in (:x, :y) || throw(ArgumentError("direction must be :x or :y"))
    horizontal = p.direction === :x
    along, across = horizontal ? (cw, ch) : (ch, cw)
    orient(x, y) = horizontal ? (x, y) : (y, x)
    h = resolve(p.height, pen, along)
    half = positive_length(p.baselinelength, pen, "baselinelength", across) / 2
    line = positive_length(p.baselinewidth, pen, "baselinewidth")
    return (; orient, h, across, half, line)
end

function draw_baseline!(pen, p, geometry)
    (; orient, half, line) = geometry
    if line > 0 && half > 0
        Makie.linesegments!(pen, [orient(0, -half), orient(0, half)];
                            linewidth=line, color=p.baselinecolor, linestyle=p.baselinestyle)
    end
    return nothing
end

preset_ticks(::Val{:signed}, a, b) = a < 0 < b ? [a, zero(a), b] : preset_ticks(Val(nothing), a, b)
