// Starfield, the support button and the game loading on demand.
(function () {
  // --- Stars, as the game's menu: twinkling, a few drifting. -----------
  var canvas = document.getElementById('stars');
  var ctx = canvas.getContext('2d');
  var still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var colours = ['#ffffff', '#9fb4ff', '#6e86e8'];
  var stars = [];
  for (var i = 0; i < 220; i++) {
    stars.push({ x: Math.random(), y: Math.random(), c: i % 3, p: Math.random() * 6.3 });
  }
  function resize() {
    canvas.width = innerWidth * devicePixelRatio;
    canvas.height = innerHeight * devicePixelRatio;
  }
  function draw(t) {
    var w = canvas.width, h = canvas.height, s = devicePixelRatio;
    ctx.fillStyle = '#000';
    ctx.fillRect(0, 0, w, h);
    var g = ctx.createRadialGradient(w * .5, h * .3, 0, w * .5, h * .3, Math.max(w, h) * .6);
    g.addColorStop(0, '#2a1b5c55');
    g.addColorStop(1, '#00000000');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, w, h);
    for (var i = 0; i < stars.length; i++) {
      var st = stars[i];
      var a = still ? .8 : .45 + .55 * Math.abs(Math.sin(t / 1000 * 1.7 + st.p));
      var drift = st.c === 0 && !still ? (t / 1000 * .004 * (1 + st.p / 6.3)) % 1 : 0;
      ctx.globalAlpha = a;
      ctx.fillStyle = colours[st.c];
      var r = (st.c === 0 ? 1.6 : 1.1) * s;
      ctx.fillRect(((st.x - drift + 1) % 1) * w, st.y * h, r, r);
    }
    ctx.globalAlpha = 1;
    if (!still) requestAnimationFrame(draw);
  }
  addEventListener('resize', function () { resize(); if (still) draw(0); });
  resize();
  requestAnimationFrame(draw);

  // --- Support link, from config.js. -------------------------------------
  // In the page from the start (no jump while loading); config.js can point
  // it elsewhere, or hide it with an empty supportUrl.
  var url = window.SITE ? window.SITE.supportUrl || '' : null;
  if (url !== null) {
    ['support-button', 'support-button-2'].forEach(function (id) {
      var b = document.getElementById(id);
      if (!b) return;
      if (url) b.href = url; else b.hidden = true;
    });
    var panel = document.getElementById('support-panel');
    if (panel && !url) panel.hidden = true;
  }

  // --- Online high scores (api/scores.php), Normal mode. --------------------
  var boards = document.querySelectorAll('[data-board]');
  if (boards.length) {
    var fill = function (data) {
      boards.forEach(function (list) {
        var rows = data ? data[list.getAttribute('data-board')] || [] : null;
        list.textContent = '';
        if (!rows || !rows.length) {
          var empty = document.createElement('li');
          empty.className = 'empty';
          empty.textContent = rows ? 'No scores yet. Be the first!' : 'The high scores could not be loaded.';
          list.appendChild(empty);
          return;
        }
        rows.forEach(function (row) {
          var li = document.createElement('li');
          var who = document.createElement('b');
          who.textContent = row.i;
          var score = document.createElement('span');
          score.textContent = Number(row.s).toLocaleString('en-US');
          li.append(who, score);
          list.appendChild(li);
        });
      });
    };
    fetch('/api/scores.php?mode=normal')
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(fill, function () { fill(null); });
  }

  // --- APK size, if the server tells. ------------------------------------
  var size = document.getElementById('apk-size');
  if (size) {
    fetch('/download/space-cadet.apk', { method: 'HEAD' }).then(function (r) {
      var n = +r.headers.get('content-length');
      if (r.ok && n) size.textContent = Math.round(n / 1e6) + ' MB';
    }).catch(function () {});
  }

  // --- The game, loaded only when asked for (it is some 20 MB). ----------
  function launch() {
    var screen = document.getElementById('screen');
    if (screen.querySelector('iframe')) return;
    var f = document.createElement('iframe');
    f.src = 'play/';
    f.title = 'Space Cadet Pinball';
    f.allow = 'autoplay; fullscreen';
    screen.innerHTML = '';
    screen.appendChild(f);
    f.focus();
  }
  var start = document.getElementById('start');
  if (!start) return;
  start.addEventListener('click', launch);
})();

// The phone menu: the button opens it, a link, Esc or the button closes it.
(function () {
  var nav = document.querySelector('.topnav');
  var toggle = nav && nav.querySelector('.menu-toggle');
  if (!toggle) return;
  function set(open) {
    nav.classList.toggle('open', open);
    document.body.classList.toggle('menu-open', open);
    toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    toggle.setAttribute('aria-label', open ? 'Close menu' : 'Menu');
  }
  toggle.addEventListener('click', function () { set(!nav.classList.contains('open')); });
  nav.querySelectorAll('.links a').forEach(function (a) {
    a.addEventListener('click', function () { set(false); });
  });
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape') set(false); });
  matchMedia('(max-width: 720px)').addEventListener('change', function () { set(false); });
})();

