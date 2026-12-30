struct LocalLength
    coeffs::NTuple{4,Float64}
end

"""One projected cell width. In a glyph, `0.5cw` reaches the right edge from the center."""
const cw = LocalLength((1, 0, 0, 0))
"""One projected cell height. In a glyph, `0.5ch` reaches the top edge from the center on a standard axis."""
const ch = LocalLength((0, 1, 0, 0))
"""The shorter projected cell side. A bubble of size `0.8cs` uses 80% of it as its diameter."""
const cs = LocalLength((0, 0, 1, 0))
"""One logical pixel, independent of the cell size. Combine units as in `0.7cs + 1.5px`."""
const px = LocalLength((0, 0, 0, 1))
Base.:+(a::LocalLength, b::LocalLength) = LocalLength(a.coeffs .+ b.coeffs)
Base.:-(a::LocalLength, b::LocalLength) = LocalLength(a.coeffs .- b.coeffs)
Base.:-(a::LocalLength) = -1 * a
Base.:*(x::Real, a::LocalLength) = LocalLength(x .* a.coeffs)
Base.:*(a::LocalLength, x::Real) = x * a
Base.:/(a::LocalLength, x::Real) = LocalLength(a.coeffs ./ x)

"""
    MatrixMakie.resolve(length, pen[, unit])

Return a length in logical pixels for the current glyph or legend cell.
Supply a default unit such as `cs` for plain numbers. Explicit units take precedence.
"""
resolve(x::LocalLength, pen) = sum(x.coeffs .* (pen.cw, pen.ch, pen.cs, pen.px))
resolve(x::LocalLength, pen, unit) = resolve(x, pen)
resolve(x::Real, pen, unit) = x * resolve(unit, pen)

invalid(x::LocalLength) = !all(isfinite, x.coeffs)
original_index(L, r, c) = L.y.perm[r] + (L.x.perm[c] - 1) * length(L.y.perm)

function draw!(pen, ::Bubble, params)
    d = resolve(params.size, pen, cs)
    Makie.scatter!(pen, 0, 0; marker=Makie.Circle, markersize=d, color=params.color,
                   strokecolor=get(params,:strokecolor,:black), strokewidth=get(params,:strokewidth,0))
end

function draw!(pen, ::Marker, params)
    size = params.size
    d = size isa Union{Tuple,AbstractVector} ? map(x -> resolve(x, pen, cs), size) : resolve(size, pen, cs)
    Makie.scatter!(pen, 0, 0; marker=params.marker, markersize=d, rotation=params.rotation, color=params.color,
                   strokecolor=get(params,:strokecolor,:black), strokewidth=get(params,:strokewidth,0))
end

draw!(pen, ::NumberGlyph, params) = Makie.text!(pen, 0, 0; params...)
draw!(pen, glyph::Function, params) = glyph(pen; params...)

function draw!(pen, glyph::Union{Bar,Lollipop}, p)
    p.direction in (:x, :y) || throw(ArgumentError("direction must be :x or :y"))
    horizontal = p.direction === :x
    along, across = horizontal ? (cw, ch) : (ch, cw)
    orient(x, y) = horizontal ? (x, y) : (y, x)
    h = resolve(p.height, pen, along)
    half = positive_length(p.baselinelength, pen, "baselinelength", across) / 2
    line = positive_length(p.baselinewidth, pen, "baselinewidth")
    if glyph isa Bar
        w = positive_length(p.width, pen, "width", across)
        stroke = positive_length(p.strokewidth, pen, "strokewidth")
        if !iszero(h) && !iszero(w)
            Makie.scatter!(pen, orient(h/2, 0)...; marker=Makie.Rect, markersize=orient(abs(h), w),
                           color=p.color, strokecolor=p.strokecolor, strokewidth=stroke)
        end
    end
    if line > 0 && half > 0
        Makie.linesegments!(pen, [orient(0, -half), orient(0, half)];
                            linewidth=line, color=p.baselinecolor, linestyle=p.baselinestyle)
    end
    if glyph isa Lollipop
        width = positive_length(p.linewidth, pen, "linewidth")
        tip = orient(h, 0)
        if !iszero(h) && width > 0
            color = p.linecolor === Makie.automatic ? p.color : p.linecolor
            Makie.linesegments!(pen, [(0,0), tip]; linewidth=width, color)
        end
        d = positive_length(p.dotsize, pen, "dotsize", cs)
        Makie.scatter!(pen, tip...; marker=p.marker, markersize=d, color=p.color,
                       strokecolor=p.strokecolor, strokewidth=p.strokewidth)
    end
    return nothing
end
