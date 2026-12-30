# Load before the tutorial with -L, so the tutorial owns display, wait and cleanup.
const checked_window = Ref(false)

function check_wind_window()
    # Stop OS polling from overwriting the injected mouse position during a render tick.
    Makie.disconnect!(screen, Makie.mouse_position)
    events_ = events(fig)
    move(point) = (events_.mouseposition[] = Tuple(point))
    button(action) = (events_.mousebutton[] = Makie.MouseButtonEvent(Mouse.left, action))
    function hit_test(point, expected, ij)
        move(point)
        h = pickcell(heat)
        @assert !isnothing(h)
        @show point describe(h) (h.cell.i,h.cell.j)
        @assert h.layer === expected && (h.cell.i,h.cell.j) == ij
        button(Mouse.press)
        button(Mouse.release)
        @assert picked[] == describe(h) && selected[] == ij
    end
    @show VERSION pkgversion(GLMakie) screen.px_per_unit[]
    frame = Makie.colorbuffer(screen)
    @show size(frame)
    save(joinpath(ENV["M1_RUN"], "gl-16.png"), frame)
    center = cellcenter(heat, 3, 8; space=:figure)
    wpx,hpx = cellrect(heat,3,8;space=:figure).widths
    rim = center .+ (0,0.34min(wpx,hpx))
    drop = center .+ (0.36wpx,-0.32hpx)
    move(center)
    @show readout.text[]
    @assert all(t->occursin(t,readout.text[]), ("East Pier","14:00","10.5","18.2","3.1"))
    hit_test(center,arrows,(3,8))
    hit_test(rim,rings,(3,8))
    hit_test(drop,drops,(3,8))
    for a in (content(legends[1,1]),gustkey.axis,rainkey.axis)
        box = a.scene.viewport[]
        move(minimum(box) + box.widths/2)
        @assert isnothing(mousecell(heat)) && isnothing(pickcell(heat))
        button(Mouse.press)
        button(Mouse.release)
        @assert selected[] == (3,8) && startswith(picked[],"Rain drop")
    end
    box = cutoff.layoutobservables.computedbbox[]
    sliderpos(t) = (minimum(box)[1] + box.widths[2]/2 + (t-10)/10*(box.widths[1]-box.widths[2]),
                    minimum(box)[2] + box.widths[2]/2)
    move(sliderpos(16))
    button(Mouse.press)
    for t in 17:19
        move(sliderpos(t))
    end
    button(Mouse.release)
    @show cutoff.value[] caption.text[] gustkey.axis.yticks[] threshold_line[1][]
    @assert cutoff.value[] == 19 && length(rings.encoded[].cells) == 1
    @assert only(gustkey.entries).label == "Gust ≥ 19 m/s" && threshold_line[1][] == [19]
    save(joinpath(ENV["M1_RUN"], "gl-19.png"), Makie.colorbuffer(screen))
    hit_test(rim, heat, (3,8))
    other = cellcenter(heat,2,3; space=:figure)
    hit_test(other, arrows, (2,3))
    @assert means[] == w.speed[2,:] && gusts[] == w.gust[2,:]
    events_.scroll[] = (0.0,1.0)
    Makie.colorbuffer(screen)
    @show selected[] heading[] ax.finallimits[] detail.finallimits[]
    @assert ax.finallimits[].widths[1] < 12
    @assert ax.finallimits[].widths[1] ≈ detail.finallimits[].widths[1]
    @assert ax.finallimits[].origin[1] ≈ detail.finallimits[].origin[1]
    checked_window[] = true
end

function check_wind_cleanup()
    detached = map((slider_listener, hover_listener, click_listener)) do handle
        !any(pair -> last(pair) === handle.f, Makie.Observables.listeners(handle.observable))
    end
    @show checked_window[] isopen(screen) detached
    return checked_window[] && !isopen(screen) && all(detached)
end

atexit() do code
    if code == 0 && !Base.invokelatest(check_wind_cleanup)
        exit(1)
    end
end

@async begin
    while !Base.invokelatest(isdefined, Main, :screen)
        sleep(0.1)
    end
    try
        Base.invokelatest(check_wind_window)
    catch err
        showerror(stderr, err, catch_backtrace())
        println(stderr)
    finally
        Base.invokelatest(() -> close(screen))
    end
end
