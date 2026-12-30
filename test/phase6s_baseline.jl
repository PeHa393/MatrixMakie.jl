if abspath(PROGRAM_FILE) == @__FILE__
    using CairoMakie, Test
    include("../examples/phase6s_paths.jl")
end

# Frozen 6.2 sector construction, including the old minimum of three segments.
function legacy6!(pen;r,color,error=0.45)
    iszero(r) && return
    radius=0.4pen.cs
    angle=2π*abs(r)
    n=max(3,ceil(Int,angle/(2acos(1-error/max(1,radius)))))
    arc=[radius .* sincos(t) for t in range(0,angle;length=n+1)]
    abs(r)==1 ? pop!(arc) : pushfirst!(arc,(0.,0.))
    Makie.poly!(pen,arc;color)
end

dense6!(pen;kwargs...) = legacy6!(pen;error=0.05,kwargs...)

if abspath(PROGRAM_FILE) == @__FILE__
    for (w,h,n) in ((638,660,16),(924,484,14)), (glyph,name) in ((legacy6!,"old"),(dense6!,"dense"))
        f,a,p=shape_chart(glyph;w,h)
        png=repr(MIME"image/png"(),f)
        suffix=w==638 ? "" : "-wide"
        local b=only(p.batches[])
        println(name,suffix," viewport=",a.scene.viewport[]," circle=",count(==(1),b.vertices),
                " vertices=",length(b.vertices)," faces=",length(b.faces))
        if glyph===legacy6!
            @test count(==(1),b.vertices)==n
            @test png==read(joinpath(@__DIR__,"../notebooks/plan/figure/phase6-b1$suffix.png"))
        end
        save4(f,"b1-$name$suffix";prefix="phase6s")
    end
    b=MatrixMakie.legend_pen(58,60)
    bar6!(b;r=-0.7,color=:red)
    @test b.batches[1].bounds[1].widths ≈ Vec2d(34.8,16.8) atol=0.001
    @test only(b.batches[2].widths)==1
    d=MatrixMakie.legend_pen(60,60)
    dial6!(d;angle=π/2)
    @test d.batches[1].positions ≈ [Point2d(24cos(t),24sin(t)) for t in range(0,π;length=37)]
    @test last(d.batches[2].positions) ≈ Point2d(0,20.4)
end

if abspath(PROGRAM_FILE)==(@__FILE__) && "--detail" in ARGS
    # Same viewport and projected radii, shown at 6 physical pixels per logical unit.
    function detail6s()
        native(pen;r,color)=scatter!(pen,0,0;marker=Circle,markersize=0.8cs,color)
        f=Figure(size=(380,190),figure_padding=10)
        for (i,(w,h)) in enumerate(((58,60),(84,44)))
            for (j,(g,label)) in enumerate(zip((legacy6!,dense6!,sector6s!,native),
                    ("Original","Dense","Path","Circle")))
                a=Axis(f[i,j],width=w,height=h,title=i==1 ? label : "",titlesize=12,
                       xautolimitmargin=(0,0),yautolimitmargin=(0,0))
                hidedecorations!(a)
                hidespines!(a)
                matrixplot!(a,ones(1,1);glyph=g,encode=signed6)
            end
        end
        img=Makie.colorbuffer(f;px_per_unit=6)
        save4(img,"b1-detail";prefix="phase6s")
        for (w,h) in ((58,60),(84,44))
            fig,a,p=shape_chart(sector6s!;w=11w,h=11h)
            ref,_,_=shape_chart(native;w=11w,h=11h)
            for unit in (1,2,4)
                out=Makie.colorbuffer(fig;px_per_unit=unit)
                circle=Makie.colorbuffer(ref;px_per_unit=unit)
                err=0.
                for k in 1:11
                    x,y=round.(Int,cellcenter(p,k,k;space=:figure).*unit)
                    r=round(Int,0.46min(w,h)*unit)
                    for u in -r:r, v in -r:r
                        idx=CartesianIndex(size(out,1)-y+v,x+u)
                        if abs(hypot(u-0.5,v-0.5)-0.4min(w,h)*unit)>1
                            err=max(err,abs(Float64(RGBf(out[idx]).r)-Float64(RGBf(circle[idx]).r)))
                        end
                    end
                end
                println("diagonal vs Circle ",(w,h,unit)," max red outside 1 px boundary=",err)
                @test err==0
            end
        end
    end
    detail6s()
end
