if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
    using CairoMakie
    include("phase6_common.jl")
end

function categories6()
    key = [1 2 3 1; 2 1 2 3; 3 2 1 2; 1 3 2 1]
    [(:ok,:conditional,:incompatible)[key[mod1(i,4),mod1(j,4)]] for i in 1:10,j in 1:15]
end

function strength6()
    kind = [(:promote,:inhibit,:both,:unknown,:none)[mod1(i+j-1,5)] for i in 1:10,j in 1:15]
    return (value=kind,strength=[i/10 for i in 1:10,j in 1:15])
end

function symbol6!(pen;shape,color,weight=3)
    if shape === :check
        Makie.lines!(pen,[(-0.24cs,0),( -0.06cs,-0.18cs),(0.25cs,0.22cs)];color,linewidth=weight)
    elseif shape === :triangle
        Makie.lines!(pen,[(0,0.26cs),(0.26cs,-0.20cs),(-0.26cs,-0.20cs),(0,0.26cs)];color,linewidth=weight)
    else
        Makie.linesegments!(pen,[(-0.2cs,-0.2cs),(0.2cs,0.2cs),(-0.2cs,0.2cs),(0.2cs,-0.2cs)];
                            color,linewidth=weight)
    end
end

function relation6!(pen;kind,size)
    if kind === :unknown
        Makie.text!(pen,0,0;text="?",fontsize=0.5cs,color=:gray35)
    else
        marker = kind === :promote ? :utriangle : kind === :inhibit ? :dtriangle : :diamond
        Makie.scatter!(pen,0,0;marker,markersize=size*cs,color=:midnightblue)
    end
end

function relation_chart(;strength=false)
    data = strength ? strength6() : (;value=categories6())
    D = MatrixData(data;rownames=string.("A",1:10),colnames=string.("B",1:15))
    if strength
        heading = "Relationships and strength"
        desc = "Up promotes, down inhibits, a diamond means both. Larger symbols show greater strength."
        mask = Where(c -> c.value !== :none)
        palette = Levels(:promote=>:honeydew2,:inhibit=>:mistyrose,:both=>:lavender,:unknown=>:gray94)
        glyph = relation6!
        encode = (kind=c -> c.value,size=:strength=>Scale(domain=(0,1),range=(0.15,0.8)))
        names = ["Promotes","Inhibits","Both","Unknown (?)"]
    else
        heading = "Compatibility between entities"
        desc = "Each symbol and its background describe the same pair of entities."
        mask = nothing
        palette = Levels(:ok=>:honeydew2,:conditional=>:cornsilk,:incompatible=>:mistyrose)
        glyph = symbol6!
        encode = (shape=:value=>Levels(:ok=>:check,:conditional=>:triangle,:incompatible=>:cross),
                  color=:value=>Levels(:ok=>:seagreen4,:conditional=>:darkgoldenrod3,:incompatible=>:firebrick3))
        names = ["Compatible","Conditional","Incompatible"]
    end
    axis = panel(heading,desc,780,520)
    f,a,p = matrixplot(D;glyph=Tile(),encode=(color=:value=>palette,),mask,axis,
                        figure=page6(1100,695),gridvisible=true,gridcolor=:white,gridwidth=2)
    top = matrixplot!(p;glyph,encode,mask)
    key = matrixlegend(f[1,2],p;channel=:color,title="Relationship",labels=names,cellsize=36)
    strength && (a.xlabel = "A blank cell means no relationship.")
    return f,a,p,top,key,D
end

if abspath(PROGRAM_FILE) == @__FILE__
    f,a,p,top,key,D = relation_chart()
    save6(f,"d3")
    D.value[1,1] = :incompatible
    updatedata!(p=>D;layout=MatrixLayout(D;colperm=15:-1:1))
    Makie.update!(top;style=(glyph=(weight=4,),))
    save6(f,"d3-changed")
    save6(first(relation_chart(;strength=true)),"d3-strength")
end
