<script setup>
import { computed } from 'vue'
import { useRoute } from 'vue-router'

const route = useRoute()

const tabs = [
  { to: '/', name: 'home', label: 'الرئيسية', icon: 'ti-home', exact: true },
  { to: '/quran', name: 'quran', label: 'المصحف', icon: 'ti-book-2' },
  { to: '/audio', name: 'audio', label: 'الصوتيات', icon: 'ti-headphones' },
  { to: '/videos', name: 'videos', label: 'المرئيات', icon: 'ti-player-play' },
  { to: '/explore', name: 'explore', label: 'استكشف', icon: 'ti-layout-grid' },
]

const exploreActive = computed(() =>
  route.path.startsWith('/explore') ||
  route.path.startsWith('/books') ||
  route.path.startsWith('/posts') ||
  route.path.startsWith('/lessons') ||
  route.path.startsWith('/series') ||
  route.path.startsWith('/tools') ||
  route.path.startsWith('/saved') ||
  route.path.startsWith('/notebook') ||
  route.path.startsWith('/account') ||
  route.path.startsWith('/ask') ||
  route.path.startsWith('/topics')
)

function isTabActive(tab) {
  if (tab.name === 'explore') return exploreActive.value
  if (tab.exact) return route.path === '/'
  return route.path.startsWith(tab.to)
}
</script>

<template>
  <div class="m-tabbar-wrap">
    <nav class="m-tabbar" aria-label="التنقل السفلي">
      <RouterLink
        v-for="tab in tabs"
        :key="tab.to"
        :to="tab.to"
        class="m-tab"
        :class="{ active: isTabActive(tab) }"
        :aria-current="isTabActive(tab) ? 'page' : undefined"
      >
        <span class="m-tab-ico">
          <i class="ti" :class="tab.icon" aria-hidden="true"></i>
        </span>
        <span class="m-tab-lbl">{{ tab.label }}</span>
      </RouterLink>
    </nav>
  </div>
</template>

<style scoped>
.m-tabbar-wrap {
  position: fixed;
  inset-inline: 12px;
  bottom: calc(var(--m-nav-gap) + env(safe-area-inset-bottom));
  z-index: 40;
  pointer-events: none;
}

.m-tabbar {
  pointer-events: auto;
  height: var(--m-nav-h);
  padding: 6px;
  border-radius: 24px;
  background: var(--m-glass-strong);
  backdrop-filter: saturate(1.8) blur(20px);
  -webkit-backdrop-filter: saturate(1.8) blur(20px);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-float);
  display: grid;
  grid-template-columns: repeat(5, 1fr);
  align-items: center;
  gap: 2px;
}

.m-tab {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 2px;
  height: 100%;
  border-radius: 18px;
  color: var(--text-3);
  transition: color 0.18s ease, background 0.2s var(--m-ease-spring), transform 0.12s var(--m-ease-spring);
}

.m-tab:active {
  transform: scale(0.92);
}

.m-tab-ico {
  width: 38px;
  height: 28px;
  border-radius: 999px;
  display: grid;
  place-items: center;
  font-size: 21px;
  transition: background 0.2s var(--m-ease-spring), transform 0.2s var(--m-ease-spring);
}

.m-tab-lbl {
  font-size: 10.5px;
  font-weight: 600;
  line-height: 1.1;
}

.m-tab.active {
  color: var(--primary);
}

.m-tab.active .m-tab-ico {
  background: var(--primary-soft);
  transform: translateY(-1px);
}
</style>
