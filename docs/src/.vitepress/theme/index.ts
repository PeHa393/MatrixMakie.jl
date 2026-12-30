import { getScrollOffset, inBrowser, onContentUpdated, useData, useRouter } from 'vitepress'
import DefaultTheme from 'vitepress/theme'
import { nextTick } from 'vue'
import './docstrings.css'
import './style.css'

// The URL can still point to an earlier heading after the reader scrolls.
function readingSection() {
  if (window.scrollY < 1) return ''
  const headings = document.querySelectorAll<HTMLElement>('.vp-doc :is(h2,h3,h4,h5,h6)[id]')
  const top = getScrollOffset() + 4
  const bottom = window.scrollY + window.innerHeight >= document.documentElement.scrollHeight - 1
  let current = ''
  for (const heading of headings) {
    const y = heading.getBoundingClientRect().top
    // Several headings may share the last possible scroll position.
    if (bottom && y >= 0) {
      const anchor = heading.querySelector<HTMLAnchorElement>('.header-anchor')
      if (anchor?.hash === location.hash) return heading.id
    }
    if (!bottom && y > top) break
    current = heading.id
  }
  return current
}

export default {
  extends: DefaultTheme,
  setup() {
    const router = useRouter()
    const { site, frontmatter } = useData()
    router.onBeforeRouteChange = async to => {
      const links = frontmatter.value.sectionLinks
      if (!inBrowser || !links) return
      const target = new URL(to, location.href)
      const path = location.pathname.slice(site.value.base.length)
      const other = path.startsWith('zh/') ? path.slice(3) : 'zh/' + path
      // The language menu copies the source hash. Leave explicit destination links alone.
      if (target.pathname !== site.value.base + other || target.hash !== location.hash) return
      target.hash = links[readingSection()] || ''
      if (target.hash === location.hash) return
      await router.go(target.href)
      return false
    }

    // Wait for the active sidebar group to expand after navigation.
    onContentUpdated(() => nextTick(() => {
      document.querySelector('#VPSidebarNav .is-active > .item')?.scrollIntoView({ block: 'nearest' })
    }))
  }
}
