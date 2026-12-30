using MatrixMakie
import Makie
include("phase5_common.jl")

save6(f,name) = save4(f,name;prefix="phase6")
function panel(title, subtitle, width, height; rotate=false)
    return (; tickstyle..., width, height, title, subtitle, titlealign=:left,
            titlesize=22, subtitlesize=14, subtitlecolor=:gray35, titlegap=12,
            xticklabelrotation=rotate ? π/2 : 0, xaxisposition=:top)
end
cells6 = (gridvisible=true, gridcolor=:gray85, gridwidth=0.75)
page6(w,h) = (size=(w,h),figure_padding=28)

function intervals6()
    M = [2i+j-12 for i in 1:7,j in 1:10]
    L, U = M .- 4, Matrix{Union{Missing,Int}}(M .+ 3)
    L[4,5], U[4,5] = -6,8
    return MatrixData((value=M,lower=L,upper=U))
end

flow6() = [i+2j+(i==j ? 12 : 0) for i in 1:8,j in 1:12]
control6() = [100i+j for i in 1:8,j in 1:12]
flowdata(F) = MatrixData(F;rowdata=(total=vec(sum(F;dims=2)),name=string.("R",1:8)),
    coldata=(total=vec(sum(F;dims=1)),name=string.("I",1:12)),
    rowweights=:total,colweights=:total,rownames=:name,colnames=:name)
