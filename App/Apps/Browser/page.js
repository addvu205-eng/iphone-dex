// Chạy trong content world riêng ở mọi frame: trang không thấy và không gọi được.
// Swift gọi `return dex.<hàm>(e)`. Hợp đồng: specs/001-iphone-dex/areas/trinh-duyet.md mục 2.
(() => {
  'use strict'
  if (globalThis.dex) return
  const doc = Array.from(crypto.getRandomValues(new Uint8Array(16)), b => b.toString(16).padStart(2, '0')).join('')

  // MARK: Bề rộng trang

  // WebKit trên iPhone xếp trang rộng 980, hoặc theo số trang khai, rồi phóng: trang bị to lên hay tràn khỏi cửa sổ.
  // App khai thay. WebKit nhận ngay lúc gắn vào nên gỡ luôn
  let viewportContent = '__VIEWPORT__'
  const root = /(^|\.)accounts\.(google|youtube)\.com$/.test(location.hostname) ? null : document.documentElement
  const ownsViewport = window === top && root
  // iOS tự phóng chữ ở vài đoạn, làm chữ to nhỏ lẫn lộn trên màn rộng
  root?.style.setProperty('-webkit-text-size-adjust', 'none')
  const declare = () => {
    const meta = document.createElement('meta')
    meta.name = 'viewport'
    meta.content = viewportContent
    root.append(meta)
    meta.remove()
  }
  if (ownsViewport) {
    declare()
    // Thẻ của trang đến sau thì khai đè lên
    let last = null, content = ''
    const watch = new MutationObserver(() => {
      const meta = [...document.querySelectorAll('meta[name=viewport i]')].at(-1)
      if (!meta || (meta === last && meta.content === content)) return
      ;[last, content] = [meta, meta.content]
      declare()
    })
    watch.observe(document, { childList: true, subtree: true })
    document.addEventListener('DOMContentLoaded', () => {
      watch.disconnect()
      if (document.head) watch.observe(document.head, { childList: true, subtree: true, attributeFilter: ['content'] })
    })
  }
  function viewport(e) {
    viewportContent = e.content
    if (ownsViewport) declare()
    return { ok: true }
  }

  // MARK: Tìm phần tử

  const up = el => el.assignedSlot || el.parentElement || el.getRootNode().host || null
  const near = (el, selector) => {
    while (el && !el.matches(selector)) el = up(el)
    return el
  }
  const chain = el => {
    const list = []
    for (; el; el = up(el)) list.push(el)
    return list
  }
  const isFrame = el => /^i?frame$/i.test(el?.tagName ?? '') && el.contentWindow

  /** Đi xuyên shadow root, trừ phần ruột của ô nhập. */
  function hit(x, y) {
    let root = document, el = null
    while (root) {
      const next = root.elementFromPoint(x, y)
      if (!next || next === el) break
      el = next
      root = /^(input|textarea|select)$/i.test(el.tagName) ? null : el.shadowRoot
    }
    return el
  }

  function active() {
    let el = document.activeElement
    while (el?.shadowRoot?.activeElement) el = el.shadowRoot.activeElement
    return el === document.body || el === document.documentElement ? null : el
  }

  // MARK: Tọa độ

  /** Frame chính nhận điểm theo view (px, py trong w × h); frame con nhận thẳng điểm CSS (x, y). */
  function place(e) {
    if (e.w === undefined) return { x: e.x, y: e.y, scale: 1 }
    const v = visualViewport, scale = e.w / v.width
    return { x: e.px / scale + v.offsetLeft, y: e.py / scale + v.offsetTop, scale }
  }

  function child(frame, p) {
    const r = frame.getBoundingClientRect(), style = getComputedStyle(frame)
    const s = r.width / frame.offsetWidth || 1
    filled = frame
    return {
      child: webkit.createJSHandle(frame.contentWindow),
      x: (p.x - r.left) / s - frame.clientLeft - (parseFloat(style.paddingLeft) || 0),
      y: (p.y - r.top) / s - frame.clientTop - (parseFloat(style.paddingTop) || 0),
      scale: p.scale * s,
    }
  }

  // MARK: Sự kiện chuột

  let hover = null, press = null, filled = null

  function fire(el, type, p, e = {}, extra) {
    const mods = e.mods ?? 0, pointer = type.startsWith('pointer')
    const init = {
      bubbles: !/(enter|leave)$/.test(type), cancelable: !/(enter|leave|cancel)$/.test(type), composed: true, view: window,
      clientX: p.x, clientY: p.y, screenX: p.x, screenY: p.y,
      button: e.button ?? (pointer ? -1 : 0), buttons: press ? (press.button === 2 ? 2 : 1) : 0, detail: e.clicks ?? 0,
      shiftKey: !!(mods & 1), ctrlKey: !!(mods & 2), altKey: !!(mods & 4), metaKey: !!(mods & 8), ...extra,
    }
    const usePointer = pointer || type === 'click' || type === 'contextmenu'
    if (usePointer) Object.assign(init, { pointerId: 1, pointerType: 'mouse', isPrimary: true })
    return el.dispatchEvent(new (usePointer ? PointerEvent : MouseEvent)(type, init))
  }

  function over(el, p, e) {
    if (el === hover) return
    const old = hover?.isConnected ? hover : null
    hover = el
    const before = chain(old), after = chain(el)
    for (const kind of ['pointer', 'mouse']) {
      if (old) {
        fire(old, kind + 'out', p, e, { relatedTarget: el })
        for (const x of before) if (!after.includes(x)) fire(x, kind + 'leave', p, e, { relatedTarget: el })
      }
      if (el) {
        fire(el, kind + 'over', p, e, { relatedTarget: old })
        for (const x of after.toReversed()) if (!before.includes(x)) fire(x, kind + 'enter', p, e, { relatedTarget: old })
      }
    }
  }

  function cursor(el) {
    if (!el) return ''
    const style = getComputedStyle(el).cursor
    if (style === 'pointer' || style === 'auto' && near(el, 'a[href],summary')) return 'pointer'
    return style === 'text' || style === 'auto' && (kindOf(el) !== 'none' || overText(el)) ? 'text' : ''
  }
  const overText = el => getComputedStyle(el).webkitUserSelect !== 'none' && !near(el, 'button,select,[role=button]') &&
    [...el.childNodes].some(n => n.nodeType === 3 && n.data.trim())

  const LINK = 'a[href],button,select,summary,label,input,textarea,[role=button],[draggable=true]'

  function pointer(e) {
    const p = place(e)
    if (e.type === 'cancel') return release()
    if (e.type === 'move' && press) return drag(p, e)
    if (e.type === 'up') return finish(p, e)
    const el = hit(p.x, p.y)
    if (isFrame(el)) {
      over(null, p, e)
      return child(el, p)
    }
    over(el, p, e)
    if (e.type === 'move') {
      if (el) { fire(el, 'pointermove', p, e); fire(el, 'mousemove', p, e) }
      return { doc, cursor: cursor(el) }
    }
    begin(el, p, e)
    return { doc, kind: kindOf(active()) }
  }

  function begin(el, p, e) {
    press = { target: el, button: e.button, clicks: e.clicks }
    found = null
    if (!el || near(el, ':disabled')) return
    // Trang chặn `pointerdown` thì trình duyệt thôi phát `mousedown`, nhưng vẫn đổi focus
    const allowed = fire(el, 'pointerdown', p, e) ? fire(el, 'mousedown', p, e) : true
    if (!allowed || e.button) return
    typed = ''
    setFocus(near(el, FOCUSABLE))
    const field = textField(el)
    if (field) {
      const at = offsetIn(field, p)
      if (at === null) return
      const from = e.mods & 1 ? field.selectionStart : at
      field.setSelectionRange(Math.min(from, at), Math.max(from, at))
      press.field = { el: field, at: from }
      if (e.clicks > 1) e.clicks > 2 ? field.select() : pickWord()
    } else if (el.matches('input[type=range]')) {
      press.range = el
      slide(p)
    } else if (kindOf(active()) !== 'none' || !near(el, LINK) && getComputedStyle(el).webkitUserSelect !== 'none') {
      const at = document.caretRangeFromPoint(p.x, p.y), s = getSelection()
      if (!at) return s.removeAllRanges()
      if (e.mods & 1 && s.rangeCount) s.extend(at.startContainer, at.startOffset)
      else s.setBaseAndExtent(at.startContainer, at.startOffset, at.startContainer, at.startOffset)
      press.text = true
      if (e.clicks === 2) pickWord()
      if (e.clicks > 2) { s.modify('move', 'backward', 'paragraphboundary'); s.modify('extend', 'forward', 'paragraphboundary') }
    }
    draw()
  }

  function pickWord() {
    const s = getSelection()
    s.modify('move', 'backward', 'word')
    s.modify('extend', 'forward', 'word')
    // WebKit tính cả dấu cách sau từ
    if (/\s$/.test(s.toString())) s.modify('extend', 'backward', 'character')
  }

  /** Trang đã gọi `setPointerCapture` thì mọi sự kiện về phần tử đó. */
  const captured = () => chain(press?.target).find(x => x.hasPointerCapture?.(1))

  function drag(p, e) {
    const el = hit(p.x, p.y)
    const target = captured() ?? (el && !isFrame(el) ? el : press.target)
    if (!target) return { doc }
    if (!captured()) over(target, p, e)
    fire(target, 'pointermove', p, e)
    fire(target, 'mousemove', p, e)
    if (press.range) slide(p)
    else if (press.field && press.clicks === 1) {
      const { el: field, at } = press.field, to = offsetIn(field, p)
      if (to !== null) field.setSelectionRange(Math.min(at, to), Math.max(at, to), to < at ? 'backward' : 'forward')
    } else if (press.text && press.clicks === 1) {
      const at = document.caretRangeFromPoint(p.x, p.y)
      if (at) getSelection().extend(at.startContainer, at.startOffset)
    }
    draw()
    return { doc }
  }

  function slide(p) {
    const el = press.range, r = el.getBoundingClientRect()
    const min = +(el.min || 0), max = +(el.max || 100)
    const old = el.value
    el.value = min + Math.max(0, Math.min(1, (p.x - r.left) / r.width)) * (max - min)
    if (el.value !== old) { press.slid = true; el.dispatchEvent(new Event('input', { bubbles: true, composed: true })) }
  }

  function finish(p, e) {
    const was = press, el = hit(p.x, p.y)
    if (!was) return { doc }
    const target = captured() ?? (el && !isFrame(el) ? el : was.target)
    press = null
    if (!target) return { doc }
    fire(target, 'pointerup', p, e)
    fire(target, 'mouseup', p, e)
    if (was.range && was.slid) was.range.dispatchEvent(new Event('change', { bubbles: true, composed: true }))
    if (!was.target || near(was.target, ':disabled')) return { doc }
    const ends = chain(target), at = chain(was.target).find(x => ends.includes(x))
    if (!at) return { doc }
    if (e.button === 2) {
      const allowed = fire(at, 'contextmenu', p, e)
      const link = near(at, 'a[href]')?.href
      return allowed ? { doc, menu: { href: link ?? null, text: getSelection().toString().slice(0, 1e5) } } : { doc }
    }
    if (near(at, 'input[type=date],input[type=time],input[type=month],input[type=week],input[type=datetime-local],input[type=color]')) {
      return { doc, needsTouch: true }
    }
    fire(at, 'click', p, e)
    if (e.clicks === 2) fire(at, 'dblclick', p, e)
    const select = near(at, 'select') ?? (near(at, 'label')?.control?.matches('select') ? near(at, 'label').control : null)
    check()
    return { doc, kind: kindOf(active()), ...(select && !select.disabled ? { select: options(select) } : {}) }
  }

  /** Ẩn tab, đổi cửa sổ, rút cáp: bỏ thao tác dở. */
  function release() {
    if (press?.target) fire(press.target, 'pointercancel', { x: 0, y: 0 })
    press = null
    over(null, { x: -1, y: -1 })
    return { doc }
  }

  // MARK: Danh sách chọn

  let chosen = null, chosenID = 0
  function options(select) {
    chosen = select
    const all = [...select.options].slice(0, 1000)
    return {
      doc, id: ++chosenID, index: select.selectedIndex, items: all.map(o => o.label.trim().slice(0, 200)),
      disabled: all.flatMap((o, i) => o.disabled || o.parentElement.disabled ? [i] : []),
    }
  }
  function choose(e) {
    if (e.doc !== doc || e.id !== chosenID || !chosen?.isConnected || !chosen.options[e.index]) return { ok: false }
    if (chosen.multiple) chosen.options[e.index].selected = !chosen.options[e.index].selected
    else chosen.selectedIndex = e.index
    for (const type of ['input', 'change']) chosen.dispatchEvent(new Event(type, { bubbles: true, composed: type === 'input' }))
    return { ok: true }
  }

  // MARK: Cuộn

  function wheel(e) {
    const p = place(e), el = e.own ? filled : hit(p.x, p.y)
    if (!e.own && isFrame(el)) return child(el, p)
    const dx = e.dx / p.scale, dy = e.dy / p.scale
    const root = document.scrollingElement ?? document.documentElement
    const boxes = [...new Set([...chain(el), root])]
    const where = () => boxes.map(b => b.scrollLeft + ',' + b.scrollTop).join()
    const before = where()
    if (el && !e.own) {
      // Google Maps chỉ nghe tên cũ `mousewheel`; WebKit chỉ tự đổi tên cho sự kiện thật
      for (const type of ['wheel', 'mousewheel']) {
        const event = new WheelEvent(type, {
          bubbles: true, cancelable: true, composed: true, view: window, clientX: p.x, clientY: p.y, deltaX: dx, deltaY: dy,
          ctrlKey: !!((e.mods ?? 0) & 2),
        })
        // WebKit có thể tự cuộn theo cả sự kiện giả: vị trí đã đổi thì thôi
        if (!el.dispatchEvent(event) || where() !== before) { draw(); return { doc, moved: true } }
      }
    }
    for (const box of boxes) {
      const style = getComputedStyle(box), isRoot = box === root
      const can = (flow, size, view) => size - view > 1 && (isRoot ? flow !== 'hidden' && flow !== 'clip' : /auto|scroll|overlay/.test(flow))
      const x = dx && can(style.overflowX, box.scrollWidth, box.clientWidth) ? dx : 0
      const y = dy && can(style.overflowY, box.scrollHeight, box.clientHeight) ? dy : 0
      if (!x && !y) continue
      const from = where()
      box.scrollBy({ left: x, top: y, behavior: 'instant' })
      if (where() !== from) { draw(); return { doc, moved: true } }
      if (/contain|none/.test(y ? style.overscrollBehaviorY : style.overscrollBehaviorX)) return { doc, moved: true }
    }
    return { doc, moved: false }
  }

  // MARK: Ô nhập và focus

  const FOCUSABLE = 'input:not([type=hidden]),textarea,select,button,a[href],area[href],summary,iframe,audio[controls],video[controls],' +
    '[tabindex],[contenteditable=""],[contenteditable=true],[contenteditable=plaintext-only]'
  const KINDS = { text: 'text', search: 'text', email: 'email', url: 'url', tel: 'number', number: 'number', password: 'password' }
  const secrets = new WeakSet()

  /** Ô đã từng là mật khẩu thì giữ là mật khẩu, dù trang bấm "Hiện mật khẩu". */
  function kindOf(el) {
    if (!el || el.disabled || el.readOnly) return 'none'
    if (el.isContentEditable) return 'multiline'
    if (el.localName === 'textarea') return 'multiline'
    if (el.localName !== 'input') return 'none'
    const kind = KINDS[el.type] ?? 'none'
    if (kind === 'password') secrets.add(el)
    if (secrets.has(el)) return 'password'
    if (kind !== 'none' && /one-time-code/.test(el.autocomplete)) return 'code'
    return kind === 'text' && /^(numeric|decimal|tel)$/.test(el.inputMode) ? 'number' : kind
  }
  const textField = el => kindOf(el) !== 'none' && !el.isContentEditable ? el : null

  let focused = null, valueAtFocus = ''

  /** Trang không có focus thật (bàn phím nằm ở iPhone) thì WebKit im lặng: tự phát sự kiện còn thiếu. */
  function setFocus(el) {
    const old = active()
    if (el && !el.matches(FOCUSABLE)) el = null
    if (el === old) return
    const seen = new Set()
    const note = event => seen.add(event.type)
    const types = ['blur', 'focusout', 'focus', 'focusin', 'change']
    types.forEach(t => window.addEventListener(t, note, true))
    if (el) el.focus({ preventScroll: true })
    else old?.blur()
    types.forEach(t => window.removeEventListener(t, note, true))
    const now = active()
    if (old && old !== now) {
      if (!seen.has('change') && old === focused && 'value' in old && old.value !== valueAtFocus) {
        old.dispatchEvent(new Event('change', { bubbles: true }))
      }
      if (!seen.has('blur')) focusEvents(old, ['blur', 'focusout'], now)
    }
    if (now && now !== old && !seen.has('focus')) focusEvents(now, ['focus', 'focusin'], old)
    check()
  }
  function focusEvents(el, types, relatedTarget) {
    for (const t of types) el.dispatchEvent(new FocusEvent(t, { bubbles: t.length > 5, composed: true, relatedTarget }))
  }

  /** Báo app mỗi khi ô đang nhận chữ đổi. Không bao giờ gửi giá trị trong ô. */
  let reported = 'none', reportedEl = null
  function check() {
    const el = active(), kind = kindOf(el)
    if (el !== focused) { focused = el; valueAtFocus = el?.value ?? ''; typed = '' }
    if (kind !== reported || kind !== 'none' && el !== reportedEl) {
      reported = kind
      reportedEl = el
      webkit.messageHandlers.dexFocus.postMessage({ doc, kind })
    }
    draw()
  }
  document.addEventListener('focusin', check, true)
  document.addEventListener('focusout', () => setTimeout(check), true)
  // Trang có thể tự đổi focus mà không có sự kiện nào khi web view không giữ focus
  setInterval(check, 250)

  // MARK: Gõ chữ

  /** Chữ app đã gõ từ lúc đặt dấu nháy: chỉ được xóa trong phần này. */
  let typed = ''
  const plain = s => s.replace(/\u00a0/g, ' ')

  function edit(e) {
    const el = active()
    if (e.doc !== doc || kindOf(el) === 'none') return { ok: false }
    if (e.deleteCount > typed.length) return { ok: false }
    if (e.deleteCount && !selectBack(el, e.deleteCount, typed.slice(-e.deleteCount))) return { ok: false }
    const single = !e.deleteCount && [...e.insert].length === 1 ? keyOf(e.insert) : { key: 'Unidentified', code: '', keyCode: 229 }
    const allowed = fireKey(el, 'keydown', single)
    if (!allowed && single.keyCode !== 229) { fireKey(el, 'keyup', single); return { ok: false } }
    if (!(e.insert ? insert(el, e.insert) : erase(el, e.deleteCount))) return { ok: false }
    typed = typed.slice(0, typed.length - e.deleteCount) + e.insert
    fireKey(el, 'keyup', single)
    check()
    return { ok: true }
  }

  /** Bôi đen `count` đơn vị UTF-16 ngay trước dấu nháy, chỉ khi đúng là `expected`. */
  function selectBack(el, count, expected) {
    if (!el.isContentEditable && el.selectionStart !== null) {
      const end = el.selectionStart
      if (plain(el.value.slice(end - count, end)) !== plain(expected) || end < count) return false
      el.setSelectionRange(end - count, end)
      return true
    }
    // Ô email, số không cho đọc vị trí: dấu nháy luôn ở cuối phần vừa gõ
    const s = getSelection()
    if (!el.isContentEditable) {
      if (!el.value.endsWith(expected)) return false
      for (const _ of expected) s.modify('extend', 'backward', 'character')
      return true
    }
    s.collapseToEnd()
    for (let n = 0; n < count && s.toString().length < count; n++) s.modify('extend', 'backward', 'character')
    if (plain(s.toString()) === plain(expected)) return true
    s.collapseToEnd()
    return false
  }

  /** Xóa cả vùng chọn thì WebKit xóa luôn dấu cách trước từ, nên xóa lùi từng chữ. */
  function erase(el, count) {
    if (!count) return true
    const letters = [...new Intl.Segmenter().segment(typed.slice(-count))].length
    if (el.isContentEditable || el.selectionStart === null) getSelection().collapseToEnd()
    else el.setSelectionRange(el.selectionEnd, el.selectionEnd)
    for (let n = 0; n < letters; n++) if (!document.execCommand('delete')) return false
    return true
  }

  function insert(el, text) {
    if (document.execCommand('insertText', false, text)) return true
    if (el.isContentEditable || el.selectionStart === null) return false
    el.setRangeText(text, el.selectionStart, el.selectionEnd, 'end')
    el.dispatchEvent(new InputEvent('input', { bubbles: true, composed: true, data: text, inputType: 'insertText' }))
    return true
  }

  const CODES = {
    Enter: 13, Tab: 9, Escape: 27, Backspace: 8, Delete: 46, ArrowLeft: 37, ArrowUp: 38, ArrowRight: 39, ArrowDown: 40, Home: 36, End: 35,
  }
  function keyOf(key) {
    if (CODES[key]) return { key, code: key, keyCode: CODES[key] }
    if (key === ' ') return { key, code: 'Space', keyCode: 32 }
    const upper = key.toUpperCase()
    if (/^[A-Z]$/.test(upper)) return { key, code: 'Key' + upper, keyCode: upper.charCodeAt(0) }
    if (/^\d$/.test(key)) return { key, code: 'Digit' + key, keyCode: key.charCodeAt(0) }
    return { key, code: '', keyCode: 229 }
  }
  function fireKey(el, type, k, mods = 0) {
    return (el ?? document.body ?? document.documentElement).dispatchEvent(new KeyboardEvent(type, {
      bubbles: true, cancelable: true, composed: true, view: window, ...k, which: k.keyCode,
      shiftKey: !!(mods & 1), ctrlKey: !!(mods & 2), altKey: !!(mods & 4), metaKey: !!(mods & 8),
    }))
  }

  function key(e) {
    if (e.doc !== doc) return { ok: false }
    const el = active(), k = keyOf(e.key), mods = e.mods ?? 0
    typed = ''
    const allowed = fireKey(el, 'keydown', k, mods)
    const extra = allowed ? act(el, e.key, mods) : undefined
    fireKey(active(), 'keyup', k, mods)
    check()
    return { ok: true, ...extra }
  }

  function act(el, name, mods) {
    const typing = kindOf(el) !== 'none', shift = mods & 1, s = getSelection()
    if (mods & 10) {
      if (name === 'a') el && 'select' in el ? el.select() : document.execCommand('selectAll')
      if (name === 'c' && kindOf(el) !== 'password') document.execCommand('copy')
      if (name === 'x' && kindOf(el) !== 'password') document.execCommand('cut')
      if (name === 'z') document.execCommand(shift ? 'redo' : 'undo')
      if (!name.startsWith('Arrow')) return
    }
    switch (name) {
      case 'Enter': return enter(el, shift)
      case 'Tab': return tab(shift)
      case 'Backspace': if (typing) document.execCommand('delete'); return
      case 'Delete': if (typing) document.execCommand('forwardDelete'); return
      case ' ':
        if (el?.matches('button,summary,input[type=checkbox],input[type=radio],[role=button]')) el.click()
        else if (!typing) scrollPage(0, innerHeight * (shift ? -0.85 : 0.85))
        return
    }
    const forward = /Right|Down|End/.test(name), vertical = /Up|Down/.test(name), edge = /Home|End/.test(name)
    if (!vertical && !edge && !/Left|Right/.test(name)) return
    if (typing) {
      const unit = edge ? 'lineboundary' : mods & 8 ? (vertical ? 'documentboundary' : 'lineboundary')
        : vertical ? (el.localName === 'input' ? 'lineboundary' : 'line') : mods & 4 ? 'word' : 'character'
      s.modify(shift ? 'extend' : 'move', forward ? 'forward' : 'backward', unit)
    } else if (edge) scrollPage(0, forward ? 1e9 : -1e9)
    else vertical ? scrollPage(0, forward ? 60 : -60) : scrollPage(forward ? 60 : -60, 0)
  }
  const scrollPage = (dx, dy) => {
    filled = hover ?? document.body
    wheel({ own: true, x: 0, y: 0, dx, dy })
  }

  function enter(el, shift) {
    if (!el) return
    if (el.localName === 'select') return { select: options(el) }
    if (el.isContentEditable) document.execCommand(shift ? 'insertLineBreak' : 'insertParagraph')
    else if (el.localName === 'textarea') insert(el, '\n')
    else if (el.localName !== 'input') el.click()
    else {
      const form = el.form
      fireKey(el, 'keypress', keyOf('Enter'))
      if (el.value !== valueAtFocus) {
        valueAtFocus = el.value
        el.dispatchEvent(new Event('change', { bubbles: true }))
      }
      if (!form) return
      const button = [...form.elements].find(x => x.type === 'submit' || x.type === 'image')
      if (button) { if (!button.disabled) button.click() }
      else if ([...form.elements].filter(x => x.localName === 'input' && KINDS[x.type]).length < 2) form.requestSubmit()
    }
  }

  function tab(shift) {
    const all = [...document.querySelectorAll(FOCUSABLE)].filter(x => x.tabIndex >= 0 && !x.disabled && x.localName !== 'iframe' && x.checkVisibility())
    const list = [...all.filter(x => x.tabIndex > 0).sort((a, b) => a.tabIndex - b.tabIndex), ...all.filter(x => x.tabIndex === 0)]
    if (!list.length) return
    const i = list.indexOf(document.activeElement)
    const next = i < 0 ? (shift ? list.length - 1 : 0) : (i + (shift ? -1 : 1) + list.length) % list.length
    setFocus(list[next])
    list[next].scrollIntoView({ block: 'nearest', inline: 'nearest', behavior: 'instant' })
    if (textField(list[next])) list[next].select()
  }

  // MARK: Dấu nháy và vùng chọn

  // iOS chỉ vẽ hai thứ này khi web view giữ bàn phím, nên tự vẽ. Lớp này đóng kín và không nhận chuột.
  let overlay = null, layer = null, drawn = '', visible = true
  // Chỗ vừa tìm thấy. Không để làm vùng chọn, vì iOS sẽ vẽ thêm hai chấm kéo của nó
  let found = null

  /** Bản sao vô hình của ô nhập, để đo vị trí từng chữ. */
  function mirror(field, measure) {
    const style = getComputedStyle(field), r = field.getBoundingClientRect(), box = document.createElement('div')
    const multiline = field.localName === 'textarea'
    for (const name of ['font', 'letterSpacing', 'wordSpacing', 'textIndent', 'textTransform', 'textAlign', 'direction', 'tabSize', 'padding', 'borderWidth']) {
      box.style[name] = style[name]
    }
    Object.assign(box.style, {
      position: 'fixed', boxSizing: 'border-box', borderStyle: 'solid', borderColor: 'transparent', color: 'transparent', overflow: 'hidden',
      left: r.left + 'px', top: r.top + 'px', width: r.width - (multiline ? field.offsetWidth - field.clientWidth - 2 * field.clientLeft : 0) + 'px',
      height: r.height + 'px', whiteSpace: multiline ? 'pre-wrap' : 'pre', overflowWrap: 'break-word',
      lineHeight: multiline ? style.lineHeight : field.clientHeight - parseFloat(style.paddingTop) - parseFloat(style.paddingBottom) + 'px',
    })
    const secret = secrets.has(field) && field.type === 'password'
    const text = document.createTextNode((secret ? '•'.repeat(field.value.length) : field.value) + '\u200b')
    box.append(text)
    stage().append(box)
    box.scrollLeft = field.scrollLeft
    box.scrollTop = field.scrollTop
    const range = document.createRange()
    const rect = i => {
      range.setStart(text, i)
      range.setEnd(text, i + 1)
      return range.getBoundingClientRect()
    }
    try { return measure(rect, text.length - 1, range, text, r) } finally { box.remove() }
  }

  function offsetIn(field, p) {
    if (field.selectionStart === null) return null
    return mirror(field, (rect, count) => {
      let low = 0, high = count
      while (low < high) {
        const middle = (low + high) >> 1, r = rect(middle)
        if (r.top > p.y && field.localName === 'textarea' || (r.bottom > p.y || field.localName !== 'textarea') && r.left + r.width / 2 > p.x) high = middle
        else low = middle + 1
      }
      return low
    })
  }

  function stage() {
    if (!overlay?.isConnected) {
      overlay = document.createElement('div')
      overlay.style.cssText = 'all:initial;position:fixed;inset:0;z-index:2147483647;pointer-events:none;overflow:hidden'
      overlay.setAttribute('aria-hidden', 'true')
      layer = document.createElement('div')
      overlay.attachShadow({ mode: 'closed' }).append(layer)
      document.documentElement.append(overlay)
    }
    return layer
  }

  function boxes() {
    if (found) return { ranges: [...found.getClientRects()].map(b => [b.left, b.top, b.width, b.height]) }
    const el = active(), s = getSelection()
    if (textField(el)) {
      const [from, to] = el.selectionStart === null ? [el.value.length, el.value.length] : [el.selectionStart, el.selectionEnd]
      return mirror(el, (rect, count, range, text, r) => {
        const clip = b => {
          const left = Math.max(b.left, r.left), right = Math.min(b.right, r.right)
          const top = Math.max(b.top, r.top), bottom = Math.min(b.bottom, r.bottom)
          return right >= left && bottom > top ? [left, top, right - left, bottom - top] : null
        }
        if (from === to) {
          const b = rect(Math.min(from, count)), size = parseFloat(getComputedStyle(el).fontSize) * 1.2
          const middle = (b.top + b.bottom) / 2
          return { caret: clip({ left: b.left, right: b.left, top: middle - size / 2, bottom: middle + size / 2 }), ranges: [] }
        }
        range.setStart(text, from)
        range.setEnd(text, to)
        return { ranges: [...range.getClientRects()].map(clip).filter(Boolean) }
      })
    }
    if (!s.rangeCount) return { ranges: [] }
    const range = s.getRangeAt(0)
    if (!s.isCollapsed) return { ranges: [...range.getClientRects()].slice(0, 500).map(b => [b.left, b.top, b.width, b.height]) }
    if (kindOf(el) === 'none') return { ranges: [] }
    // Dòng trống không có khung chữ: lấy khung của phần tử chứa dấu nháy
    let b = range.getClientRects()[0]
    if (!b) {
      const node = range.startContainer, at = node.childNodes?.[range.startOffset] ?? node
      const host = at.nodeType === 1 ? at : at.parentElement
      const h = host.getBoundingClientRect(), size = parseFloat(getComputedStyle(host).fontSize) * 1.2
      b = { left: h.left + (parseFloat(getComputedStyle(host).paddingLeft) || 0), top: h.top, height: Math.min(h.height, size) || size }
    }
    return { caret: [b.left, b.top, 0, b.height], ranges: [] }
  }

  function draw() {
    const { caret, ranges } = visible ? boxes() : { ranges: [] }
    const next = JSON.stringify([caret, ranges, !!found])
    if (next === drawn && (overlay?.isConnected || !caret && !ranges.length)) return
    drawn = next
    if (!caret && !ranges.length && !overlay) return
    // Đặt kiểu bằng thuộc tính, vì thẻ style có thể bị CSP của trang chặn
    const mark = ([x, y, w, h], color) => {
      const el = document.createElement('div')
      Object.assign(el.style, { position: 'fixed', left: x + 'px', top: y + 'px', width: w + 'px', height: h + 'px', background: color })
      return el
    }
    const marks = ranges.map(r => mark(r, found ? '#ffb80040' : '#0070f547'))
    // Nền nhạt cho dễ đọc, viền đậm cho dễ thấy, trang sáng hay tối đều được
    if (found) for (const el of marks) Object.assign(el.style, { borderRadius: '3px', boxShadow: '0 0 0 2px #ffa800' })
    if (caret) marks.push(mark([caret[0], caret[1], 2, caret[3]], '#0070f5'))
    stage().replaceChildren(...marks)
    if (caret) marks.at(-1).animate([{ opacity: 1 }, { opacity: 1, offset: 0.5 }, { opacity: 0, offset: 0.5 }, { opacity: 0 }], { duration: 1060, iterations: Infinity })
  }
  let queued = false
  const redraw = () => {
    if (queued) return
    queued = true
    requestAnimationFrame(() => { queued = false; draw() })
  }
  document.addEventListener('selectionchange', redraw)
  window.addEventListener('scroll', redraw, { capture: true, passive: true })
  window.addEventListener('resize', redraw)

  /** Cửa sổ không còn được dùng thì thôi hiện dấu nháy. */
  function show(e) {
    visible = e.on
    if (!e.on) release()
    draw()
    return { doc, kind: kindOf(active()) }
  }

  // MARK: Tìm trong trang, logo

  // shortcut: chỉ tìm trong khung chính, khi cần chữ trong khung nhúng thì đi từng khung như chuột
  function find(e) {
    const s = getSelection()
    visible = true
    active()?.blur()
    // Chữ nằm trong ô nhập thì khoảng chọn rỗng, phải để nguyên vùng chọn mới tìm tiếp được
    const resumes = found && !found.collapsed && found.startContainer.isConnected
    if (resumes) { s.removeAllRanges(); s.addRange(found) }
    // Gõ thêm chữ thì so lại từ chỗ đang đứng, không nhảy sang chỗ sau
    if (!e.step && s.rangeCount) s.collapseToStart()
    const ok = !!e.text && window.find(e.text, false, e.step < 0, true)
    found = ok && s.rangeCount ? s.getRangeAt(0).cloneRange() : null
    if (!found || !found.collapsed) s.removeAllRanges()
    if (found) {
      const range = found, r = range.getBoundingClientRect(), v = visualViewport
      // Chừa phần trên cho thanh cố định của trang và ô tìm
      if (r.top < 70 || r.bottom > v.height - 20 || r.left < 0 || r.right > v.width) {
        range.startContainer.parentElement?.scrollIntoView({ block: 'center', inline: 'nearest', behavior: 'instant' })
      }
    }
    draw()
    return { doc, found: ok }
  }

  function icon() {
    const size = l => parseInt(l.sizes?.value) || (/apple/i.test(l.rel) ? 180 : 0)
    const links = [...document.querySelectorAll('link[rel~=icon i],link[rel^=apple-touch-icon i]')]
      .filter(l => l.href.startsWith('https:') && !/svg/i.test(l.type) && !/\.svg\b/i.test(l.href))
    return { icon: links.sort((a, b) => size(b) - size(a))[0]?.href ?? origin + '/apple-touch-icon.png' }
  }

  // MARK: Toàn màn hình

  // iPhone không có Fullscreen API, nên `site.js` xin qua sự kiện, app cho phép thì phần tử phủ kín trang.
  let full = null, asked = null, saved = []
  document.addEventListener('dex-fs-on', event => {
    asked = event.composedPath()[0]
    webkit.messageHandlers.dexFullscreen.postMessage({ on: true })
  }, true)
  document.addEventListener('dex-fs-off', () => webkit.messageHandlers.dexFullscreen.postMessage({ on: false }), true)

  function cover(el, on) {
    for (const [x, css] of saved) x.style.cssText = css
    saved = []
    full = on ? el : null
    // Trang xin cho cả `<html>` (YouTube): gốc đã kín cửa sổ, trang tự xếp trình phát. Phủ thêm thì hai bên giẫm nhau
    if (!on || el === document.documentElement) return
    const set = (x, style) => {
      saved.push([x, x.style.cssText])
      for (const [name, value] of Object.entries(style)) x.style.setProperty(name, value, 'important')
    }
    set(el, {
      position: 'fixed', inset: '0', width: '100%', height: '100%', 'max-width': 'none', 'max-height': 'none', margin: '0', border: '0',
      transform: 'none', 'z-index': '2147483646', background: '#000', ...(el.localName === 'video' ? { 'object-fit': 'contain' } : {}),
    })
    // Khung cha có `transform`, `filter`… thì `position: fixed` chỉ phủ được khung cha đó
    for (const x of chain(up(el))) {
      if (x !== document.documentElement) {
        set(x, { transform: 'none', filter: 'none', 'backdrop-filter': 'none', perspective: 'none', contain: 'none', 'container-type': 'normal', 'will-change': 'auto', 'clip-path': 'none', 'z-index': '2147483646' })
      } else set(x, { overflow: 'hidden' })
    }
  }

  function fullscreen(e) {
    if (e.child) { if (isFrame(filled)) cover(filled, e.on); return { ok: true } }
    const el = e.on ? asked : full ?? asked
    asked = null
    if (e.on && !el?.isConnected) return { ok: false }
    cover(el, e.on)
    ;(el?.isConnected ? el : document).dispatchEvent(new Event(e.on ? 'dex-fs-done' : 'dex-fs-end', { bubbles: true, composed: true }))
    return { ok: true }
  }

  globalThis.dex = { pointer, wheel, edit, key, choose, show, fullscreen, viewport, find, icon }
})()
