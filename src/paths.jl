iscurve(b) = b.kind in (:fillpath, :strokepath)

function check_pathmode(mode)
    mode isa Symbol && mode in (:auto, :path, :flatten) ||
        throw(ArgumentError("pathmode must be :auto, :path or :flatten"))
    return mode
end

const PATH_ERROR = 0.1
const PATH_LIMIT = 16384
path_limit() = throw(ArgumentError("path exceeds the $PATH_LIMIT vertex budget at $PATH_ERROR px, reduce scale or use :path"))

function addpoint!(points, q)
    !isempty(points) && last(points) == q && return
    length(points) < PATH_LIMIT || path_limit()
    push!(points, q)
end

# The cubic and the chord at the same t differ by a convex combination of control offsets.
function cubic!(points, a, b, c, d, depth=0)
    if max(hypot((b - (2a + d)/3)...), hypot((c - (a + 2d)/3)...)) <= PATH_ERROR
        return addpoint!(points, d)
    end
    depth < 24 || path_limit()
    ab, bc, cd = (a+b)/2, (b+c)/2, (c+d)/2
    e, f = (ab+bc)/2, (bc+cd)/2
    m = (e+f)/2
    cubic!(points, a, ab, e, m, depth+1)
    cubic!(points, m, f, cd, d, depth+1)
end

# Input and output are in physical pixels. Never resample a previous frame.
function flatten_path(path, scale)
    points = Makie.Point2d[]
    for cmd in path.commands
        if cmd isa Makie.EllipticalArc
            r = scale * max(cmd.r1, cmd.r2)
            sweep = abs(cmd.a2 - cmd.a1)
            q = scale * Makie.point_at_angle(cmd, cmd.a1)
            if isempty(points) || !isapprox(last(points), q; atol=8eps(r), rtol=0)
                addpoint!(points, q)
            end
            iszero(sweep) && continue
            step = min(π/2, 4asin(sqrt(min(1, PATH_ERROR / (2r)))))
            sweep / step <= PATH_LIMIT || path_limit()
            n = ceil(Int, sweep / step)
            start = last(points)
            for k in 1:n
                t = k == n ? cmd.a2 : cmd.a1 + (cmd.a2-cmd.a1)*k/n
                pt = k == n && sweep == 2π ? start : scale * Makie.point_at_angle(cmd, t)
                addpoint!(points, pt)
            end
        elseif cmd isa Makie.CurveTo
            cubic!(points, last(points), scale*cmd.c1, scale*cmd.c2, scale*cmd.p)
        elseif cmd isa Makie.ClosePath
            addpoint!(points, first(points))
        else
            addpoint!(points, scale*cmd.p)
        end
    end
    return points
end

function path_bounds(path, fill, scale)
    cmds = path.commands
    length(cmds) >= 2 && first(cmds) isa Makie.MoveTo ||
        throw(ArgumentError("expected a contour starting with MoveTo"))
    closed = last(cmds) isa Makie.ClosePath
    fill && !closed && throw(ArgumentError("poly! requires an explicit ClosePath"))
    lo = hi = first(cmds).p
    for k in 2:length(cmds)
        cmd = cmds[k]
        if cmd isa Makie.EllipticalArc
            all(isfinite, (cmd.angle,cmd.a1,cmd.a2)) && abs(cmd.a2-cmd.a1) <= 2π &&
                cmd.r1 > 0 && cmd.r2 > 0 || throw(ArgumentError("invalid arc radii or sweep"))
            r = max(cmd.r1,cmd.r2)
            lo, hi = min.(lo, cmd.c .- r), max.(hi, cmd.c .+ r)
        elseif cmd isa Makie.CurveTo
            lo, hi = min.(lo,cmd.p,cmd.c1,cmd.c2), max.(hi,cmd.p,cmd.c1,cmd.c2)
        elseif cmd isa Makie.LineTo
            lo, hi = min.(lo,cmd.p), max.(hi,cmd.p)
        elseif !(cmd isa Makie.ClosePath && k == length(cmds))
            throw(ArgumentError("only one contour without holes is supported"))
        end
    end
    extent = 2scale * max.(abs.(lo),abs.(hi))
    all(isfinite, extent) || throw(ArgumentError("non-finite path geometry"))
    # A single arc from its start or center cannot cross itself in one revolution.
    simple_arc = length(cmds) == 2 + closed && cmds[2] isa Makie.EllipticalArc &&
        (first(cmds).p ≈ Makie.point_at_angle(cmds[2], cmds[2].a1) ||
         (first(cmds).p == cmds[2].c && abs(cmds[2].a2-cmds[2].a1) < 2π))
    if !simple_arc
        points = flatten_path(path, scale)
        # GeometryBasics skips the first/last pair because it assumes a ring.
        crosses = !closed && length(points)>3 && first(points)!=last(points) &&
            first(Makie.GeometryBasics.intersects(Makie.GeometryBasics.Line(points[1],points[2]),
                                                 Makie.GeometryBasics.Line(points[end-1],points[end])))
        !crosses && isempty(first(Makie.GeometryBasics.self_intersections(points))) ||
            throw(ArgumentError("self-intersecting contours are unsupported"))
    end
    return extent
end

function local_path!(pen, path, kind, color, scale, linewidth, mode; stroke_palette=false)
    check_pathmode(mode)
    s = Float64(resolve(scale, pen, px))
    isfinite(s) && s >= 0 || throw(ArgumentError("path scale must be finite and nonnegative"))
    width = positive_length(linewidth, pen, "linewidth")
    extent = path_bounds(path, kind === :fillpath, s)
    iszero(s) && return
    b = next_batch!(pen, kind, pen.center, extent .+ width; mode, stroke_palette)
    push!(b.paths, (path,s))
    push!(b.positions, pen.center)
    push!(b.widths, width)
    push!(b.colors, color_value(color))
    push!(b.indices, pen.index)
    return nothing
end

Makie.poly!(pen::Pen, path::Makie.BezierPath; color, scale=px, pathmode=pen.pathmode) =
    local_path!(pen, path, :fillpath, color, scale, 0, pathmode)
Makie.lines!(pen::Pen, path::Makie.BezierPath; color, scale=px, linewidth=1, pathmode=pen.pathmode) =
    local_path!(pen, path, :strokepath, color, scale, linewidth, pathmode)

struct PathData
    batch::GlyphBatch
    centers::Vector{Makie.Point2d}
end

Makie.@recipe_internal CellPaths (contours,) begin
    color = :black
    Makie.mixin_generic_plot_attributes()...
end

function Makie.plot!(p::CellPaths)
    isempty(p.clip_planes[]) || throw(ArgumentError("local paths do not support custom clip planes"))
    p.space[] === :data || throw(ArgumentError("local paths require data space"))
    Makie.add_input!(p.attributes, :path_choice, :pending)
    Makie.add_input!(p.attributes, :native_ids, Int[])
    return p
end
refresh_paths!(screen, p::CellPaths) = nothing
Makie.data_limits(p::CellPaths) = Makie.Rect3d(p.contours[].centers)

unit_arc(a, b) = Makie.EllipticalArc(0, 0, 0.5, 0.5, 0, a, b)
const UNIT_DISK = Makie.BezierPath([unit_arc(0, 2π), Makie.ClosePath()])
const DIAL_ARC = Makie.BezierPath([unit_arc(0, π)])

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
