<script setup>
import { ref, computed, watch } from 'vue'
import { api } from '@/api'
import { usePaged } from '@/composables/useFetch'
import { relDate, toArDigits } from '@/utils/format'
import TopicChips from '@/components/TopicChips.vue'
import StateView from '@/components/StateView.vue'
import LoadMore from '@/components/LoadMore.vue'

const SAVED_KEY = 'basaer:posts:saved'
function loadSaved() {
  try { return JSON.parse(localStorage.getItem(SAVED_KEY)) || [] } catch { return [] }
}
const savedPosts = ref(loadSaved())
const isSaved = (id) => savedPosts.value.some((p) => p.id === id)
function toggleSave(post, e) {
  e?.preventDefault()
  e?.stopPropagation()
  if (isSaved(post.id)) {
    savedPosts.value = savedPosts.value.filter((p) => p.id !== post.id)
  } else {
    savedPosts.value = [post, ...savedPosts.value]
  }
  try { localStorage.setItem(SAVED_KEY, JSON.stringify(savedPosts.value)) } catch {}
}

const copiedId = ref(null)
async function sharePost(post, e) {
  e?.preventDefault()
  e?.stopPropagation()
  const url = `${window.location.origin}/posts/${post.id}`
  if (navigator.share) {
    try { await navigator.share({ title: post.title, text: post.excerpt, url }); return } catch {}
  }
  try {
    await navigator.clipboard.writeText(url)
    copiedId.value = post.id
    setTimeout(() => (copiedId.value = null), 1800)
  } catch {}
}

const topic = ref('')
const search = ref('')
const debouncedSearch = ref('')
const showSavedOnly = ref(false)

let timer = null
watch(search, (val) => {
  clearTimeout(timer)
  timer = setTimeout(() => (debouncedSearch.value = val.trim()), 300)
})

const list = usePaged(
  (page) => api.posts({ topic: topic.value, q: debouncedSearch.value, page }),
  [topic, debouncedSearch]
)

const allDisplayed = computed(() => {
  if (!showSavedOnly.value) return list.items.value
  const q = search.value.trim().toLowerCase()
  return q ? savedPosts.value.filter((p) => (p.title + ' ' + (p.excerpt || '')).toLowerCase().includes(q)) : savedPosts.value
})

const showHero = computed(() => !showSavedOnly.value && !debouncedSearch.value && allDisplayed.value.length > 0)
const heroPost = computed(() => (showHero.value ? allDisplayed.value[0] : null))
const gridPosts = computed(() => (showHero.value ? allDisplayed.value.slice(1) : allDisplayed.value))
</script>

