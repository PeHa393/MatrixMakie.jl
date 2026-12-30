function gap_fixture()
    A = reshape(1:12, 3, 4)
    D = MatrixData(A; rowdata=(group=[:B,:A,:A], area=[2,1,3]),
        coldata=(group=[:Y,:X,:Y,:X],), rowweights=[1,2,1], colweights=[1.5,1,0.5,2])
    order = (rowperm=[3,1,2], colperm=[2,4,1,3], rowgroups=:group, colgroups=:group)
    L0 = MatrixLayout(D; order..., rowgap=[0.25,0.75], colgap=[0.5])
    return D, order, L0
end
