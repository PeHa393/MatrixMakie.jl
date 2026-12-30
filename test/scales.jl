using SparseArrays
using MatrixMakie: prepare, domain, outputrange

@testset "3.1a Linear scales and derived values" begin
    A, D, L = sixcells()
    s = prepare(Scale(identity), Source(:value), D.value)
    @test domain(s) == (1, 6)
    @test outputrange(s) == MatrixMakie.colorrange(s) == (0, 1)
    @test s.(1:6) ≈ [0, 0.2, 0.4, 0.6, 0.8, 1]
    @test s.(A[L.y.perm, L.x.perm]) ≈ [1 0.6 0.8; 0.4 0 0.2]
    values = [1, 4, 9]
    @test domain(prepare(Scale(domain=(0, nothing)), values)) == (0, 9)
    @test domain(prepare(Scale(domain=(nothing, 10)), values)) == (1, 10)
    @test_throws ArgumentError prepare(Scale(domain=(10, nothing)), values)
    @test_throws ArgumentError prepare(Scale(domain=(2, 1)), [])
    @test_throws ArgumentError Scale(domain=(NaN, nothing))
    @test_throws ArgumentError Scale(range=(0, Inf))
    @test_throws ArgumentError Scale(range=(1,))
    @test_throws ArgumentError Scale(outside=:skip)
    @test_throws ArgumentError Source(:p; scope=:visible)
    @test prepare(Scale(sqrt), values).(values) ≈ [0, 0.5, 1]

    for (bounds, t) in (((nothing, nothing), 0.5), ((4, 4), 0.5),
                        ((4, nothing), 0), ((nothing, 4), 1))
        @test prepare(Scale(domain=bounds), [4])(4) == t
        @test prepare(Scale(domain=bounds, range=(1, -1)), [4])(4) == 1 - 2t
    end
    @test prepare(Scale(), [-0.0, 0.0])(0) == 0.5
    @test prepare(Scale(), [typemin(Int), typemax(Int)])(0) == 0.5
    @test prepare(Scale(), [-1e308, 1e308])(0) == 0.5
    @test prepare(Scale(range=(0x08, 0x04)), [1, 3])(2) == 6
    @test prepare(Scale(outside=:extend), UInt64[2, 4])(UInt64(1)) == -0.5
    @test prepare(Scale(), [typemax(Int)-2, typemax(Int)])(typemax(Int)-1) == 0.5
    bad = [missing, NaN, -Inf, Inf]
    for bounds in ((nothing, nothing), (0, nothing), (nothing, 1))
        empty = prepare(Scale(domain=bounds), bad)
        @test isnothing(domain(empty)) && ismissing(empty(1))
    end
    fixed = Scale(domain=(1, 6), range=(1, -1))
    rev = prepare(fixed, bad)
    @test domain(rev) == (1, 6) && outputrange(rev) == (1, -1)
    @test MatrixMakie.colorrange(rev) == (-1, 1)
    @test rev.([1, 4, 6]) ≈ [1, -0.2, -1]
    @test all(ismissing, rev.(bad))
    @test rev.([-1, 7]) == [1, -1]
    @test prepare(Scale(outside=:extend), values).([-1, 11]) ≈ [-0.25, 1.25]
    @test_throws DomainError prepare(Scale(outside=:error), values)(0)

    seen = Int[]
    src = Source(:p, x -> (push!(seen, x); abs(x)))
    P = [-2 4 missing; Inf NaN -Inf]
    @test domain(prepare(Scale(), src, P)) == (2, 4)
    @test seen == [-2, 4]
    @test all(ismissing, src.(bad)) && seen == [-2, 4]
    @test domain(prepare(Scale(), Source(:p, x -> x < 0 ? Inf : x), P)) == (4, 4)
    fail = Source(:p, x -> error("transform failed"))
    @test_throws "transform failed" prepare(Scale(), fail, P)
    @test domain(prepare(fixed, fail, P)) == (1, 6)
end

function sparsecells()
    S = sparse([1, 2, 1, 2], [1, 1, 2, 2], [2, 5, 10, 0], 2, 3)
    return S, dropzeros!(copy(S))
end

