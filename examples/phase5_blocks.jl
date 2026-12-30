using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
using CairoMakie, MatrixMakie
import Makie
include("phase5_common.jl")

D = correlations()
blocks = MatrixLayout(D; rowgroups=:group,colgroups=:group)
gaps = MatrixLayout(D;rowgroups=:group,colgroups=:group,rowgap=[0.5,0.25,0.75],colgap=[0.2,0.8,0.4])
f,ax,p = matrixplot(D; layout=blocks, gridvisible=true, blockvisible=true, gridcolor=:gray82,
    blockwidth=2, colormap=:RdBu, legend=Makie.automatic, figure=(size=(800,755),figure_padding=26),
    axis=(;tickstyle...,xaxisposition=:top,aspect=DataAspect(),xautolimitmargin=(0.004,0.004),
           yautolimitmargin=(0.004,0.004),title="Contiguous groups",titlealign=:left))
hidespines!(ax)
save5(f,"c3")
matrixgrid!(p;blockwidth=3)
matrixgrid!(p;blockvisible=false)
@assert matrixlayout(p) === blocks
matrixgrid!(p;blockvisible=true,blockwidth=2)
updatedata!(p=>D;layout=gaps)
ax.title = "Variable gaps between groups"
@assert cellat(p,3.1,2) === nothing
save5(f,"c4")
band = Where(c -> abs(c.row-c.col) <= 1)
same = Where(c -> c.rowgroup == c.colgroup)
custom = Where(c -> (c.row,c.col) in ((1,11),(4,2),(8,9)))
strong = Upper & same & Where(c -> abs(c.value) >= 0.70)
for (mask, name, title) in ((band,"c7-band","Diagonal band"),(same,"c7-group","Matching groups"),
                             (custom,"c7-custom","Three selected pairs"),(strong,"c7-mixed","Same group, upper triangle, |r| ≥ 0.70"),
                             (Where(_ -> false),"e7-empty","No cells selected"))
    ax.title = title
    Makie.update!(p;mask)
    save5(f,name)
end
Makie.update!(p;mask=nothing)
updatedata!(p=>D;layout=blocks)
@assert cellat(p,3.1,2).col == 4
Makie.colorbuffer(f)
