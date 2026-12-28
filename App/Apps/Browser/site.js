// Chạy trong world của trang. Trang đang hiện trên màn hình rời và dùng con trỏ, nên báo đúng như vậy:
// không báo thì YouTube, Facebook… thấy màn hình cảm ứng và đưa bản điện thoại.
(() => {
  // Trang đăng nhập Google để nguyên bản, không đụng gì
  if (/(^|\.)accounts\.(google|youtube)\.com$/.test(location.hostname)) return
  // Trang không khai `viewport` thì WebKit trên iPhone xếp rộng 980 rồi phóng to cho vừa, cửa sổ rộng mấy cũng vậy.
  // Khai sẵn theo bề rộng cửa sổ, như trên máy tính. WebKit nhận ngay lúc gắn vào nên gỡ luôn; thẻ của trang đến sau thì theo thẻ đó
  if (window === top && document.documentElement) {
    const declare = () => {
      const meta = document.createElement('meta')
      meta.name = 'viewport'
      meta.content = 'width=device-width'
      document.documentElement.append(meta)
      meta.remove()
    }
    declare()
    // Thẻ khai số cứng (Wikipedia: `width=1120`) cũng bị phóng to như vậy, mà trên máy tính thì vô hiệu: khai đè lên
    const seen = new MutationObserver(() => {
      const meta = document.querySelector('meta[name=viewport i]')
      if (!meta) return
      seen.disconnect()
      if (/\bwidth\s*=\s*\d/i.test(meta.content)) declare()
    })
    seen.observe(document, { childList: true, subtree: true })
    document.addEventListener('DOMContentLoaded', () => seen.disconnect())
  }
  const define = (target, name, get) => {
    try { Object.defineProperty(target, name, { configurable: true, get }) } catch {}
  }
  define(Navigator.prototype, 'maxTouchPoints', () => 0)
  for (const target of [window, Document.prototype, Element.prototype, HTMLElement.prototype]) {
    for (const name of ['ontouchstart', 'ontouchmove', 'ontouchend', 'ontouchcancel']) delete target[name]
  }
  const { width, height } = __SCREEN__
  for (const [name, value] of Object.entries({ width, height, availWidth: width, availHeight: height })) define(Screen.prototype, name, () => value)
  const match = window.matchMedia
  window.matchMedia = query => {
    const list = match.call(window, query)
    const found = /\((?:any-)?(pointer|hover):\s*(\w+)\)/i.exec(query)
    if (found && /^\s*\([^()]*\)\s*$/.test(query)) define(list, 'matches', () => /^(fine|hover)$/i.test(found[2]))
    return list
  }

  // iPhone không có Fullscreen API cho phần tử: xin app qua sự kiện, xem `page.js`
  let current = null, waiting = null
  const changed = target => {
    for (const type of ['fullscreenchange', 'webkitfullscreenchange']) target.dispatchEvent(new Event(type, { bubbles: true, composed: true }))
    window.dispatchEvent(new Event('resize'))
  }
  document.addEventListener('dex-fs-done', event => {
    current = event.composedPath()[0]
    waiting?.()
    // Chờ cửa sổ đổi cỡ xong rồi mới báo, để trang đo đúng
    setTimeout(() => current && changed(current), 150)
  })
  document.addEventListener('dex-fs-end', () => {
    const old = current
    current = null
    waiting?.()
    setTimeout(() => changed(old?.isConnected ? old : document), 150)
  })
  const ask = (target, type) => new Promise(resolve => {
    waiting = resolve
    target.dispatchEvent(new Event(type, { bubbles: true, composed: true }))
  })
  // YouTube xin cho cả trang: trên iPhone thì lấy video trong trình phát
  const player = el => el === document.documentElement || el === document.body
    ? document.querySelector('#movie_player, .html5-video-player, .video-js, .plyr, .jwplayer') ?? el : el
  // Có chạm thật tức là trang đang mở trên iPhone: dùng trình phát của iOS, xoay ngang được
  const native = HTMLVideoElement.prototype.webkitEnterFullscreen
  let touched = -Infinity
  window.addEventListener('touchend', event => { if (event.isTrusted) touched = performance.now() }, { capture: true, passive: true })
  const enter = function () {
    if (current) return exit()
    const el = player(this), video = el.localName === 'video' ? el : el.querySelector('video')
    if (!native || !video || performance.now() - touched > 1000) return ask(this, 'dex-fs-on')
    native.call(video)
    return Promise.resolve()
  }
  const exit = () => ask(document, 'dex-fs-off')
  for (const name of ['requestFullscreen', 'webkitRequestFullscreen', 'webkitRequestFullScreen']) Element.prototype[name] = enter
  for (const name of ['webkitEnterFullscreen', 'webkitEnterFullScreen']) HTMLVideoElement.prototype[name] = enter
  for (const name of ['webkitExitFullscreen', 'webkitExitFullScreen']) HTMLVideoElement.prototype[name] = exit
  for (const name of ['exitFullscreen', 'webkitExitFullscreen', 'webkitCancelFullScreen']) Document.prototype[name] = exit
  for (const name of ['fullscreenElement', 'webkitFullscreenElement', 'webkitCurrentFullScreenElement']) define(Document.prototype, name, () => current)
  for (const name of ['fullscreenEnabled', 'webkitFullscreenEnabled']) define(Document.prototype, name, () => true)
  define(Document.prototype, 'webkitIsFullScreen', () => !!current)
  define(HTMLVideoElement.prototype, 'webkitSupportsFullscreen', () => true)
  define(HTMLVideoElement.prototype, 'webkitDisplayingFullscreen', function () { return current === this })
})()
