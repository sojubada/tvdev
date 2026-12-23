(function(minY){
 function site(h){ var p = h.split('.'); var k = /^(co|or|go|ne|ac|com|re)$/.test(p[p.length - 2] || '') && p.length > 2 ? 3 : 2; return p.slice(-k).join('.'); }
 var out = [], seen = 0, hit = 0, here = location.href.split('#')[0];
 var bad = /log-?in|log-?out|sign-?(in|up|out)|join|regist|member|cart|order|buy|pay|checkout|delete|download|\.(pdf|zip|hwp|apk|exe|dmg)(\?|$)|oauth|auth|account|captcha|subscribe|\/(rss|feed)/i;
 var a = document.querySelectorAll('a[href]');
 for (var i = 0; i < a.length && i < 3000; i++) {
  var e = a[i], u = e.href; if (!/^https?:/.test(u) || u.split('#')[0] === here) { continue; }
  var q = e.getClientRects()[0]; if (!q || q.width < 24 || q.height < 10) { continue; }
  if (q.height < 14 && e.firstElementChild) { q = e.firstElementChild.getBoundingClientRect(); }
  var x = q.left + Math.min(q.width / 2, 200), y = q.top + q.height / 2;
  if (x < 10 || x > innerWidth - 10 || y < minY || y > innerHeight - 20) { continue; }
  seen++;
  var p = document.elementFromPoint(x, y); if (!p || !(p === e || e.contains(p))) { continue; }
  hit++;
  var host = ''; try { host = new URL(u).hostname; } catch (z) { continue; }
  if (site(host) !== site(location.hostname) || bad.test(u) || /news\.naver\.com|youtube\.com/.test(host)) { continue; }
  var txt = (e.innerText || '').trim(); 
  var s = Math.min(txt.length, 40) + (/\d{4,}/.test(u) ? 30 : 0) - Math.abs(y - innerHeight / 2) / innerHeight * 10;
  out.push({x: x, y: y, href: u.slice(0, 300), text: txt.slice(0, 60), target: e.target || '', s: s});
 }
 out.sort(function(m, n){ return n.s - m.s; });
 return JSON.stringify({seen: seen, hit: hit, cand: out.length, pick: out[0] || null});
})(MINY)
