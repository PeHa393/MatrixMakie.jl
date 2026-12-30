module Phase6
using Test, CairoMakie, SparseArrays
include("../examples/phase6_common.jl")
include("../examples/phase6_intervals.jl")
include("../examples/phase6_flow.jl")
include("../examples/phase6_shapes.jl")
include("../examples/phase6_weighted.jl")
include("../examples/phase6_dial.jl")
include("../examples/phase6_relations.jl")
include("../examples/phase6_scales.jl")
const MM = MatrixMakie
render6(f) = Makie.colorbuffer(f;px_per_unit=1)

include("intervals.jl")
include("flow.jl")
include("local_geometry.jl")
include("grouped_scales.jl")
include("shared_scales.jl")
include("styles.jl")
include("relations.jl")
end
