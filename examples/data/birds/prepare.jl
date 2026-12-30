# Taiwan Wild Bird Federation, Lin MM, Chen WJ, Lin DL, Ko CJ, Lin RS, Ding TS (2018).
# Taiwan Wild Bird Federation Bird Records Database, v1.6. Taiwan Endemic Species Research Institute.
# https://ipt.taibif.tw/resource?r=cwbfbrd&v=1.6
# Data © Taiwan Biodiversity Research Institute. CC BY 4.0 https://creativecommons.org/licenses/by/4.0/
# Derived data: complete 2005–2007 checklists aggregated by year, reported locality, season and species.

# Unzip https://ipt.taibif.tw/archive.do?r=cwbfbrd&v=1.6 first.
# Run julia --project=. examples/data/birds/prepare.jl <directory containing event.txt and occurrence.txt>.
using Pkg
Pkg.activate(joinpath(@__DIR__, "..", "..", ".."))

function prepare_bird_tables(source)
    events = Dict{String,Tuple{Int,String,Int}}()
    totals = Dict{Tuple{Int,String},Vector{Int}}()
    open(joinpath(source, "event.txt")) do io
        @assert split(readline(io), '\t')[[2, 3, 10, 11, 15]] ==
            ["dynamicProperties", "eventID", "year", "month", "verbatimLocality"]
        for line in eachline(io)
            f = split(line, '\t')
            @assert length(f) == 19
            f[2] == "All observations reported" || continue
            y = parse(Int, f[10])
            y in 2005:2007 || continue
            loc = replace(strip(f[15]), r"[,， ]*(?:NULL)?[,， ]*$" => "")
            month = parse(Int, f[11])
            @assert !isempty(loc) && month in 1:12 && !haskey(events, f[3])
            # Group January, February and December within the same calendar year.
            k = month in 3:5 ? 1 : month in 6:8 ? 2 : month in 9:11 ? 3 : 4
            events[f[3]] = (y, loc, k)
            get!(() -> zeros(Int, 4), totals, (y, loc))[k] += 1
        end
    end
    @assert length(events) == 14305 && length(totals) == 4624
    sites = sort(collect(keys(totals)); by=x -> (x[1], -sum(totals[x]), x[2]))
    siteid = Dict(x => j for (j, x) in enumerate(sites))
    names = Dict{String,Tuple{String,Set{String}}}()
    counts = Dict{Tuple{String,Int},Vector{Int}}()
    seen = Set{Tuple{String,String}}()
    open(joinpath(source, "occurrence.txt")) do io
        @assert split(readline(io), '\t')[[7, 9, 10, 12, 13]] ==
            ["eventID", "scientificName", "order", "verbatimTaxonRank", "vernacularName"]
        n = 0
        for line in eachline(io)
            n += 1
            f = split(line, '\t')
            @assert length(f) == 13
            f[12] == "species" && haskey(events, f[7]) || continue
            sci = f[9]
            @assert !(sci in ("", "NA"))
            order, labels = get!(() -> (f[10], Set{String}()), names, sci)
            @assert f[10] == order
            push!(labels, first(split(f[13])))
            (f[7], sci) in seen && continue
            push!(seen, (f[7], sci))
            y, loc, k = events[f[7]]
            j = siteid[y, loc]
            get!(() -> zeros(Int, 4), counts, (sci, j))[k] += 1
        end
        @assert n == 1853589
    end
    species = sort(collect(keys(names)); by=s -> (names[s][1], s))
    rowid = Dict(s => i for (i, s) in enumerate(species))
    @assert (length(species), length(counts), length(seen)) == (486, 108995, 239764)
    @assert sum(sum, values(counts)) == length(seen)
    @assert all(all(v .<= totals[sites[j]]) for ((_, j), v) in counts)
    open(joinpath(@__DIR__, "sites.tsv"), "w") do io
        println(io, "j\tyear\tlocality\tspring\tsummer\tautumn\twinter")
        for (j, site) in enumerate(sites)
            println(io, join((j, site..., totals[site]...), '\t'))
        end
    end
    open(joinpath(@__DIR__, "species.tsv"), "w") do io
        println(io, "i\tscientificName\torder\tlabel")
        for (i, s) in enumerate(species)
            order, labels = names[s]
            println(io, join((i, s, order, join(sort(collect(labels)), "/")), '\t'))
        end
    end
    open(joinpath(@__DIR__, "counts.tsv"), "w") do io
        println(io, "i\tj\tspring\tsummer\tautumn\twinter")
        for (s, j) in sort(collect(keys(counts)); by=x -> (x[2], rowid[x[1]]))
            println(io, join((rowid[s], j, counts[s, j]...), '\t'))
        end
    end
end

prepare_bird_tables(only(ARGS))
