<script setup>
import { defineAsyncComponent } from 'vue'
import AppSidebar from './components/AppSidebar.vue'
import TopBar from './components/TopBar.vue'
import MobileNav from './components/MobileNav.vue'
import AudioPlayer from './components/AudioPlayer.vue'
import StudyNotebook from './components/StudyNotebook.vue'
import ReaderAuthModal from './components/ReaderAuthModal.vue'
import { usePlayerStore } from './stores/player'
import { useSiteStore } from './stores/site'
import { useReaderStore } from './stores/reader'
import { useStudyNotesStore } from './stores/studyNotes'
import { useMobile } from './composables/useMobile'

const MobileAppShell = defineAsyncComponent(() => import('./mobile/MobileAppShell.vue'))

const player = usePlayerStore()
const { isMobile } = useMobile()
useSiteStore().load()
const studyNotes = useStudyNotesStore()
useReaderStore().init((cloudNotes) => studyNotes.hydrateFromCloud(cloudNotes))
</script>

<template>
  <a href="#main" class="skip">تخطَّ إلى المحتوى</a>
  <MobileAppShell v-if="isMobile" />
  <div v-else class="shell" :class="{ 'has-player': player.track }">
    <AppSidebar />
    <div class="main-col">
      <TopBar />
      <main id="main">
        <RouterView />
      </main>
    </div>
    <AudioPlayer />
    <StudyNotebook />
    <ReaderAuthModal />
    <MobileNav />
  </div>
</template>

<style scoped>
.shell {
  min-height: 100vh;
  display: flex;
  --bottom-offset: 20px;
}
.shell.has-player {
  --bottom-offset: calc(var(--player-h) + 16px);
}
.main-col {
  flex: 1;
  min-width: 0;
  margin-inline-start: var(--sidebar-w);
}
main { padding-bottom: 24px; }
.has-player main { padding-bottom: calc(var(--player-h) + 24px); }

.skip {
  position: absolute;
  inset-inline-start: 12px;
  top: -60px;
  z-index: 100;
  background: var(--primary);
  color: var(--on-primary);
  padding: 8px 14px;
  border-radius: 8px;
}
.skip:focus { top: 12px; }

@media (max-width: 900px) {
  .shell {
    --bottom-offset: calc(var(--mobile-nav-h) + env(safe-area-inset-bottom) + 14px);
  }
  .shell.has-player {
    --bottom-offset: calc(var(--mobile-nav-h) + 62px + env(safe-area-inset-bottom) + 22px);
  }
  .main-col { margin-inline-start: 0; }
  main { padding-bottom: calc(var(--mobile-nav-h) + env(safe-area-inset-bottom) + 20px); }
  .has-player main { padding-bottom: calc(var(--mobile-nav-h) + var(--player-h) + env(safe-area-inset-bottom) + 28px); }
}
</style>
