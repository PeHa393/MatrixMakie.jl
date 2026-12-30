@testset "4.2a Display regions, set operations and traversal" begin
    A, D, L = sixcells()
    fig, ax, p = matrixplot(D; layout=L)
    cb = matrixlegend(fig[1,2], p)
    for (mask, expected) in ((Upper,[2,4,3]), (Lower,[5]), (Diag,[6,1]),
            (Where(c -> c.i == c.j),[1,4]), (Upper | Diag,[6,2,1,4,3]),
            (Lower & Upper,Int[]), (!Where(_ -> missing),[6,5,2,1,4,3]),
            (Where(_ -> !missing),Int[]))
        Makie.update!(p; mask)
        @test [MatrixMakie.original_index(L, Tuple(pos)...) for pos in p.encoded[].cells] == expected
    end
    Makie.colorbuffer(fig)
    @test isempty(p.index_map[]) && cb.blockscene.visible[]
    @test ax.finallimits[] == Makie.Rect2f(0,0,5,2) && ax.xticks[][2] == ["3","1","2"]
    @test Tuple(cellcenter(p,1,1)) == (0.5,1.5)
    @test_throws "Bool or missing" matrixplot!(p; mask=Where(c -> 1))
    deletematrix!(p)

    _, _, q = matrixplot(ones(3,2); glyph=Bubble())
    for (mask, n) in ((Upper,1),(Diag,2),(Lower,3))
        Makie.update!(q; mask)
        @test length(q.index_map[]) == n
    end
    deletematrix!(q)

    _, R = correlation_example()
    calls, encodes = Ref(0), Ref(0)
    w = Where(c -> (calls[] += 1; true))
    _, _, p = matrixplot(R; glyph=Bubble(), mask=Diag & w,
                         encode=c -> (encodes[] += 1; (;)))
    @test length(p.index_map[]) == calls[] == encodes[] == 11
    for (mask,n,checks) in ((w & Diag,11,11), (Upper | Upper,55,0),
                              (Upper | Diag,66,0), (Upper & Lower,0,0),
                              ((Lower | Diag) & !Diag,55,0))
        calls[] = encodes[] = 0
        Makie.update!(p; mask)
        @test length(unique(p.index_map[])) == encodes[] == n && calls[] == checks
    end
    deletematrix!(p)
end

function significance_data()
    A, D, L = sixcells()
    P = [0.8 0.009 0.04; 0.05 0.0009 0.01]
    return MatrixData((value=A, p=P); colweights=D.colweights), L
end

@testset "4.2a Significance follows original data through permutations" begin
    D, L = significance_data()
    mask = Upper & Where(c -> c.data.p < 0.05)
    _, _, p = matrixplot(D; glyph=Bubble(), mask)
    @test p.index_map[] == [3,5,6]
    @test Tuple.(p.encoded[].cells) == [(1,2),(1,3),(2,3)]
    updatedata!(p => D; layout=L)
    @test p.index_map[] == [4,3]
    @test Tuple.(p.encoded[].cells) == [(1,3),(2,3)]
    D.matrices.p[1,2] = 0.05
    notifydata!(p, :p)
    @test p.index_map[] == [4]
    Makie.update!(p; mask=c -> c.row < c.col && c.data.p < 0.05)
    @test p.index_map[] == [4]
    deletematrix!(p)
end

@testset "4.2b B6 and E2 strength threshold, visibility and pixels" begin
    _, R = correlation_example()
    count = CountPreparation(0, 0)
    fig, ax, base = matrixplot(R; glyph=Bubble(), colormap=:RdBu,
        figure=(size=(600,550),), axis=(width=440, height=440,),
        encode=(size=Source(:value, abs) => Scale(sqrt; domain=(0,1),range=(0,0.8)),
                color=Source(:value,count) => Scale(domain=(-1,1))))
    hidedecorations!(ax)
    bar = matrixlegend(fig[1,2], base)
    frame() = copy(Makie.colorbuffer(fig; px_per_unit=1))
    plain = frame()
    initial = (count.calls, count.values, ax.scene.viewport[], bar.ticks[], copy(base.index_map[]))
    mask_for(t) = Upper & Where(c -> abs(c.value) >= t)
    stars = matrixplot!(base; glyph=Marker(:star5), mask=mask_for(0.70),
                        encode=(size=0.34, color=:white))
    many = [12,23,24,34,35,36,46,47,56,57,58,60,70,79,80,81,84,93,104,108,114]
    few = [12,23,24,35,56,58,79]
    x, y = Int.(ax.scene.viewport[].origin)
    for (t, visible, ids) in ((0.70,true,many),(0.80,true,few),(0.80,false,Int[]),
                              (0.80,true,few),(0.70,true,many))
        Makie.update!(stars; mask=mask_for(t), visible)
        img = frame()
        @test stars.index_map[] == ids
        @test visible ? only(stars.batch_indices[]) == ids : isempty(stars.batch_indices[])
        @test (count.calls,count.values,ax.scene.viewport[],bar.ticks[],base.index_map[]) == initial
        @test ax.scene.plots == [base,stars] && length(base.index_map[]) == 121
        if visible
            @test length(only(stars.plots)[1][]) == length(ids)
            for id in ids
                r, c = Tuple(CartesianIndices(R)[id])
                cy, cx = size(img,1)-y-440+40r-20, x+40c-20
                @test RGBf(img[cy,cx]) == RGBf(1,1,1) != RGBf(plain[cy,cx])
                img[cy-7:cy+7,cx-7:cx+7] .= plain[cy-7:cy+7,cx-7:cx+7]
            end
        end
        @test img == plain
    end
    deletematrix!(base)
end
