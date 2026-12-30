import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { defineConfig } from 'vitepress'

// DocumenterVitepress emits the two language groups in the order set by make.jl.
const pages = {
  base: 'REPLACE_ME_DOCUMENTER_VITEPRESS',
  nav: 'REPLACE_ME_DOCUMENTER_VITEPRESS',
  sidebar: 'REPLACE_ME_DOCUMENTER_VITEPRESS'
}

// Each section starts with its own page. Link the heading to it only once.
function sidebarItem(item, depth = 0) {
  if (!item.items) return item
  const [cover, ...children] = item.items
  return { ...cover, collapsed: depth > 0, items: children.map(child => sidebarItem(child, depth + 1)) }
}

function paths(item) {
  return item.link ? [item.link] : item.items.flatMap(paths)
}

function navigation(locale) {
  const [home, start, guide, cases, reference] = pages.nav[locale].items
  const activeMatch = section => '^(' + paths(section).join('|') + ')$'
  const topLink = section => ({ ...section.items[0], activeMatch: activeMatch(section) })
  const nav = [
    { ...home, link: home.link.replace(/\/index$/, '/') },
    topLink(start),
    { text: guide.text, activeMatch: activeMatch(guide),
      items: guide.items.slice(1).map(section => section.items[0]) },
    topLink(cases),
    reference
  ]
  const sidebar = pages.sidebar[locale].items.map(item => sidebarItem(item))
  sidebar[0].link = nav[0].link
  return { nav, sidebar }
}

// Documenter writes the original, language-specific IDs into both Markdown files.
function sections(file: string) {
  const markdown = readFileSync(file, 'utf8')
  return [...markdown.matchAll(/^(#{2,6}) .+ \{#([^}\r\n]+)\}$/gm)]
    .map(([, level, id]) => ({ level, id }))
}

export default defineConfig({
  title: 'REPLACE_ME_DOCUMENTER_VITEPRESS',
  base: pages.base,
  outDir: 'REPLACE_ME_DOCUMENTER_VITEPRESS',
  head: [['link', { rel: 'icon', href: pages.base + 'logo.png' }]],
  transformPageData(page, { siteConfig }) {
    const path = page.relativePath.replace(/^zh\//, '')
    if (!path.startsWith('generated/')) return
    const en = sections(join(siteConfig.srcDir, path))
    const zh = sections(join(siteConfig.srcDir, 'zh', path))
    // Each Literate tutorial emits the same section hierarchy in both languages.
    if (en.length !== zh.length || en.some((h, i) => h.level !== zh[i].level)) {
      throw new Error(`Mismatched English and Chinese sections in ${path}`)
    }
    const [from, to] = page.relativePath === path ? [en, zh] : [zh, en]
    page.frontmatter.sectionLinks = Object.fromEntries(from.map((h, i) => [h.id, to[i].id]))
  },
  markdown: {
    config(md) {
      // Documenter resolves @ref to the original API page even inside the English copy.
      md.core.ruler.before('normalize', 'api-anchors', state => {
        if (state.env.relativePath === 'api.md') {
          state.src = state.src.replaceAll('](/zh/api#', '](#')
        } else if (state.env.relativePath.startsWith('generated/')) {
          state.src = state.src.replaceAll('](/zh/api#', '](/api#')
        }
      })
    }
  },
  locales: {
    root: {
      label: 'English',
      lang: 'en',
      description: 'Plot, layer and update matrices with Julia and Makie',
      themeConfig: navigation(1)
    },
    zh: {
      label: '简体中文',
      lang: 'zh-CN',
      description: '用 Julia 和 Makie 绘制、叠加和更新矩阵图层',
      themeConfig: {
        ...navigation(0),
        langMenuLabel: '切换语言',
        outline: { label: '本页内容' },
        docFooter: { prev: '上一篇', next: '下一篇' },
        sidebarMenuLabel: '菜单',
        returnToTopLabel: '返回顶部',
        darkModeSwitchLabel: '外观'
      }
    }
  },
  themeConfig: {
    logo: 'REPLACE_ME_DOCUMENTER_VITEPRESS',
    search: {
      provider: 'local',
      options: {
        locales: {
          zh: {
            translations: {
              button: { buttonText: '搜索', buttonAriaLabel: '搜索文档' },
              modal: {
                displayDetails: '显示详细信息',
                resetButtonTitle: '清空搜索',
                backButtonTitle: '返回',
                noResultsText: '没有找到相关内容',
                footer: { selectText: '选择', navigateText: '切换', closeText: '关闭' }
              }
            }
          }
        }
      }
    },
    socialLinks: [{ icon: 'github', link: 'REPLACE_ME_DOCUMENTER_VITEPRESS' }]
  }
})
