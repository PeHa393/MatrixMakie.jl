"""A Makie marker with scalar or two-component size, and rotation in radians."""
struct Marker{T}
    shape::T
end

defaults(m::Marker) = (; defaults(Bubble())..., marker=m.shape, rotation=0)

function draw!(pen, ::Marker, params)
    size = params.size
    d = size isa Union{Tuple,AbstractVector} ? map(x -> resolve(x, pen, cs), size) : resolve(size, pen, cs)
    Makie.scatter!(pen, 0, 0; marker=params.marker, markersize=d, rotation=params.rotation, color=params.color,
                   strokecolor=get(params,:strokecolor,:black), strokewidth=get(params,:strokewidth,0))
end

legend_channel(::Marker, ::Val{:shapes}) = :marker
preset_parameter(::Marker, name) = name === :markersize ? :size : name
