// مولّد بطاقات اقتباس عربية عالية الدقة (PNG) جاهزة للمشاركة على واتساب وإنستغرام

function wrapArabicLines(ctx, text, maxWidth, maxLines = 11) {
  const clean = String(text || '').replace(/\s+/g, ' ').trim()
  if (!clean) return []
  const words = clean.split(' ')
  const lines = []
  let line = ''

  for (const w of words) {
    const test = line ? `${line} ${w}` : w
    if (ctx.measureText(test).width > maxWidth && line) {
      lines.push(line)
      line = w
      if (lines.length >= maxLines - 1) break
    } else {
      line = test
    }
  }
  if (line) lines.push(line)

  // لو النص أطول من الحد الأقصى نضيف علامة حذف أنيقة
  const usedWords = lines.join(' ').split(' ').length
  if (usedWords < words.length && lines.length) {
    lines[lines.length - 1] = lines[lines.length - 1].replace(/[،.؛:]?$/, '') + '…'
  }
  return lines
}

export async function generateQuoteCardBlob({
  eyebrow = '',
  title = '',
  body = '',
  attribution = '',
  siteName = 'بصائر',
  theme = 'emerald', // 'emerald' | 'parchment' | 'night'
} = {}) {
  if (document.fonts?.ready) {
    await document.fonts.ready.catch(() => {})
  }

  const W = 1080
  const H = 1080
  const canvas = document.createElement('canvas')
  canvas.width = W
  canvas.height = H
  const ctx = canvas.getContext('2d')
  ctx.direction = 'rtl'

  const palettes = {
    emerald: {
      bg1: '#153c31',
      bg2: '#0e2821',
      accent: '#d9bd85',
      text: '#f5f8f6',
      muted: 'rgba(245, 248, 246, 0.72)',
      border: 'rgba(217, 189, 133, 0.35)',
    },
    parchment: {
      bg1: '#fbf6ec',
      bg2: '#f2e8d5',
      accent: '#26604f',
      text: '#1c2622',
      muted: '#5e6b65',
      border: 'rgba(38, 96, 79, 0.28)',
    },
    night: {
      bg1: '#111a17',
      bg2: '#090e0c',
      accent: '#6fb39d',
      text: '#eef4f1',
      muted: 'rgba(238, 244, 241, 0.68)',
      border: 'rgba(111, 179, 157, 0.3)',
    },
  }
  const p = palettes[theme] || palettes.emerald

  // خلفية متدرجة ناعمة
  const grad = ctx.createLinearGradient(0, 0, W, H)
  grad.addColorStop(0, p.bg1)
  grad.addColorStop(1, p.bg2)
  ctx.fillStyle = grad
  ctx.fillRect(0, 0, W, H)

  // توهج دائري خفيف في الخلفية
  const glow = ctx.createRadialGradient(W * 0.2, H * 0.18, 20, W * 0.2, H * 0.18, 520)
  glow.addColorStop(0, 'rgba(255,255,255,0.06)')
  glow.addColorStop(1, 'rgba(255,255,255,0)')
  ctx.fillStyle = glow
  ctx.fillRect(0, 0, W, H)

  // إطار داخلي أنيق
  ctx.strokeStyle = p.border
  ctx.lineWidth = 2
  ctx.strokeRect(48, 48, W - 96, H - 96)
  ctx.lineWidth = 1
  ctx.strokeRect(60, 60, W - 120, H - 120)

  // الشعار في الأعلى
  ctx.textAlign = 'center'
  ctx.textBaseline = 'middle'
  ctx.fillStyle = p.accent
  ctx.font = '700 34px "Tajawal", system-ui, sans-serif'
  ctx.fillText(`❖  ${siteName}  ❖`, W / 2, 128)

  if (eyebrow) {
    ctx.fillStyle = p.muted
    ctx.font = '500 24px "Tajawal", system-ui, sans-serif'
    ctx.fillText(eyebrow, W / 2, 178)
  }

  // العنوان (إن وجد)
  let cursorY = eyebrow ? 255 : 230
  if (title) {
    ctx.fillStyle = p.accent
    ctx.font = '700 38px "Tajawal", system-ui, sans-serif'
    const tLines = wrapArabicLines(ctx, title, W - 200, 2)
    for (const tl of tLines) {
      ctx.fillText(tl, W / 2, cursorY)
      cursorY += 54
    }
    cursorY += 18
  }

  // النص الرئيسي
  const quoteText = body || title
  const fontSize = quoteText.length > 340 ? 34 : quoteText.length > 180 ? 40 : 48
  const lineHeight = Math.round(fontSize * 1.75)
  ctx.fillStyle = p.text
  ctx.font = `400 ${fontSize}px "Amiri", "Tajawal", serif`
  const bodyLines = wrapArabicLines(ctx, quoteText, W - 210, 9)

  const totalTextHeight = bodyLines.length * lineHeight
  const availTop = cursorY + 10
  const availBottom = H - 200
  let y = Math.max(availTop, availTop + (availBottom - availTop - totalTextHeight) / 2)

  for (const bl of bodyLines) {
    ctx.fillText(bl, W / 2, y)
    y += lineHeight
  }

  // خط فاصل سفلي
  ctx.strokeStyle = p.border
  ctx.lineWidth = 1.5
  ctx.beginPath()
  ctx.moveTo(W * 0.3, H - 175)
  ctx.lineTo(W * 0.7, H - 175)
  ctx.stroke()

  // التوثيق والمصدر
  if (attribution) {
    ctx.fillStyle = p.muted
    ctx.font = '500 26px "Tajawal", system-ui, sans-serif'
    const aLines = wrapArabicLines(ctx, attribution, W - 180, 2)
    let ay = H - 128
    for (const al of aLines) {
      ctx.fillText(al, W / 2, ay)
      ay += 36
    }
  }

  return new Promise((resolve, reject) => {
    canvas.toBlob((blob) => {
      if (blob) resolve(blob)
      else reject(new Error('تعذّر إنشاء البطاقة'))
    }, 'image/png', 0.95)
  })
}

export async function shareOrDownloadQuoteCard(options, filename = 'basaer-card.png') {
  const blob = await generateQuoteCardBlob(options)
  const file = new File([blob], filename, { type: 'image/png' })

  if (navigator.canShare && navigator.canShare({ files: [file] })) {
    try {
      await navigator.share({
        files: [file],
        title: options.title || options.siteName || 'بصائر',
      })
      return 'shared'
    } catch (e) {
      if (e?.name === 'AbortError') return 'cancelled'
    }
  }

  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = filename
  document.body.appendChild(a)
  a.click()
  a.remove()
  setTimeout(() => URL.revokeObjectURL(url), 4000)
  return 'downloaded'
}
