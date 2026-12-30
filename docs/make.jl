using Pkg
Pkg.activate(@__DIR__)
using Documenter, DocumenterVitepress, Literate, MatrixMakie

assets = mkpath(joinpath(@__DIR__, "src", "public"))
cp(joinpath(@__DIR__, "img", "资源 1@2x.png"), joinpath(assets, "logo.png"); force=true)

tutorials = [
    ("快速上手" => "start") => [
        "安装与第一张热图" => "start/first_heatmap",
        "从计数到气泡图" => "bubbles",
    ],
    ("API 解说" => "guide") => [
        ("矩阵数据与上下文" => "guide/contexts") => [
            "从矩阵到图层" => "guide/contexts/objects",
            "单元格与行列元数据" => "guide/contexts/metadata",
            "数据源与上下文" => "guide/contexts/sources",
            "实例 · 行列元数据与稀疏矩阵" => "guide/axes/data",
        ],
        ("布局、网格与坐标轴" => "guide/axes") => [
            "建图与叠层" => "guide/axes/layers",
            "行列布局" => "guide/axes/layout",
            "坐标轴、刻度与网格" => "guide/axes/grid",
            "分块查询与条件式边框" => "guide/axes/blocks",
            "块间距与间隙区域" => "guide/axes/gaps",
            "单元格定位与反查" => "guide/axes/cells",
            "边缘坐标轴与外部图表" => "guide/axes/marginals",
            "更新、显隐与删除" => "guide/axes/updates",
            "鼠标定位与图元拾取" => "guide/axes/picking",
        ],
        ("图元与样式" => "guide/glyphs") => [
            "图元 · 从 Makie 到 Pen" => "guide/glyphs/custom_glyphs",
            "局部坐标与尺寸" => "guide/glyphs/units",
            "图元选型图鉴" => "builtin_glyphs",
            "色块与文字" => "guide/glyphs/tiles",
            "气泡与标记" => "guide/glyphs/markers",
            "柱形与棒棒糖" => "guide/glyphs/bars",
            "扇形与仪表盘" => "guide/glyphs/sectors",
            "颜色、样式与缺失值" => "guide/glyphs/styles",
        ],
        ("掩膜、映射与尺度" => "guide/mappings") => [
            "掩膜 · 选择哪些格子" => "guide/glyphs/masks",
            "映射 · 读懂 encode" => "guide/glyphs/encoding",
            "内置尺度 · 如何选和用" => "guide/glyphs/scales",
            "自定义尺度 · 从函数到经验排名" => "guide/glyphs/custom_scales",
        ],
        ("图例与颜色条" => "guide/legends") => [
            "选择与放置图例" => "guide/legends/placement",
            "连续颜色条" => "guide/legends/colorbars",
            "单通道图元图例" => "guide/legends/channels",
            "多通道与自定义图元图例" => "guide/legends/samples",
        ],
        ("图例预设" => "guide/legend_presets") => [
            "气泡尺寸与端点标签" => "guide/legend_presets/bubbles",
            "内置图元预设图鉴" => "guide/legend_presets/gallery",
        ],
    ],
    ("综合案例" => "cases") => [
        ("相关矩阵" => "cases/correlation") => [
            "上三角气泡、下三角数值与对角线标签" => "triangles",
            "阶梯网格上的气泡叠字与相关椭圆" => "cases/correlation/staircase",
            "相关强度标记与独立 p 值分档" => "cases/correlation/significance",
        ],
        ("布局与对齐" => "cases/layout") => [
            "非等宽矩阵、分块与条件式边框" => "cases/layout/blocks",
            "带分类注释和边缘统计的热图" => "cases/layout/annotations",
            "矩阵与外部聚类树对齐" => "cases/layout/trees",
        ],
        ("多类型数据" => "cases/data") => [
            "结构体矩阵与读写量占比" => "cases/data/flows",
            "双向箭头与共享宽度尺度" => "cases/data/intervals",
            "传输速率与双向图例" => "cases/data/relations",
        ],
        ("更新与交互" => "cases/interaction") => [
            "多图层数据替换、矩阵尺寸变更与图层删除" => "cases/interaction/layers",
            "动态阈值、鼠标查格与图元拾取" => "cases/interaction/picking",
        ],
        ("大规模矩阵" => "cases/large") => [
            "稀疏关联矩阵的非零筛选、局部浏览与性能" => "cases/large/sparse",
        ],
        ("自定义" => "cases/custom") => [
            "自定义带参数的图元" => "cases/custom/glyphs",
            "自定义映射" => "cases/custom/mappings",
            "自定义图例" => "cases/custom/legends",
            "自定义掩膜规则" => "cases/custom/masks",
        ],
    ],
]

# Avoid a remote Git branch lookup for every page in both languages.
devbranch = "master"

function tutorial(entry, english)
    if first(entry) isa Pair
        cover = tutorial(first(entry), english)
        children = [tutorial(child, english) for child in last(entry)]
        return first(cover) => [cover, children...]
    end

    title, name = entry
    script = joinpath(@__DIR__, "tutorials", name * ".jl")
    folder = english ? "generated" : "zh/generated"
    output = joinpath(@__DIR__, "src", folder, dirname(name))
    # 两种语言共用示例代码和中文页执行时生成的图片。
    if english
        # CommonMark 会移除 @ref，暂时转义以便交给 Documenter 解析。
        file = Literate.markdown(script, output; credit=false, edit_commit=devbranch, flavor=Literate.CommonMarkFlavor(),
            preprocess=s -> replace(s, r"^# .*\n?"m => "", r"^#en "m => "# ", r"# hide\r?$"m => "#hide",
                                    "../generated/" => "zh/generated/",
                                    "](@ref)" => "](%40ref)"),
            postprocess=s -> replace(s, "](%40ref)" => "](@ref)"))
        heading = readline(file)
        @assert startswith(heading, "# ") "$name.jl 缺少英文标题，请在开头添加 #en # 标题"
        title = heading[3:end]
    else
        @assert readline(script) == "# # $title" "$name.jl 的中文标题与目录不一致"
        Literate.markdown(script, output; credit=false, edit_commit=devbranch,
            preprocess=s -> replace(s, r"^#en .*\n?"m => ""))
    end
    return title => "$folder/$name.md"
end

makedocs(;
    sitename="MatrixMakie.jl",
    modules=[MatrixMakie],
    remotes=nothing,
    checkdocs=:exports,
    pagesonly=true,
    pages=[
        "简体中文" => [
            "首页" => "zh/index.md",
            [tutorial(section, false) for section in tutorials]...,
            "API 速查" => "zh/api.md",
        ],
        "English" => [
            "Home" => "index.md",
            [tutorial(section, true) for section in tutorials]...,
            "API reference" => "api.md",
        ],
    ],
    format=DocumenterVitepress.MarkdownVitepress(;
        repo="github.com/PeHa393/MatrixMakie.jl",
        devbranch,
        build_vitepress=false,
        deploy_decision=Documenter.DeployDecision(; all_ok=false),
        inventory_version=string(pkgversion(MatrixMakie)),
    ),
)
