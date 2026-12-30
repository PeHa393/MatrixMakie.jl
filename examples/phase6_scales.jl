if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
    using CairoMakie
    include("phase6_common.jl")
end

function grouped6()
    MatrixData([1 2 3 4;100 200 300 400;5 6 7 8];rowdata=(group=[:A,:B,:A],),
               coldata=(group=[:X,:Y,:X,:Y],))
end

function group_chart()
    D = grouped6()
    L = MatrixLayout(D;rowgroups=:group,colgroups=:group)
    f,a,p = matrixplot(D;layout=L,glyph=Bubble(),encode=(size=:value=>Scale(by=:row,range=(0.2,1)),),
        axis=panel("Row scales","Equal diameters can represent different raw values.",400,270),
        figure=page6(920,470),cells6...)
    for (i,group) in enumerate((nothing,1,2,3))
        matrixlegend(f[1,i+1],p;channel=:size,group,cellsize=38)
    end
    return f
end

function shared_chart()
    en = (color=:value=>Scale(share=:s),)
    f,a,p = matrixplot([1 4];glyph=Bubble(),encode=en,figure=page6(770,385),
                       axis=panel("A shared color domain","Circles show 1 and 4. Squares add −2 and 8.",480,190),cells6...)
    cb = matrixlegend(f[1,2],p;title="Input")
    return f,a,p,cb
end

function stroke_chart()
    D = MatrixData(value=[1 2 3;3 2 1],p=[1e-6 1e-3 1;1 1e-3 1e-6])
    encode = (color=:value=>Scale(),strokecolor=:p=>Scale(log10;domain=(1e-6,1),range=(1,0)),
              strokewidth=8,size=0.62)
    f,a,p = matrixplot(D;glyph=Bubble(),encode,colormap=(color=:viridis,strokecolor=:plasma),
                        axis=panel("Fill and outline","The outline uses a reversed log scale.",450,300),
                        figure=page6(920,480))
    fill = matrixlegend(f[1,2],p;title="Value")
    stroke = matrixlegend(f[1,3],p;channel=:strokecolor,title="p")
    return f,a,p,fill,stroke
end

if abspath(PROGRAM_FILE) == @__FILE__
    save6(group_chart(),"groups")
    f,a,p,cb = shared_chart()
    save6(f,"shared-before")
    q = matrixplot!(p,[-2 8];glyph=Marker(:rect),encode=(size=0.25,color=:value=>Scale(share=:s)))
    save6(f,"shared-added")
    delete!(a,q)
    save6(f,"shared-deleted")
    f,a,p,fillbar,stroke = stroke_chart()
    save6(f,"stroke")
    Makie.update!(p;colormap=(color=:viridis,strokecolor=:coolwarm))
    save6(f,"stroke-updated")
end
