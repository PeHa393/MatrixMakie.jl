module PublicAPI

using Test, MatrixMakie
import Makie

@testset "D12 Public API and README" begin
    for name in names(MatrixMakie)
        @test isdefined(MatrixMakie, name) && Base.Docs.hasdoc(MatrixMakie, name)
    end
    for name in (:resolve, :prepare, :domain, :outputrange, :get_ticks, :get_ticklabels)
        @test Base.ispublic(MatrixMakie, name) && !Base.isexported(MatrixMakie, name)
    end

    path = joinpath(@__DIR__, "..", "README.md")
    quickstart = split(read(path, String), r"^## Quick start\r?$"m)[2]
    section = first(split(quickstart, r"^## "m; limit=2))
    code = only(eachmatch(r"```julia\r?\n(.*?)```"s, section))[1]
    fig, p, key = Base.include_string(@__MODULE__, code * "\n(fig, p, key)", path)
    @test cellat(p, cellcenter(p, 1, 2)).value == 0.75
    @test !key.arrangement.vertical && length(key.entries) == 9
    @test !isempty(Makie.colorbuffer(fig))
    deletematrix!(p)
end

end
