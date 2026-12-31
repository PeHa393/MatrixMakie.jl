# MatrixMakie.jl 文档站

在 MatrixMakie 仓库根目录执行以下 PowerShell 命令。文档环境通过 `[sources]` 引用本地包，首次安装依赖需要联网。本文以 Julia 1.13 和 Node.js 24 为例。

## 启动和关闭本地网站

### 首次安装依赖

```powershell
julia --project=docs -e 'using Pkg; Pkg.instantiate(; allow_autoprecomp=false)'
npm.cmd --prefix docs ci
```

### 启动开发预览

首次预览和修改文档后都要先生成页面。若页面已生成且内容未变，只运行第二行即可。

```powershell
julia --project=docs docs/make.jl
npm.cmd --prefix docs run docs:dev -- --host 127.0.0.1
```

打开终端显示的本机地址。macOS 或 Linux 下把 `npm.cmd` 换成 `npm`。

### 启动已构建的静态网站

如果已有 [静态构建结果](#构建并检查静态页面)，可用 Python 在本机启动预览，打开 <http://127.0.0.1:4173/>。

```powershell
python -m http.server 4173 --bind 127.0.0.1 --directory docs/build/1
```

### 关闭预览

在启动服务的终端按 **Ctrl+C**。如果找不到原终端，可以另开 PowerShell，先将 `4173` 换成预览地址中的实际端口，查看监听进程的启动命令。

```powershell
$port = 4173
$owners = (Get-NetTCPConnection -LocalPort $port -State Listen).OwningProcess
Get-CimInstance Win32_Process | Where-Object { $_.ProcessId -in $owners } |
    Select-Object ProcessId, CommandLine
```

确认启动命令属于本站预览服务后，在同一个 PowerShell 窗口执行以下命令，按提示输入对应的 `ProcessId`。最后一行没有输出表示端口已释放。

```powershell
Stop-Process -Id (Read-Host '输入预览进程的 ProcessId')
Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
```

## 修改首页

默认英文首页在 [src/index.md](src/index.md)，中文首页在 [src/zh/index.md](src/zh/index.md)。顶栏语言菜单会切换到另一种语言的同一页。两份首页分别维护标题、按钮和说明卡片。构建时会从 [img/](img/) 复制项目 Logo，顶栏和首页共用同一张图。

两份首页的 `home-example` 用相关椭圆图介绍基础功能，`gallery` 的六个链接依次放标题、简短说明和示例图。修改时同步更新中英文文案、替代文字和章节锚点。链接都从 `./generated/` 开始，两种语言共用教程图片，中文首页用 `./generated/`，英文首页用 `./zh/generated/`。

## 运行仓库中的绘图脚本

`examples/phase*.jl` 中的独立脚本会激活仓库根环境。根环境只提供 MatrixMakie 及其核心依赖。按[快速上手](tutorials/start/first_heatmap.jl)准备好 `../matrix-demo` 后，可以让 Julia 从该环境加载后端。运行桌面交互脚本前，先在示例环境中安装 GLMakie。

```powershell
julia --project=. -e 'using Pkg; Pkg.instantiate()'
$previous = $env:JULIA_LOAD_PATH
try {
    $env:JULIA_LOAD_PATH = "@;$(Resolve-Path ../matrix-demo);@stdlib"
    julia --project=. examples/phase1_bubbles.jl
} finally {
    $env:JULIA_LOAD_PATH = $previous
}
```

## 写一篇教程

1. 在 [tutorials/](tutorials/) 找到对应的标题文件，参考 [bubbles.jl](tutorials/bubbles.jl) 补充正文。行首用 `# ` 写中文，用 `#en ` 写英文，单独一行 `#` 分隔段落。每篇教程都从导入包和创建数据开始。
2. 已有页面直接编辑即可。新增页面时，在 [make.jl](make.jl) 的 `tutorials` 对应分组中登记 `"中文标题" => "相对路径（无扩展名）"`。分组写成 `("中文标题" => "分组页路径") => [子页面…]`。中文标题与脚本首行一致，英文标题取自脚本的英文一级标题。两种语言共用顺序、路径和示例代码。
3. 重新运行 `julia --project=docs docs/make.jl`，再启动预览。示例只在中文页执行一次。英文页使用相对路径引用中文页生成的图片，例如 `start/first_heatmap.jl` 中用 `../../../generated/start/heatmap.png`，构建时由 `make.jl` 转为 `../../zh/generated/start/heatmap.png`。

**双语小节定位**　同一篇教程的中英文小节应按相同顺序和层级成对编写，标题可以分别翻译。VitePress 构建时会将两版二级及以下标题的锚点一一配对。如果构建报 `Mismatched English and Chinese sections`，检查对应脚本中是否漏了标题或写错了 `#` 的数量。调整标题后，分别用页内目录和手动滚动进入小节，切换语言并切回，检查标题和网址中的锚点是否对应。

例如，下面的代码适用于在 `tutorials/` 根目录新增且登记为 `"第一张热图" => "heatmap"` 的 `heatmap.jl`。

```julia
# # 第一张热图
#en # Your first heatmap
#
# 默认热图用颜色表示每个格子的数值。试着把 6 改成 12。
#en A heatmap uses color to show each value. Try changing 6 to 12.

using CairoMakie, MatrixMakie
fig, ax, p = matrixplot([1 2 3; 4 5 6])
matrixlegend(fig[1, 2], p; source=:value)
fig
save("heatmap.png", fig); # hide

# ![两行三列的热图，右下角数值最大](heatmap.png)
#en ![Two rows and three columns with the largest value at bottom right](../../generated/heatmap.png)
```

`# hide` 让 Documenter 执行保存操作，并在网页中省略该行。用不同的相对文件名保存每一步的图。Literate 先生成带 `@example` 的 Markdown。Documenter 执行示例，检查文档覆盖情况和交叉引用。[中文 API 页](src/zh/api.md) 直接读取包中公开接口的 docstring。最后 VitePress 生成页面和本地搜索索引。

- 编辑源文件后重跑 Julia 步骤。预览服务器读取的是 `docs/build/.documenter/`，不会执行 Julia。Windows 上若遇文件占用，先停止预览。
- `docs/src/generated/`、`docs/src/zh/generated/`、`docs/src/public/logo.png` 和 `docs/build/` 都会重新生成，直接编辑其中的内容会丢失。提交源文件和 `package-lock.json` 即可。
- 将现有 `examples/phase*.jl` 中的绘图部分摘出来，去掉根目录环境切换、测试截图、写入验收目录等操作。静态构建用 CairoMakie。打开桌面窗口或移动鼠标的 GLMakie 代码放在普通 Markdown 的 `julia` 代码块中，并附上运行说明。
- 主题样式见 [style.css](src/.vitepress/theme/style.css)。[config.mts](src/.vitepress/config.mts) 中的占位符由 DocumenterVitepress 替换，特别要保留 `base`、`outDir`、`nav` 和 `sidebar`。

## 维护图元与图例图鉴

图元的 docstring、默认参数、绘制方法和专属预设在 [src/glyphs/](../src/glyphs/) 的同一个文件里。按[L4 索引](../notebooks/reference/L4-图元.md#5-内置图元与通用-marker)找到源码，再核对对应教程。

| 改动 | 教程入口 | 重建后重点检查 |
|---|---|---|
| 图元、默认样式或方向 | [图元选型图鉴](tutorials/builtin_glyphs.jl) | `atlas.png`、`glyphs.png`、`glyphs-horizontal.png` |
| 预设与通道的对应关系、图例覆盖 | [预设表](tutorials/guide/legend_presets.jl)、[预设图鉴](tutorials/guide/legend_presets/gallery.jl) | `guide/legend_presets/` 下的 `gallery.png` 和 `sides.png` |
| 气泡取样、间距与端点标注 | [气泡尺寸与端点标签](tutorials/guide/legend_presets/bubbles.jl) | 同目录的 `range.png`、`density.png`、`resample.png` |

以上文件路径相对 `docs/build/.documenter/zh/generated/`。在仓库根目录运行 `julia --project=docs docs/make.jl` 会重新执行中文页绘图，英文页引用同一批图片。需要对照前后效果时，先把基线另存到 [figure/](../notebooks/plan/figure/)，保留相对目录，再执行重建。参见[一次完整的图元与图例对照](../notebooks/plan/L4-M1-内置图元按文件拆分实施计划.md#comparison)。

## 网站字体

[主题样式](src/.vitepress/theme/style.css) 用 `--vp-font-family-base` 设置正文（Allo、Inter），用 `--vp-font-family-mono` 设置代码（Space Mono、JetBrainsMono NFM）。两者都通过 `--font-zh` 显示中文（Sarasa Gothic SC、微软雅黑）。更纱黑体的 `unicode-range` 仅覆盖汉字和中日韩标点等字符，避免替换英文。

Inter 由 VitePress 提供。其余 Web 字体以 [WOFF2](src/.vitepress/theme/fonts/) 随站点发布，[许可文本](src/public/fonts/) 也要一同提交。更纱黑体优先使用本机版本，随站提供的常规体和粗体子集包含 GB 2312 一级汉字、现有文档用字和全角标点。新增生僻字会使用系统后备字体。如需统一显示，可用 FontTools 的 `pyftsubset` 从完整字体重新生成两个子集。

## 构建并检查静态页面

```powershell
julia --project=docs docs/make.jl
npm.cmd --prefix docs run docs:build
npm.cmd --prefix docs run docs:preview
```

最终静态文件在 `docs/build/1/`。使用终端给出的 HTTP 地址预览，直接双击 HTML 可能无法加载样式和图片。

## 选择发布时再启用

[Pages 工作流](../.github/workflows/pages.yml) 在推送到 `master` 时构建并上传 `docs/build/1/`，也可以从 Actions 手动运行。英文站位于 [项目根路径](https://peha393.github.io/MatrixMakie.jl/)，中文站位于 [/zh/](https://peha393.github.io/MatrixMakie.jl/zh/)。

在仓库的 Settings → Pages → Build and deployment 中将 Source 选为 GitHub Actions。提交并推送到 `master` 后，工作流会发布到项目的 Pages 地址。此方案不调用 `deploydocs`，无需沿用 BeautifulMakie 的 CNAME 或 `gh-pages` 发布步骤。

参考 [Literate 输出格式](https://fredrikekre.github.io/Literate.jl/v2/outputformats/)、[DocumenterVitepress 入门](https://luxdl.github.io/DocumenterVitepress.jl/stable/manual/get_started)、[Pkg 本地依赖](https://pkgdocs.julialang.org/v1/toml-files/) 和 [GitHub Pages 自定义工作流](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages)。
