# TWBF v1.6, CC BY 4.0. See data/birds/SOURCE.txt for attribution and aggregation.
function bird_observations()
    dir = joinpath(@__DIR__, "data", "birds")
    table(file) = [split(line, '\t') for line in Iterators.drop(eachline(joinpath(dir, file)), 1)]
    species = table("species.tsv")
    sites = table("sites.tsv")
    for records in (species, sites)
        @assert all(parse(Int, r[1]) == k for (k, r) in enumerate(records))
    end
    rows = (sci=getindex.(species, 2), order=getindex.(species, 3), name=getindex.(species, 4))
    cols = (year=parse.(Int, getindex.(sites, 2)), name=getindex.(sites, 3),
            surveys=[Tuple(parse.(Int, r[4:7])) for r in sites])
    I, J = Int[], Int[]
    counts = (spring=Int[], summer=Int[], autumn=Int[], winter=Int[])
    for line in Iterators.drop(eachline(joinpath(dir, "counts.tsv")), 1)
        i, j, spring, summer, autumn, winter = parse.(Int, split(line, '\t'))
        push!(I, i)
        push!(J, j)
        for (k, v) in enumerate((spring, summer, autumn, winter))
            @assert 0 <= v <= cols.surveys[j][k]
            push!(counts[k], v)
        end
    end
    return I, J, counts, rows, cols
end
