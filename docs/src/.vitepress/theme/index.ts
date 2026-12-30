import { onContentUpdated } from 'vitepress'
import DefaultTheme from 'vitepress/theme'
import { nextTick } from 'vue'
import './docstrings.css'
import './style.css'

export default {
  extends: DefaultTheme,
  setup() {
    // Wait for the active sidebar group to expand after navigation.
    onContentUpdated(() => nextTick(() => {
      document.querySelector('#VPSidebarNav .is-active > .item')?.scrollIntoView({ block: 'nearest' })
    }))
  }
}