<template>
  <div class="page posts-page">
    <header class="p-top">
      <div>
        <h1>المنشورات والخواطر</h1>
        <p>كتابات ومقالات ووقفات دعوية هادئة تُقرأ في دقائق.</p>
      </div>
      <div class="p-acts">
        <div class="p-search">
          <i class="ti ti-search" aria-hidden="true"></i>
          <input v-model="search" type="search" placeholder="ابحث في المنشورات..." aria-label="ابحث في المنشورات" />
        </div>
        <button type="button" class="saved-btn" :class="{ on: showSavedOnly }" @click="showSavedOnly = !showSavedOnly">
          <i class="ti" :class="showSavedOnly ? 'ti-bookmark-filled' : 'ti-bookmark'"></i>
          <span>المحفوظات</span>
          <span v-if="savedPosts.length" class="cnt">{{ toArDigits(savedPosts.length) }}</span>
        </button>
      </div>
    </header>

    <TopicChips v-if="!showSavedOnly" v-model="topic" />

    <StateView
      :loading="!showSavedOnly && list.loading.value"
      :error="!showSavedOnly ? list.error.value : null"
      :empty="!allDisplayed.length"
      :empty-text="showSavedOnly ? 'لم تحفظ أي منشورات بعد. اضغط على أيقونة الحفظ في أي منشور لقراءته لاحقًا.' : 'لا توجد منشورات مطابقة في هذا الموضوع.'"
      @retry="list.reload"
    >
      <!-- المنشور المميّز (Hero Editorial Card) -->
      <RouterLink v-if="heroPost" :to="`/posts/${heroPost.id}`" class="hero-post">
        <div class="hp-meta">
          <span class="hp-badge"><i class="ti ti-sparkles"></i> أحدث منشور</span>
          <span v-if="heroPost.topic" class="topic-pill">{{ heroPost.topic.name }}</span>
          <span class="dot-sep">{{ toArDigits(heroPost.readMinutes || 1) }} د قراءة · {{ relDate(heroPost.date) }}</span>
          <button
            type="button"
            class="ico-btn"
            :class="{ on: isSaved(heroPost.id) }"
            aria-label="حفظ"
            @click="toggleSave(heroPost, $event)"
          >
            <i class="ti" :class="isSaved(heroPost.id) ? 'ti-bookmark-filled' : 'ti-bookmark'"></i>
          </button>
        </div>
        <h2>{{ heroPost.title }}</h2>
        <p v-if="heroPost.excerpt" class="hp-excerpt">{{ heroPost.excerpt }}</p>
        <div class="hp-foot">
          <span class="read-more">اقرأ المنشور كاملًا <i class="ti ti-arrow-left"></i></span>
          <button type="button" class="share-mini" @click="sharePost(heroPost, $event)">
            <i class="ti" :class="copiedId === heroPost.id ? 'ti-check' : 'ti-share'"></i>
            {{ copiedId === heroPost.id ? 'تم النسخ' : 'مشاركة' }}
          </button>
        </div>
      </RouterLink>

      <!-- شبكة بطاقات تحريرية مريحة للعين -->
      <div class="editorial-grid">
        <RouterLink v-for="p in gridPosts" :key="p.key || p.id" :to="`/posts/${p.id}`" class="post-card">
          <div class="pc-top">
            <span v-if="p.topic" class="topic-pill">{{ p.topic.name }}</span>
            <span class="pc-time"><i class="ti ti-clock"></i> {{ toArDigits(p.readMinutes || 1) }} د</span>
            <button
              type="button"
              class="ico-btn"
              :class="{ on: isSaved(p.id) }"
              :title="isSaved(p.id) ? 'إزالة من المحفوظات' : 'حفظ للقراءة لاحقًا'"
              @click="toggleSave(p, $event)"
            >
              <i class="ti" :class="isSaved(p.id) ? 'ti-bookmark-filled' : 'ti-bookmark'"></i>
            </button>
          </div>

          <h3>{{ p.title }}</h3>
          <p v-if="p.excerpt" class="pc-excerpt">{{ p.excerpt }}</p>

          <div class="pc-foot">
            <span class="pc-date">{{ relDate(p.date) }}</span>
            <div class="pc-foot-acts">
              <button type="button" class="share-mini" @click="sharePost(p, $event)">
                <i class="ti" :class="copiedId === p.id ? 'ti-check' : 'ti-share'"></i>
              </button>
              <span class="read-more sm">اقرأ <i class="ti ti-arrow-left"></i></span>
            </div>
          </div>
        </RouterLink>
      </div>
    </StateView>

    <LoadMore v-if="!showSavedOnly" :show="list.hasMore()" :loading="list.loadingMore.value" @more="list.more" />
  </div>
</template>

<style scoped>
.posts-page { gap: 22px; }
.p-top { display: flex; align-items: flex-end; justify-content: space-between; flex-wrap: wrap; gap: 14px; }
.p-top h1 { font-size: 26px; margin: 0 0 4px; }
.p-top p { color: var(--text-2); font-size: 14.5px; margin: 0; }
.p-acts { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }

.p-search {
  display: flex; align-items: center; gap: 8px;
  height: 40px; padding: 0 14px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border); min-width: 220px;
}
.p-search:focus-within { border-color: var(--primary); }
.p-search .ti { color: var(--text-3); font-size: 18px; }
.p-search input { flex: 1; min-width: 0; border: 0; background: none; outline: none; font-size: 14px; }

.saved-btn {
  display: inline-flex; align-items: center; gap: 6px;
  height: 40px; padding: 0 14px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border);
  font-size: 14px; font-weight: 500; color: var(--text-2);
}
.saved-btn.on { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }
.saved-btn .cnt { background: rgba(0, 0, 0, 0.12); padding: 0 7px; border-radius: 999px; font-size: 12px; }

