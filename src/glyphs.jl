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

draw!(pen, glyph::Function, params) = glyph(pen; params...)

unit_arc(a, b) = Makie.EllipticalArc(0, 0, 0.5, 0.5, 0, a, b)
