"""Draw the `text` channel at the cell center. Numeric font sizes are in logical pixels."""
struct NumberGlyph end

defaults(::NumberGlyph) = (text="", fontsize=14, align=(:center, :center), color=:black)

draw!(pen, ::NumberGlyph, params) = Makie.text!(pen, 0, 0; params...)

legend_channel(::NumberGlyph, ::Val{:grades}) = :text
