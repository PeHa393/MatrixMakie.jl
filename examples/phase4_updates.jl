using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
include("phase4_regions.jl")

# Keep an unrelated line on the same Axis throughout E4.
fig, ax = panel("Removing and restoring layers", "The dashed reference line belongs to the Axis."; grid=false)
lines!(ax, [0, 11], [0, 11]; color=:gray65, linestyle=:dash)
bubbles, digits, names = mixed!(fig, ax)
save4(fig, "e4-before")
delete!(ax, bubbles)
save4(fig, "e4-deleted")
again = matrixplot!(digits, upper_bubbles)
Makie.colorbuffer(fig)
delete!(ax, again)
again = matrixplot!(names, upper_bubbles)
save4(fig, "e4-added")
updatedata!(digits, copy(R))
Makie.colorbuffer(fig)
delete!(ax, again)
delete!(ax, digits)
delete!(ax, names)
save4(fig, "e4-clean")

# E6 uses a fresh matrix and keeps the colorbar attached to the numbers.
fig, ax = panel("Shared correlation scale", "Color links each bubble to the matching number across the diagonal.")
bubbles, digits, names = mixed!(fig, ax; fontsize=12)
save4(fig, "e6-before")
for layer in (bubbles, digits)
    Makie.update!(layer; colormap=:viridis)
end
save4(fig, "e6-palette")
Makie.update!(digits; style=(glyph=(fontsize=16,),))
save4(fig, "e6-font")
for layer in (bubbles, digits)
    Makie.update!(layer; colormap=:RdBu)
end
Makie.update!(digits; style=(glyph=(fontsize=12,),))
Makie.colorbuffer(fig)
delete!(ax, digits)
