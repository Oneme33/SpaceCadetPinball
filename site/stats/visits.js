// Visit counts for the website, without cookies and without anything that identifies a reader.
//
// Each page view sends the path, whether it opens a visit, the site it came from (host only)
// and whether the screen is a phone, tablet or desktop. A click that leaves the site sends the
// host it leads to; a click on anything marked data-count="name" sends that name. The server
// (stats/hit.php) adds one to a counter for that day and keeps nothing else: no IP address, no
// browser string, no identifier, nothing stored on the reader's device. So there is no visitor
// to recognise and nothing to consent to. Browsers' "do not track" and "global privacy control"
// signals still switch it off, and so do automated browsers.
//
// A page view opens a visit when the reader did not come from another page of this site, which
// needs no stored state. The same file runs on film-atlas.nl and space-cadet.nl:
//
//   <script src="/stats/visits.js" defer></script>
//   <button data-count="play-start">…</button>            counted on click
//   window.visits.event('dialog-import')                  counted from code
(function () {
  'use strict';

  var ENDPOINT = '/stats/hit.php';
  var nav = navigator;
  var off = !!(nav.globalPrivacyControl || nav.doNotTrack === '1' || nav.webdriver) ||
    !/^https?:$/.test(location.protocol) ||
    /^(localhost|127\.|\[::1\])/.test(location.hostname);

  function bare(host) {
    return String(host).toLowerCase().replace(/^www\./, '');
  }

  /** The page as counted: lowercase path without a query string, "/" if it cannot be counted. */
  function pagePath() {
    var path = location.pathname.toLowerCase().replace(/\/index\.html$/, '/');
    return path.length <= 160 && /^\/[a-z0-9\/_+\-]*$/.test(path) ? path : '/';
  }

  function send(body) {
    // JSON: a beacon's default text/plain is refused by the server's ModSecurity rules.
    var json = JSON.stringify(body);
    var type = 'application/json';
    // A beacon survives the page being left, which is exactly when a click that leaves happens.
    try {
      if (typeof nav.sendBeacon === 'function' && nav.sendBeacon(ENDPOINT, new Blob([json], { type: type }))) return;
    } catch (e) { /* some browsers refuse a beacon with this type; the request below still goes */ }
    try {
      fetch(ENDPOINT, { method: 'POST', body: json, headers: { 'Content-Type': type }, keepalive: true }).catch(function () {});
    } catch (e) { /* counting never gets in the reader's way */ }
  }

  function event(name) {
    if (off || !/^[a-z0-9\-]{1,40}$/.test(String(name))) return;
    send({ t: 'evt', n: String(name), p: pagePath() });
  }

  window.visits = { event: event };
  if (off) return;

  // --- The page view. ---
  var referrer = '';
  try { referrer = bare(new URL(document.referrer).host); } catch (e) { /* no referrer */ }
  var internal = referrer === bare(location.host);
  var width = window.innerWidth;
  send({
    t: 'view',
    p: pagePath(),
    e: !internal,
    r: internal ? '' : referrer,
    d: width < 600 ? 'phone' : width < 1024 ? 'tablet' : 'desktop',
  });

  // --- Clicks: marked ones by name, links that leave the site by host. ---
  function onClick(clickEvent) {
    // auxclick also fires for the right button; only the middle one opens a link.
    if (clickEvent.type === 'auxclick' && clickEvent.button !== 1) return;
    var target = clickEvent.target;
    if (!target || !target.closest) return;
    var marked = target.closest('[data-count]');
    if (marked) event(marked.getAttribute('data-count'));
    var link = target.closest('a[href]');
    if (link && /^https?:$/.test(link.protocol) && bare(link.host) && bare(link.host) !== bare(location.host)) {
      send({ t: 'out', h: bare(link.host), p: pagePath() });
    }
  }
  document.addEventListener('click', onClick, true);
  document.addEventListener('auxclick', onClick, true); // middle-click opens a link too
})();
