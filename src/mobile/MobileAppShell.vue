<script setup>
import { computed, defineAsyncComponent } from 'vue'
import { useRoute } from 'vue-router'
import { usePlayerStore } from '@/stores/player'
import MobileHeader from './MobileHeader.vue'
import MobileTabBar from './MobileTabBar.vue'
import MobileAudioPlayer from './MobileAudioPlayer.vue'
import StudyNotebook from '@/components/StudyNotebook.vue'
import ReaderAuthModal from '@/components/ReaderAuthModal.vue'
import './mobile.css'

const route = useRoute()
const player = usePlayerStore()

// Dedicated mobile-only views for every major section of the app
const MOBILE_VIEWS = {
  home: defineAsyncComponent(() => import('./views/MobileHomeView.vue')),
  explore: defineAsyncComponent(() => import('./views/MobileExploreView.vue')),
  audio: defineAsyncComponent(() => import('./views/MobileAudioView.vue')),
  videos: defineAsyncComponent(() => import('./views/MobileVideosView.vue')),
  posts: defineAsyncComponent(() => import('./views/MobilePostsView.vue')),
  books: defineAsyncComponent(() => import('./views/MobileBooksView.vue')),
  lessons: defineAsyncComponent(() => import('./views/MobileLessonsView.vue')),
  saved: defineAsyncComponent(() => import('./views/MobileSavedView.vue')),
  search: defineAsyncComponent(() => import('./views/MobileSearchView.vue')),
}

const activeMobileView = computed(() => MOBILE_VIEWS[route.name] || null)
const isImmersive = computed(() => route.name === 'quran' || route.name === 'book-reader')
</script>

<template>
  <div class="m-app" :class="{ 'has-player': !!player.track, 'is-immersive': isImmersive }">
    <MobileHeader />

    <main id="main" class="m-main">
      <Transition name="m-page" mode="out-in">
        <component :is="activeMobileView" v-if="activeMobileView" :key="route.name" />
        <RouterView v-else />
      </Transition>
    </main>

    <MobileAudioPlayer />
    <StudyNotebook />
    <ReaderAuthModal />
    <MobileTabBar />
  </div>
</template>
