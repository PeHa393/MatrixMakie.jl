include("phase4_common.jl")

save5(fig, name) = save4(fig, name; prefix="phase5")
labels, R = correlation_example()
q4 = [2,3,6,4,11,7,10,9,5,8,1]
q5 = [10,9,5,1,8,7,6,3,2,4,11]
groups = collect("AAABBBBAACC")
weights = [1.0,1.5,2,1,1.5,2,1,1.5,2,1,1.5]
function correlations(weighted=false)
    fields() = (name=copy(labels), group=copy(groups), datatype=iseven.(1:11), importance=copy(weights))
    attrs = weighted ? (rowweights=:importance, colweights=:importance) : (;)
    return MatrixData(R;rowdata=fields(),coldata=fields(),rownames=:name,colnames=:name,attrs...)
end
ordered(D; kwargs...) = MatrixLayout(D;rowperm=q5,colperm=q4,kwargs...)
gapped(D) = ordered(D;rowgroups=:group,colgroups=:group,rowgap=0.3,colgap=0.5)
bubble_area = (size=Source(:value,abs) => Scale(sqrt;domain=(0,1),range=(0,0.8)),color=corr.color)
tickstyle = (xticksvisible=false,yticksvisible=false,xgridvisible=false,ygridvisible=false,
             xticklabelrotation=π/2,xticklabelsize=16,yticklabelsize=16)
