"""A circular marker whose numeric size is a fraction of the projected cell's short side."""
struct Bubble end

"""A rectangle filling the entire cell in data coordinates."""
struct Tile end

"""A Makie marker with scalar or two-component size, and rotation in radians."""
struct Marker{T}
    shape::T
end

"""Draw the `text` channel at the cell center. Numeric font sizes are in logical pixels."""
struct NumberGlyph end

"""
    Sector()

Fill a clockwise fraction of a disk from twelve o'clock. Map `fraction` in
[0, 1], `radius` (0.4cs), `startangle` (π/2 radians), `clockwise` and `color`.
The full outline follows the fill unless `strokecolor` is set. Use
`strokewidth=0` to hide it. At zero only the outline remains.
"""
struct Sector end

"""
    Bar()

Draw a signed bar from the cell center. With `direction=:y`, `height=0.4`
points up and `width=0.6` spans 60% of the cell width. Use `:x` to point right
and swap the default units. Set `color`, `strokecolor` and `strokewidth` for
the body. The solid zero line has `baselinelength=0.86`, `baselinecolor=:gray45`
and `baselinewidth=1`. Use zero width to hide it or `baselinestyle=:dash`.
"""
struct Bar end

"""
    Lollipop()

Draw a signed stem and a marker with the same `height` and `direction` as
[`Bar`](@ref). The zero line defaults to `baselinestyle=:dash` and
`baselinelength=0.43`. Set `baselinecolor` or hide it with `baselinewidth=0`.
The solid stem uses `linewidth=2` and follows `color` unless `linecolor` is set.
The endpoint accepts `marker`, `dotsize` (0.14cs), `strokecolor` and `strokewidth`.
"""
struct Lollipop end

"""
    Dial()

Draw an open arc from `startangle=0` to `endangle=π`, a needle at `angle=π/2`
and a central dot. Angles are radians counterclockwise from positive x.
The needle length is `radius` (0.4cs) times `needleratio` (0.85). Use
`arccolor` and `arcwidth` for the arc, `linewidth` for the needle, `dotsize`
for the dot and `color` for both needle and dot.
"""
struct Dial end

const BuiltinGlyph = Union{Bubble,Tile,Marker,NumberGlyph,Sector,Bar,Lollipop,Dial}