/* بطاقة المنشور المميّز */
.hero-post {
  display: flex; flex-direction: column; gap: 14px;
  padding: 26px 28px; border-radius: 20px;
  background: linear-gradient(135deg, var(--primary-soft), var(--card) 65%);
  border: 1px solid var(--border); border-inline-start: 4px solid var(--primary);
  box-shadow: var(--shadow-sm); transition: transform .16s var(--ease), box-shadow .16s var(--ease);
}
.hero-post:hover { transform: translateY(-2px); box-shadow: var(--shadow-md); }
.hp-meta { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.hp-badge {
  display: inline-flex; align-items: center; gap: 4px;
  font-size: 12.5px; font-weight: 600; color: var(--primary);
  background: var(--card); padding: 3px 10px; border-radius: 999px; border: 1px solid var(--border);
}
.dot-sep { font-size: 13px; color: var(--text-3); }
.hero-post h2 { font-size: 24px; line-height: 1.5; margin: 0; color: var(--text); }
.hp-excerpt { font-size: 16px; line-height: 1.9; color: var(--text-2); margin: 0; display: -webkit-box; -webkit-line-clamp: 3; -webkit-box-orient: vertical; overflow: hidden; }
.hp-foot { display: flex; align-items: center; justify-content: space-between; padding-top: 6px; }

/* شبكة البطاقات التحريرية */
.editorial-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 16px;
}
.post-card {
  display: flex; flex-direction: column; gap: 12px;
  padding: 20px 22px; border-radius: 18px;
  background: var(--card); border: 1px solid var(--border); box-shadow: var(--shadow-sm);
  transition: transform .16s var(--ease), border-color .16s var(--ease), box-shadow .16s var(--ease);
}
.post-card:hover { transform: translateY(-2px); border-color: var(--primary); box-shadow: var(--shadow-md); }
.pc-top { display: flex; align-items: center; gap: 8px; }
.topic-pill {
  font-size: 12px; font-weight: 600; color: var(--primary);
  background: var(--primary-soft); padding: 2px 10px; border-radius: 999px;
}
.pc-time { font-size: 12.5px; color: var(--text-3); display: inline-flex; align-items: center; gap: 3px; }
.ico-btn {
  margin-inline-start: auto; width: 32px; height: 32px; border-radius: 50%;
  display: grid; place-items: center; font-size: 17px; color: var(--text-3);
  transition: background .15s ease, color .15s ease;
}
.ico-btn:hover { background: var(--surface); color: var(--primary); }
.ico-btn.on { color: var(--primary); background: var(--primary-soft); }

.post-card h3 {
  font-size: 18px; font-weight: 700; line-height: 1.5; margin: 0; color: var(--text);
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.post-card:hover h3 { color: var(--primary); }
.pc-excerpt {
  font-size: 14.5px; line-height: 1.85; color: var(--text-2); margin: 0; flex: 1;
  display: -webkit-box; -webkit-line-clamp: 4; -webkit-box-orient: vertical; overflow: hidden;
}
.pc-foot {
  display: flex; align-items: center; justify-content: space-between;
  padding-top: 12px; border-top: 1px solid var(--border);
}
.pc-date { font-size: 12.5px; color: var(--text-3); }
.pc-foot-acts { display: flex; align-items: center; gap: 10px; }
.read-more { display: inline-flex; align-items: center; gap: 5px; font-size: 14px; font-weight: 600; color: var(--primary); }
.read-more.sm { font-size: 13.5px; }
.share-mini {
  display: inline-flex; align-items: center; gap: 4px;
  font-size: 13px; color: var(--text-3); padding: 4px 8px; border-radius: 999px;
}
.share-mini:hover { background: var(--surface); color: var(--primary); }

@media (max-width: 820px) {
  .editorial-grid { grid-template-columns: 1fr; gap: 12px; }
  .hero-post { padding: 18px 18px; }
  .hero-post h2 { font-size: 20px; }
  .post-card { padding: 16px 18px; }
  .p-acts { width: 100%; }
  .p-search { flex: 1; min-width: 0; }
}
</style>
