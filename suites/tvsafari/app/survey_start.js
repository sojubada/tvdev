(function(){
 if (window.__sv) { return; }
 var s = window.__sv = {err:[], rej:[], ce:[], res:[], csp:0, click:null};
 function put(a, v){ if (a.length < 12 && a.indexOf(v) < 0) { a.push(v); } }
 window.addEventListener('error', function(e){
  try {
   if (e.target && e.target !== window && e.target.tagName) {
    var u = e.target.src || e.target.href || '';
    put(s.res, e.target.tagName + ' ' + String(u).split('?')[0].slice(0, 120));
   } else { put(s.err, String(e.message || '').slice(0, 180) + ' @' + String(e.filename || '').split('?')[0].slice(-70) + ':' + (e.lineno || 0)); }
  } catch (x) {}
 }, true);
 window.addEventListener('unhandledrejection', function(e){ try { put(s.rej, String((e.reason && (e.reason.stack ? e.reason.name + ': ' + e.reason.message : e.reason.message)) || e.reason).slice(0, 180)); } catch (x) {} });
 document.addEventListener('securitypolicyviolation', function(){ s.csp++; });
 var ce = console.error; console.error = function(){ try { put(s.ce, Array.prototype.map.call(arguments, String).join(' ').slice(0, 180)); } catch (x) {} return ce.apply(console, arguments); };
 window.addEventListener('click', function(e){
  try { var t = e.target; s.click = {tag: t.tagName, trusted: e.isTrusted, prevented: false}; setTimeout(function(){ s.click.prevented = e.defaultPrevented; }, 0); } catch (x) {}
 }, true);
})();
