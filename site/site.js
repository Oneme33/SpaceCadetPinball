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

  // --- High scores page: the top tens from api/scores.php. -----------------
  // Like an arcade's attract mode the lists take turns (week, year, all
  // time) until the reader picks one or scrolls; with reduced motion they
  // stay put.
  var arcade = document.getElementById('arcade');
  if (arcade) {
    var rowsEl = document.getElementById('arcade-rows');
    var board = arcade.querySelector('.hs-board');
    var champion = document.getElementById('hs-champion');
    var note = document.getElementById('hs-note');
    var data = {};      // mode ('0'/'1') -> lists, or null when they could not be had
    var state = { list: 'week', easy: '0' };
    var cycling = !still;
    var timer = null;

    var pressed = function () {
      arcade.querySelectorAll('button[data-list]').forEach(function (b) {
        b.setAttribute('aria-selected', String(b.getAttribute('data-list') === state.list));
      });
      arcade.querySelectorAll('button[data-easy]').forEach(function (b) {
        b.setAttribute('aria-selected', String(b.getAttribute('data-easy') === state.easy));
      });
    };
    var display = function (el, row) {
      el.querySelector('.hs-name').textContent = row ? row.i : '---';
      el.querySelector('.hs-score').textContent = row ? Number(row.s).toLocaleString('en-US') : '0';
      el.title = row ? 'Played on ' + row.d : '';
    };
    var draw = function () {
      pressed();
      var lists = data[state.easy];
      var rows = lists ? lists[state.list] || [] : [];
      note.hidden = !!lists;
      note.textContent = lists === null ? 'The high scores could not be loaded. Try again later.' : 'Loading…';
      if (lists && !rows.length) {
        note.hidden = false;
        note.textContent = 'No scores yet. Be the first!';
      }
      display(champion, rows[0]);
      champion.classList.toggle('empty', !rows[0]);
      rowsEl.textContent = '';
      for (var n = 1; n < 10; n++) {
        var li = document.createElement('li');
        var dmd = document.createElement('span');
        dmd.className = 'hs-dmd';
        dmd.style.setProperty('--n', n);
        dmd.innerHTML = '<b class="hs-name"></b><span class="hs-score"></span>';
        display(dmd, rows[n]);
        if (!rows[n]) li.className = 'empty';
        li.appendChild(dmd);
        rowsEl.appendChild(li);
      }
      board.classList.remove('reveal');
      void board.offsetWidth; // restart the lighting up
      if (lists) board.classList.add('reveal');
    };
    var load = function (easy) {
      if (data[easy] !== undefined) return draw();
      draw();
      fetch('/api/scores.php?mode=' + (easy === '1' ? 'easy' : 'normal'))
        .then(function (r) { return r.ok ? r.json() : null; })
        .catch(function () { return null; })
        .then(function (lists) { data[easy] = lists; if (state.easy === easy) draw(); });
    };
    var stopCycling = function () { cycling = false; clearInterval(timer); };
    arcade.addEventListener('click', function (e) {
      var b = e.target.closest('button');
      if (!b) return;
      stopCycling();
      if (b.hasAttribute('data-list')) state.list = b.getAttribute('data-list');
      if (b.hasAttribute('data-easy')) state.easy = b.getAttribute('data-easy');
      load(state.easy);
    });
    if (cycling) {
      // Reading on (scrolling, touching the page) also stops the turns: the
      // list stays put under your finger.
      ['scroll', 'touchstart', 'wheel'].forEach(function (type) {
        window.addEventListener(type, stopCycling, { passive: true, once: true });
      });
      timer = setInterval(function () {
        if (!cycling || document.hidden || !data[state.easy]) return;
        var order = ['week', 'year', 'all'];
        state.list = order[(order.indexOf(state.list) + 1) % order.length];
        draw();
      }, 7000);
    }
    load('0');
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
    grow(screen);
  }

  // The table starts small; once launched it fills the panel, but no taller
  // than the window, and the page scrolls to show all of it.
  function fit(screen) {
    var room = screen.parentElement.clientWidth;
    var tall = (window.innerHeight - 24) * 600 / 416;
    var width = Math.floor(Math.min(room, tall));
    screen.style.maxWidth = width + 'px';
    return width;
  }
  var still = matchMedia('(prefers-reduced-motion: reduce)').matches;
  function grow(screen) {
    var before = screen.getBoundingClientRect().width;
    var after = fit(screen);
    window.addEventListener('resize', function () { fit(screen); });
    var shown = false;
    function show() {
      if (shown) return;
      shown = true;
      screen.scrollIntoView({ behavior: 'smooth', block: 'center' });
    }
    screen.addEventListener('transitionend', show, { once: true });
    // No transition (reduced motion, or already full size): show it now.
    setTimeout(show, Math.abs(after - before) < 1 || still ? 0 : 600);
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
  var still = matchMedia('(prefers-reduced-motion: reduce)');
  var fading = null;
  function set(open) {
    // Closing an open menu fades it out (see .closing in style.css).
    clearTimeout(fading);
    var wasOpen = nav.classList.contains('open');
    nav.classList.toggle('closing', !open && wasOpen && !still.matches);
    if (nav.classList.contains('closing')) {
      fading = setTimeout(function () { nav.classList.remove('closing'); }, 120);
    }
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


// About in the menu bar: a click or tap opens and closes it (hover and the
// keyboard open it by CSS); a click elsewhere or Esc closes it.
(function () {
  var sub = document.querySelector('.topnav .sub');
  var button = sub && sub.querySelector('.sub-toggle');
  if (!button) return;
  function set(open) {
    sub.classList.toggle('open', open);
    button.setAttribute('aria-expanded', open ? 'true' : 'false');
  }
  button.addEventListener('click', function () { set(!sub.classList.contains('open')); });
  document.addEventListener('click', function (e) { if (!sub.contains(e.target)) set(false); });
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape') set(false); });
})();
