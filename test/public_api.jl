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

    # Run both parts of the getting-started example together, as in a fresh REPL.
    path = joinpath(@__DIR__, "..", "README.md")
    blocks = [m[1] for m in eachmatch(r"```julia\r?\n(.*?)```"s, read(path, String))]
    @test length(blocks) == 2
    fig, p, xy = Base.include_string(@__MODULE__, join(blocks, "\n") * "\n(fig, p, xy)", path)
    @test cellat(p, xy).value == 5
    @test !isempty(Makie.colorbuffer(fig))
    deletematrix!(p)
end

end
