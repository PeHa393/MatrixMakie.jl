using Random, Statistics

# Simulate 48 dry and 48 wet sampling dates with different coverage per variable.
function lake_water()
    labels = ["Turb", "Chl a", "TP", "TN", "Temp", "DO", "EC", "SD"]
    rng = Xoshiro(202612)
    season = repeat([-1, 1]; inner=48)
    sediment, algae, air, nutrients = eachcol(randn(rng, 96, 4))
    noise() = randn(rng, 96)
    # Turbidity and chlorophyll rise together between seasons, but respond
    # to sediment in opposite directions within each season.
    readings = hcat(
        30 .+ 10season + 5sediment + 1.6noise(),
        33 .+ 11season - 4.5sediment + 3.4algae + 1.7noise(),
        68 .+ 14season + 11nutrients + 5sediment + 4algae + 4noise(),
        1.7 .+ 0.14season + 0.32nutrients + 0.08sediment + 0.13noise(),
        20 .+ 6season + 2.1air + noise(),
        8.4 .- 1.4season - 0.7air + 0.6algae + 0.22noise(),
        340 .- 48season + 24nutrients + 9sediment + 12noise(),
        2.1 .- 0.55season - 0.26sediment - 0.12algae + 0.1noise())
    observed = rand(rng, size(readings)...) .< [1 0.94 0.68 0.63 1 0.88 0.49 0.90]

    function pair(i, j)
        both = observed[:, i] .& observed[:, j]
        dry = both .& (season .== -1)
        wet = both .& (season .== 1)
        r(rows) = cor(readings[rows, i], readings[rows, j])
        return (value=r(both), dry=r(dry), wet=r(wet), nd=count(dry), nw=count(wet))
    end
    pairs = [pair(i, j) for i in eachindex(labels), j in eachindex(labels)]
    return labels, (value=getproperty.(pairs, :value), dry=getproperty.(pairs, :dry),
                    wet=getproperty.(pairs, :wet), nd=getproperty.(pairs, :nd),
                    nw=getproperty.(pairs, :nw))
end
