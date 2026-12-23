(function(){
 var d = document, r = {}, b = d.body, h = d.documentElement;
 try {
  r.url = location.href.slice(0, 300); r.title = (d.title || '').slice(0, 100); r.rs = d.readyState;
  r.iw = innerWidth; r.ih = innerHeight; r.sw = h.scrollWidth; r.sh = Math.max(h.scrollHeight, b ? b.scrollHeight : 0); r.sy = Math.round(scrollY);
  var t = b ? (b.innerText || '') : ''; r.text = t.length; r.head = t.replace(/\s+/g, ' ').slice(0, 220);
  var inView = function(q){ return q.width > 1 && q.height > 1 && q.bottom > 0 && q.top < innerHeight && q.right > 0 && q.left < innerWidth; };
  var im = [].slice.call(d.images); r.img = im.length;
  r.imgBroken = im.filter(function(i){ return i.complete && i.naturalWidth === 0 && (i.currentSrc || i.src) && inView(i.getBoundingClientRect()); }).length;
  r.imgPending = im.filter(function(i){ return !i.complete && inView(i.getBoundingClientRect()); }).length;
  r.imgView = im.filter(function(i){ return inView(i.getBoundingClientRect()); }).length;
  r.vid = [].slice.call(d.querySelectorAll('video')).slice(0, 5).map(function(v){ return {e: v.error ? v.error.code : 0, rs: v.readyState, p: v.paused, w: Math.round(v.getBoundingClientRect().width), s: (v.currentSrc || v.src || '').slice(0, 50)}; });
  r.ifr = d.querySelectorAll('iframe').length;
  r.ovB = b ? getComputedStyle(b).overflowY : ''; r.ovH = getComputedStyle(h).overflowY;
  // scroll boxes inside the page
  var inner = 0, best = 0, bestMax = 0;
  var all = d.querySelectorAll('div,main,section,ul,article');
  for (var i = 0; i < all.length && i < 4000; i++) { var e = all[i];
   if (e.scrollHeight > e.clientHeight + 40 && e.clientHeight > innerHeight * 0.4 && e.clientWidth > innerWidth * 0.3) {
    var o = getComputedStyle(e).overflowY; if (o === 'auto' || o === 'scroll') { inner += e.scrollTop; var a = e.clientWidth * e.clientHeight; if (a > best) { best = a; bestMax = e.scrollHeight - e.clientHeight; } } } }
  r.inTop = Math.round(inner); r.inMax = bestMax; r.inArea = +(best / (innerWidth * innerHeight)).toFixed(2);
  // what covers the screen: 12 x 7 points
  var n = 0, fixed = 0, empty = 0, fr = 0, who = {};
  for (var y = 0; y < 7; y++) { for (var x = 0; x < 12; x++) { n++;
   var p = d.elementFromPoint((x + .5) * innerWidth / 12, (y + .5) * innerHeight / 7);
   if (!p || p === b || p === h) { empty++; continue; }
   if (p.tagName === 'IFRAME') { fr++; }
   for (var q = p; q && q !== b; q = q.parentElement) { if (getComputedStyle(q).position === 'fixed') { fixed++; var k = q.tagName + '#' + q.id + '.' + String(q.className && q.className.baseVal === undefined ? q.className : '').slice(0, 50); who[k] = (who[k] || 0) + 1; break; } } } }
  r.empty = +(empty / n).toFixed(2); r.fixed = +(fixed / n).toFixed(2); r.frame = +(fr / n).toFixed(2);
  var ks = Object.keys(who).sort(function(a, c){ return who[c] - who[a]; }); r.fixedBy = ks[0] || '';
  // text size on screen
  var w = d.createTreeWalker(b || h, NodeFilter.SHOW_TEXT), c = 0, sizes = [], node;
  while ((node = w.nextNode()) && c < 6000 && sizes.length < 400) { c++; if (node.nodeValue.trim().length < 2 || !node.parentElement) { continue; }
   if (inView(node.parentElement.getBoundingClientRect())) { sizes.push(parseFloat(getComputedStyle(node.parentElement).fontSize)); } }
  sizes.sort(function(a, c){ return a - c; }); r.font = sizes.length ? sizes[sizes.length >> 1] : 0; r.fontN = sizes.length;
  var nv = performance.getEntriesByType('navigation')[0];
  if (nv) { r.nav = {ttfb: Math.round(nv.responseStart), dcl: Math.round(nv.domContentLoadedEventEnd), load: Math.round(nv.loadEventEnd), bytes: nv.transferSize || 0}; }
  r.resN = performance.getEntriesByType('resource').length; r.dom = d.getElementsByTagName('*').length;
  // 앱이 풀어 준 그림(data: 주소로 바뀐다)
  r.dataN = im.filter(function(i){ return i.naturalWidth > 8 && /^data:image\/(png|jpeg)/.test(i.src) && i.src.length > 2000; }).length;
  // 그림 형식: 깨진 그림의 주소와, webp 가 그려진 수·깨진 수
  var src = function(i){ return i.currentSrc || i.src || ''; }, bad = im.filter(function(i){ return i.complete && i.naturalWidth === 0 && src(i); });
  r.badN = bad.length; r.bad = bad.slice(0, 15).map(function(i){ return src(i).slice(0, 160); });
  r.okN = im.filter(function(i){ return i.naturalWidth > 0; }).length;
  r.webpOk = im.filter(function(i){ return i.naturalWidth > 0 && /webp/i.test(src(i)); }).length;
  r.webpBad = bad.filter(function(i){ return /webp/i.test(src(i)); }).length;
  if (/pressian|wikipedia|dcinside/.test(location.hostname)) {
   if (!window.__fmt) { window.__fmt = {}; var T = {"png": "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAEElEQVR4nGP8z4AATAxEcQAz0QEHOoQ+uAAAAABJRU5ErkJggg==", "jpeg": "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAAEAAQDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDi6KKK+ZP3E//Z", "gif": "data:image/gif;base64,R0lGODdhBAAEAIEAAP8AAAAAAAAAAAAAACwAAAAABAAEAAAICQABCBxIsCCAgAA7", "webp-lossy": "data:image/webp;base64,UklGRjoAAABXRUJQVlA4IC4AAADQAQCdASoEAAQAAoBCJaACdLoB+AADsAD+73bX/hVuGIZqv/vYL7sF92C/1sAA", "webp-lossless": "data:image/webp;base64,UklGRhwAAABXRUJQVlA4TA8AAAAvA8AAAAcQ/Y/+ByKi/wEA", "webp-alpha": "data:image/webp;base64,UklGRl4AAABXRUJQVlA4WAoAAAAQAAAAAwAAAwAAQUxQSAoAAAABB1CtiAhERP8DVlA4IC4AAADQAQCdASoEAAQAAoBCJaACdLoB+AADsAD+73bX/hVuGIZqv/vYL7sF92C/1sAA", "webp-anim": "data:image/webp;base64,UklGRsQAAABXRUJQVlA4WAoAAAACAAAAAwAAAwAAQU5JTQYAAAAAAAAAAABBTk1GSgAAAAAAAAAAAAMAAAMAAAAAAAJWUDggMgAAADABAJ0BKgQABAABQCYloAADcAD+8ut///mwP/bz/wR6Af//0uD//pcH//S4P/SkAAAAQU5NRkYAAAAAAAAAAAADAAADAAAAAAAAVlA4IC4AAAA0AQCdASoEAAQAAAAmJaAAA3AA/vtV4///S4P/+lwf/9Lg/9Lg//rV5Vesq6AA", "avif": "data:image/avif;base64,AAAAIGZ0eXBhdmlmAAAAAGF2aWZtaWYxbWlhZk1BMUIAAADrbWV0YQAAAAAAAAAhaGRscgAAAAAAAAAAcGljdAAAAAAAAAAAAAAAAAAAAAAOcGl0bQAAAAAAAQAAAB5pbG9jAAAAAEQAAAEAAQAAAAEAAAETAAAAKgAAAChpaW5mAAAAAAABAAAAGmluZmUCAAAAAAEAAGF2MDFDb2xvcgAAAABqaXBycAAAAEtpcGNvAAAAFGlzcGUAAAAAAAAABAAAAAQAAAAQcGl4aQAAAAADCAgIAAAADGF2MUOBAAwAAAAAE2NvbHJuY2x4AAEADQAGgAAAABdpcG1hAAAAAAAAAAEAAQQBAoMEAAAAMm1kYXQSAAoIGAR9ogIaDQgyHBTHh4ZlAgggnlAAAABIWtlc1jIgMQsbXgqRN4A="};
    Object.keys(T).forEach(function(k){ var g = new Image(); g.onload = function(){ window.__fmt[k] = g.naturalWidth; }; g.onerror = function(){ window.__fmt[k] = 'error'; }; g.src = T[k]; }); }
   r.fmt = window.__fmt;
  }
  r.sv = window.__sv || null;
 } catch (x) { r.probeError = String(x); }
 return JSON.stringify(r);
})()
