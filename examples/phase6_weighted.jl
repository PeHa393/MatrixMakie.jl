if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
    using CairoMakie
    include("phase6_common.jl")
    include("phase6_shapes.jl")
end

function weighted6()
    D = MatrixData(R;rownames=labels,colnames=labels,
        rowweights=[1,2,1,2,1,1,2,1,2,1,1],colweights=[2,1,1,1,2,1,1,2,1,2,1])
    return D,MatrixLayout(D)
end

function weighted_chart(D,L,bubbles,w,h)
    title = bubbles ? "Area relative to the short side" : "Bars relative to cell width and height"
    axis = panel(title,"Blue is positive. Red is negative. Both axes use weights of 1 or 2.",w,h;rotate=true)
    encode = bubbles ? (size=bubble_area.size,color=sign6) : signed6
    matrixplot(D;layout=L,glyph=bubbles ? Bubble() : bar6!,encode,axis,cells6...,
               figure=page6(max(w+120,580),h+196))
end

if abspath(PROGRAM_FILE) == @__FILE__
    D,L = weighted6()
    for (name,w,h) in (("wide",600,360),("tall",360,600)), bubbles in (true,false)
        save6(first(weighted_chart(D,L,bubbles,w,h)),(bubbles ? "c1-" : "c2-")*name)
    end
end
