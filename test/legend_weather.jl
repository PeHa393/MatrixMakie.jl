module LegendWeather

using Test
include("../docs/tutorials/cases/interaction/picking.jl")

function capture(name)
    image = Makie.colorbuffer(fig; px_per_unit=1)
    @test size(image) == (775, 1220)
    haskey(ENV, "M1_RUN") && save(joinpath(ENV["M1_RUN"], name * ".png"), fig; px_per_unit=1)
end

@testset "M1 coastal wind" begin
    ctx = heat.context[]
    bar = only(heat.matrix_legends[]).value
    compass = only(arrows.matrix_legends[]).value
    axes = (compass.axis, gustkey.axis, rainkey.axis)
    @test allunique(axes) && all(a -> a.parent === fig, axes)
    @test length(ctx.layers) == 4 && size(w.speed) == (7,12)
    @test only(filter(x -> x isa Colorbar, fig.content)) === bar
    @test bar.ticks[][2] == string.(1:2:13) && bar.ticks[][1] ≈ collect(0:1/6:1)
    @test [e.params.angle for e in compass.entries] == deg2rad.([90,0,-90,180])
    @test all(e -> e.params.color == "#075672", compass.entries)
    @test only(rainkey.entries).label == "Rain"
    @test length(rainkey.axis.scene.plots) == 2
    @test length(gustkey.axis.scene.plots) == 1
    fixed = compass.entries, rainkey.entries
    content = copy(fig.content)
    rain = drops.binding[]
    id = CartesianIndex(3,8)
    for (t, n, name) in ((16,6,"wind-16"), (19,1,"wind-19"), (16,6,"wind-restored"))
        set_close_to!(cutoff, t)
        @test cutoff.value[] == t && threshold_line[1][] == [t]
        @test only(gustkey.entries).label == "Gust ≥ $t m/s"
        @test gustkey.axis.yticks[][2] == ["Gust ≥ $t m/s"]
        @test caption.text[] == "Orange ring: gust ≥ $t m/s"
        @test length(rings.encoded[].cells) == n && (id in rings.encoded[].cells) == (t == 16)
        @test length(drops.encoded[].cells) == 12 && id in drops.encoded[].cells
        @test (compass.entries, rainkey.entries) === fixed && fig.content == content
        readout.text = report(cellat(heat, cellcenter(heat,3,8)))
        capture(name)
    end
    @test Tuple(compass.axis.scene.viewport[].widths) == (166,166)
    @test ax.scene.viewport[].origin[1] == detail.scene.viewport[].origin[1]
    @test ax.scene.viewport[].widths[1] == detail.scene.viewport[].widths[1]
    updatedata!(heat => day; layout=first_pier)
    xlims!(ax, x.lo[][4], x.hi[][11])
    c = cellat(heat, cellcenter(heat,3,8; index=:original))
    @test (c.i,c.j,c.row,c.col) == (3,8,1,8)
    @test (c.value,c.data.gust,c.rowname,c.colname) == (10.5,18.2,"East Pier","14:00")
    shown = CartesianIndex(c.row,c.col)
    original_id = LinearIndices(w.speed)[id]
    @test shown in rings.encoded[].cells && original_id in rings.index_map[]
    updatedata!(heat; gust=preliminary)
    readout.text = report(cellat(heat, cellcenter(heat,1,8)))
    @test !(shown in rings.encoded[].cells) && shown in drops.encoded[].cells
    @test !(original_id in rings.index_map[]) && original_id in drops.index_map[]
    @test drops.binding[] === rain && cellat(drops,cellcenter(heat,1,8)).value == 3.1
    @test gusts[][8] == 15.6 && only(gustkey.entries).label == "Gust ≥ 16 m/s"
    @test ax.finallimits[].widths[1] ≈ detail.finallimits[].widths[1] ≈ 8
    capture("wind-reordered")
    updatedata!(heat => day; layout=original)
    xlims!(ax, x.limits[]...)
    @test gusts[][8] == 18.2 && id in rings.encoded[].cells
    @test ax.finallimits[].widths[1] ≈ detail.finallimits[].widths[1] ≈ 12
    foreach(off, (slider_listener, hover_listener, click_listener))
    delete!(ax, rings)
    @test isnothing(gustkey.axis.parent) && length(fig.content) == length(content)-1
    notifydata!(arrows,drops)
    @test length(compass.axis.scene.plots) == 6 && length(rainkey.axis.scene.plots) == 2
    deletematrix!(heat)
    @test all(a -> isnothing(a.parent), axes) && isnothing(bar.parent)
    @test isempty(ctx.layers) && isempty(ctx.picks) && isempty(ctx.margins)
    @test isempty(ax.scene.plots) && length(fig.content) == length(content)-4
end

end