@testset "3.1b CSC extrema and zero scope" begin
    S, T = sparsecells()
    @test isequal(S, T) && nnz(S) == 4 && nnz(T) == 3
    @test MatrixData(S).value === S
    bounds(A, scope=:all, g=identity) = domain(prepare(Scale(), Source(:value, g; scope), A))
    for A in (S, T, Matrix(S))
        @test bounds(A) == (0, 10)
        @test bounds(A, :stored) == (A === T ? (2, 10) : (0, 10))
        @test bounds(A, :nonzero) == (2, 10)
        @test bounds(A, :nonzero, x -> x + 1) == (3, 11)
    end
    @test bounds(sparse([1 2 3; 4 5 6])) == (1, 6)
    @test bounds(sparse([NaN 2 Inf; 3 4 5])) == (2, 5)
    @test isnothing(bounds(sparse(fill(NaN, 2, 3))))
    Z = spzeros(2, 3)
    @test bounds(Z) == (0, 0)
    @test isnothing(bounds(Z, :stored)) && isnothing(bounds(Z, :nonzero))
    seen = Int[]
    @test bounds(T, :all, x -> (push!(seen, x); x + 1)) == (1, 11)
    @test seen == [2, 5, 10, 0]
    @test nnz(S) == 4 && nnz(T) == 3
end

@testset "4.1b Transformed endpoints, invalid values and sparse zeros" begin
    area = Scale(sqrt; domain=(0, nothing), range=(0, 0.8))
    @test_throws ArgumentError Scale(123)
    @test prepare(area, [1, 4, 9]).([1, 4, 9]) .* 60 ≈ [16, 32, 48]
    @test prepare(area, [0, 0])(0) == 0
    @test prepare(area, [4, 4])(4) == 0.8
    @test prepare(Scale(sqrt), [4, 4])(4) == 0.5
    @test prepare(area, Source(:value, abs), [-9 4 1])(4) ≈ 0.8 * 2/3
    @test prepare(Scale(x -> -sqrt(x); outside=:extend), [1, 9])(16) == 1.5
    @test_throws ArgumentError prepare(Scale(abs), [-1, 1])
    @test_throws DomainError prepare(Scale(x -> x == 1 ? Inf : x), [0, 2])(1)
    for (f, bad) in ((sqrt, -1), (log10, 0), (log10, -1))
        @test_throws DomainError prepare(Scale(f; domain=(bad, nothing)), [missing])
        @test_throws DomainError prepare(Scale(f; domain=(bad, 9)), [1])
        fixed = prepare(Scale(f; domain=(1, 9)), Source(:value, error), [1])
        @test_throws DomainError fixed(bad)
        @test fixed.([0.5, 10]) == [0, 1]
        @test all(ismissing, fixed.([Inf, -Inf, NaN, missing]))
    end
    _, A = sparsecells()
    @test_throws DomainError prepare(Scale(log10), Source(:value), A)
    logscale = prepare(Scale(log10), Source(:value; scope=:nonzero), A)
    @test domain(logscale) == (2, 10)
    @test_throws DomainError logscale(A[1, 3])
    wide = [big"1e-1000", big"1e1000"]
    ticks = MatrixMakie.scale_ticks(prepare(Scale(log10), wide), wide)
    @test all(x -> 0 < x < Inf, ticks) && issorted(ticks)
end

@testset "4.1c Category order, sign and bin boundaries" begin
    categories = Levels(:b => (size=0.2,), :a => (color=:red,))
    @test categories.levels == (:b, :a)
    @test categories(Source(:kind)(:a)) == (color=:red,)
    @test Levels("x" => 1, "y" => 2)("x") == 1
    @test Levels((1,missing) => :x)((1,missing)) == :x
    @test_throws ArgumentError categories(:c)
    @test_throws ArgumentError Levels(-0.0 => :down, 0 => :up)
    shape = Levels(-1 => :down, 0 => :circle, 1 => :up)
    @test shape(sign(-0.0)) == shape(0) == :circle
    thresholds = [0.0, 0.001, 0.01, 0.05, 0.70, 0.80]
    bins = Bins(thresholds, 1:7)
    for (i, t) in enumerate(thresholds)
        @test bins.([prevfloat(t), t, nextfloat(t)]) == [i, i+1, i+1]
    end
    @test bins(-0.0) == bins(0) == 2
    for bad in (missing, Inf, -Inf, NaN)
        @test ismissing(categories(bad)) && ismissing(bins(bad))
    end
    for bad in ([1,1], [1,0], [-0.0,0.0], [0,Inf], [NaN,1], [0,missing])
        @test_throws ArgumentError Bins(bad, [:a, :b, :c])
    end
    @test_throws ArgumentError Bins([1, 2], ["a", "b"])
    @test_throws ArgumentError Bins([1], "甲乙")
    @test Bins([1], ("甲", "乙"))(2) == "乙"
    @test_throws ArgumentError bins(:a)
    @test_throws ArgumentError prepare(Scale(), Source(:kind), [:a :b; :b :a])
end
