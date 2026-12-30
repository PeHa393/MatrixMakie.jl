# Run after checking the small D4 examples. Each measurement includes a synchronous
# GL readback except build, pick, and the explicitly labelled Cairo file export.
if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__,".."))
    include("save4.jl")
end
using GLMakie
import CairoMakie
include("phase7_sparse.jl")
GLMakie.activate!()

function performance7(inspect=(p,op,frame)->(;))
    file = joinpath(@__DIR__,"..","notebooks","plan","phase7-e8-$(time_ns()).csv")
    println(normpath(file))
    rows = NamedTuple[]
    open(file,"w") do io
        function record(t,p,k,op,src,dest,rep,marks)
            data = (; k,nnz=1000*(k+1),op,src,dest,rep,ms=1000t.time,bytes=t.bytes,
                    marks,inspect(p,op,dest)...)
            isempty(rows) && println(io,join(keys(data),','))
            println(io,join(values(data),','))
            push!(rows,data)
            flush(io)
        end
        for k in (5,20,80)
            A = sparse7(1000,k)
            for rep in 0:7
                built = @timed sparse_chart7(A)
                f,a,p = built.value
                record(built,p,k,:build,:none,:full,rep,1000k)
                if rep<7
                    deletematrix!(p)
                    continue
                end
                screen = GLMakie.Screen(visible=false,scalefactor=1)
                try
                    firstframe = @timed begin
                        display(screen,f)
                        Makie.colorbuffer(screen)
                    end
                    record(firstframe,p,k,:display,:none,:full,0,1000k)
                    println("K=",k," area=",a.scene.viewport[]," GL=",screen.px_per_unit[],
                            " free=",Int(Sys.free_memory())," peak RSS=",Sys.maxrss())
                    for op in (:replace,:notify), j in 0:7
                        B = op===:replace ? copy(A) : A
                        result = @timed begin
                            op===:replace ? updatedata!(p,B) : notifydata!(p,:value)
                            Makie.colorbuffer(screen)
                        end
                        record(result,p,k,op,:full,:full,j,1000k)
                    end
                    k==80 || continue
                    from = :full
                    for j in 0:7
                        for (op,to,n) in ((:mid,:mid,720),(:a,:a,80),(:b,:b,80),(:empty,:empty,0),
                                          (:return_a,:a,80),(:reset,:full,80000))
                            result = @timed begin
                                # Makie.limits! sets X then Y, publishing an intermediate frame.
                                a.limits[] = d4frames[to]
                                Makie.colorbuffer(screen)
                            end
                            record(result,p,k,op,from,to,j,n)
                            if to in (:a,:b,:empty)
                                i,col = to===:b ? (11,741) : to===:a ? (1,1) : (1,21)
                                events(a).mouseposition[] = Tuple(cellcenter(p,i,col;space=:figure))
                                pick = @timed pickcell(p)
                                @assert to===:empty ? isnothing(pick.value) : (pick.value.cell.i,pick.value.cell.j)==(i,col)
                                record(pick,p,k,Symbol(:pick_,op),to,to,j,n)
                            end
                            from = to
                        end
                    end
                    for op in (:resize,:palette,:readback), j in 0:7
                        result = @timed begin
                            op===:resize && (a.width=900)
                            op===:palette && Makie.update!(p;colormap=:plasma)
                            Makie.colorbuffer(screen)
                        end
                        record(result,p,k,op,:full,:full,j,80000)
                        if op!==:readback
                            op===:resize ? (a.width=1000) : Makie.update!(p;colormap=:viridis)
                            Makie.colorbuffer(screen)
                        end
                    end
                    mktempdir() do dir
                        path = joinpath(dir,"frame.png")
                        for j in 0:7
                            result = @timed Makie.save(path,f;backend=CairoMakie,px_per_unit=1)
                            record(result,p,k,:export_png,:full,:full,j,80000)
                        end
                    end
                finally
                    GLMakie.destroy!(screen)
                end
            end
        end
    end
    return rows
end

function report7(rows)
    for key in unique((r.k,r.op) for r in rows)
        samples = filter(r->(r.k,r.op)==key,rows)
        first(samples).op===:display && continue
        @assert getproperty.(samples,:rep)==0:7
        println(key," first_ms=",samples[1].ms," median_ms=",sort(getproperty.(samples[2:end],:ms))[4],
                " median_bytes=",sort(getproperty.(samples[2:end],:bytes))[4])
    end
    CairoMakie.activate!()
    for storage in (true,false)
        group = storage ? "storage" : "viewport"
        title = storage ? "Cost by stored entries" : "Cost by viewport"
        ops = storage ? [:build,:replace,:notify] : [:mid,:a,:b,:empty,:return_a,:reset]
        labels = storage ? ["6k","21k","81k"] : ["M","A","B","Empty","A again","Full"]
        f = Figure(size=(1120,450),figure_padding=26,fontsize=15)
        Label(f[1,1:3],title;halign=:left,fontsize=25,font=:bold)
        note = storage ? "Full extent  ·  x = stored entries  ·  build excludes display" :
                         "81k stored entries  ·  x = destination, starting from full extent"
        Label(f[2,1:3],"$note  ·  GL readback  ·  median of 7 runs";halign=:left,color=:gray35)
        colors = ["#127568","#D56635","#354D80"]
        panels = (("Elapsed time (ms)",:ms),("Julia allocations (MB)",:bytes),("Nonzero marks",:marks))
        for (j,(label,field)) in enumerate(panels)
            ax = Axis(f[3,j];title=label,titlealign=:left,xticks=(1:length(labels),labels),
                      xticklabelsize=13,xgridvisible=false,yticklabelsize=13)
            hidespines!(ax,:t,:r)
            for i in (storage && field!==:marks ? (1:3) : (1:1))
                ys = map(eachindex(labels)) do x
                    k,op = storage ? ((5,20,80)[x],ops[i]) : (80,ops[x])
                    sample = [r[field] for r in rows if r.k==k && r.op==op && r.rep>0]
                    sort(sample)[4] / (field===:bytes ? 1e6 : 1)
                end
                if storage && field!==:marks
                    scatterlines!(ax,1:3,ys;color=colors[i],linewidth=2.5,markersize=11,label=string(ops[i]))
                    i==3 && j==1 && axislegend(ax;position=:lt,framevisible=false,labelsize=13)
                else
                    barplot!(ax,1:length(ys),ys;color=colors[1],bar_labels=:y,
                             label_formatter=x->field===:marks ? string(Int(x)) : string(round(x;sigdigits=3)),label_size=12)
                end
                ylims!(ax,0,nothing)
            end
            ax.yautolimitmargin = (0,0.16)
        end
        save4(Makie.colorbuffer(f;px_per_unit=1),"e8-$group";prefix="phase7")
    end
end

if abspath(PROGRAM_FILE) == @__FILE__
    report7(performance7())
end
