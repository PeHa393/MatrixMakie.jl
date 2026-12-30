"""
    Sector()

Fill a clockwise fraction of a disk from twelve o'clock. Map `fraction` in
[0, 1], `radius` (0.4cs), `startangle` (π/2 radians), `clockwise` and `color`.
The full outline follows the fill unless `strokecolor` is set. Use
`strokewidth=0` to hide it. At zero only the outline remains.
"""
struct Sector end

defaults(::Sector) = (fraction=1.0, radius=0.4, startangle=π/2, clockwise=true,
                      color=:steelblue, strokecolor=Makie.automatic, strokewidth=1)

const UNIT_DISK = Makie.BezierPath([unit_arc(0, 2π), Makie.ClosePath()])

function sector_path(fraction, start, clockwise, cache=nothing)
    fraction == 1 && return UNIT_DISK
    stop = start + (clockwise ? -2π : 2π) * fraction
    arc = unit_arc(start, stop)
    build() = Makie.BezierPath([Makie.MoveTo(0, 0), arc, Makie.ClosePath()])
    key = (arc.a1, arc.a2, clockwise)
    # Reuse exact arc endpoints only within this pass, even for a stream of new angles.
    isnothing(cache) && return build()
    return length(cache) < 64 ? get!(build, cache, key) : get(build, cache, key)
end

function draw!(pen, ::Sector, p, cache=nothing)
    p.fraction isa Real && 0 <= p.fraction <= 1 || throw(ArgumentError("fraction must be in [0, 1]"))
    p.clockwise isa Bool || throw(ArgumentError("clockwise must be a Bool"))
    scale = 2 * positive_length(p.radius, pen, "radius", cs)
    width = positive_length(p.strokewidth, pen, "strokewidth")
    if p.fraction > 0
        path = sector_path(p.fraction, p.startangle, p.clockwise, cache)
        Makie.poly!(pen, path; scale, color=p.color)
    end
    if width > 0
        explicit = p.strokecolor !== Makie.automatic
        color = explicit ? p.strokecolor : p.color
        local_path!(pen, UNIT_DISK, :strokepath, color, scale, width, pen.pathmode; stroke_palette=explicit)
    end
    return nothing
end

legend_channel(::Sector, ::Val{:fractions}) = :fraction
