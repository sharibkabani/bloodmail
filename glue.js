// The page is Blood (site.wasm). This hands it clicks, keys and time, and puts what it draws on screen.
const PARTS = ['sizes', 'speeds', 'tracks', 'app', 'them']
const $ = id => document.getElementById(id)
const still = matchMedia('(prefers-reduced-motion: reduce)')
const { instance } = await WebAssembly.instantiate(await (await fetch('site.wasm')).arrayBuffer())
const b = instance.exports
b.__wasm_call_ctors?.()
const alloc = n => b.blood_alloc(n, 16) >>> 0
const page = alloc(b.page_size()), text = alloc(65536)
b.page_new(page)

function canvas(el) {
  const cx = el.getContext('2d')
  let at = 0, size = 0
  return paint => {
    const n = el.width * el.height
    if (n > size) { if (at) b.blood_free(at, size * 4); at = alloc(n * 4); size = n }
    const out = paint(at, n, el.width, el.height)
    cx.putImageData(new ImageData(new Uint8ClampedArray(b.memory.buffer, at, n * 4).slice(), el.width, el.height), 0, 0)
    return out
  }
}

// ---- the letter

const letter = canvas($('letter'))
let t = still.matches ? b.letter_rest() : .25, near = true
const post = () => letter((at, n, w, h) => b.letter(at, n, w, h, t))
new IntersectionObserver(e => { near = e.at(-1).isIntersecting }).observe($('letter'))
$('send').onclick = () => { if (!still.matches) t = b.letter_clock(t, 0, 1) }

// ---- the size drawing

const field = canvas($('field')), us = $('us')
function measure() {
  const wide = field((at, n, w, h) => b.page_field(page, at, n, w, h)) * $('field').clientWidth
  us.style.left = (wide > us.offsetWidth + 20 ? 0 : wide + 6) + 'px'
}
// Every dot is a whole number of screen pixels, or the pattern shimmers.
function fit(el, room, dot) { el.width = Math.floor(room / dot); el.style.width = el.width * dot + 'px' }
const resized = new ResizeObserver(() => {
  fit($('field'), $('field').parentElement.clientWidth, 3)
  measure()
  const room = $('send').clientWidth
  fit($('letter'), Math.min(room, 576), room > 480 ? 2 : room > 344 ? 1.5 : 1)
  post()
})
resized.observe($('main'))

// ---- everything else

function show(bits) {
  PARTS.forEach((id, i) => {
    if (!(bits >> i & 1)) return
    const el = $(id), on = el.contains(document.activeElement) && document.activeElement.dataset.do, top = el.querySelector('.rows')?.scrollTop
    // Drawing can grow the memory, which replaces its buffer, so look only afterwards.
    const long = b.page_part(page, i, text, 65536)
    el.innerHTML = new TextDecoder().decode(new Uint8Array(b.memory.buffer, text, long))
    if (on) (el.querySelector(`[data-do="${on}"]`) ?? el.querySelector('[aria-pressed=true]') ?? el).focus({ preventScroll: true })
    const rows = el.querySelector('.rows'), row = rows?.querySelector('[aria-pressed=true]')
    if (rows) rows.scrollTop = top
    if (row) {
      const y = [...rows.children].indexOf(row) * row.offsetHeight
      rows.scrollTop = Math.min(y, Math.max(top, y + row.offsetHeight - rows.clientHeight))
    }
  })
}
function place() {
  for (const el of document.querySelectorAll('[data-v]')) el.style.setProperty('--v', b.page_value(page, el.dataset.v))
  measure()
}
let moving = false
function act(verb, arg) {
  const bits = b.page_act(page, verb, arg)
  show(bits)
  if (still.matches) for (let i = 0; i < 60; i++) b.page_tick(page, .05), place()
  moving = moving || bits > 0
  return bits > 0
}
document.addEventListener('click', e => {
  const on = e.target.closest('[data-do]')
  if (on) act(...on.dataset.do.split(' ').map(Number))
})
const KEYS = 'jke#suz'
let typing = false
new IntersectionObserver(e => { typing = e.at(-1).isIntersecting }, { threshold: .5 }).observe($('app'))
document.addEventListener('keydown', e => {
  if (!typing || e.metaKey || e.ctrlKey || e.altKey) return
  const k = $('app').contains(document.activeElement) && { ArrowDown: 0, ArrowUp: 1 }[e.key]
  const i = Number.isInteger(k) ? k : e.key.length === 1 ? KEYS.indexOf(e.key.toLowerCase()) : -1
  if (i < 0 || !act(6, i)) return
  e.preventDefault()
  const key = $('keys').children[i]
  key.classList.add('hit')
  setTimeout(() => key.classList.remove('hit'), 160)
})

let last = performance.now()
function frame(now) {
  const dt = Math.min(.05, Math.max(0, now - last) / 1000)
  last = now
  if (near && !still.matches) { t = b.letter_clock(t, dt, 0); post() }
  if (moving) {
    const bits = b.page_tick(page, dt)
    show(bits)
    place()
    moving = bits >= 256
  }
  requestAnimationFrame(frame)
}
post()
requestAnimationFrame(frame)
