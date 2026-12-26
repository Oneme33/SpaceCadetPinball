// The poll: which classic pinball game next. On /vote/ you pick up to three
// games: a click on a game votes for it, a click on a picked game takes the
// vote back.
// On the home page (data-mode="results") only the standings.
// One compact line per game: name, year and maker, and on a phone the name alone.
// Every row shows its share of the votes as a bar on the right; the bars
// grow in once the poll scrolls into view.
(function () {
  var box = document.getElementById('poll');
  if (!box) return;
  // id, name, year and maker, and a longer name for the standings.
  var games = [
    ['fulltilt', 'Full Tilt! Pinball', "1995 · Space Cadet's two sister tables", "Full Tilt! Pinball: Skulduggery and Dragon's Keep"],
    ['fulltilt2', 'Full Tilt! 2 Pinball', '1996 · Cinematronics / Maxis'],
    ['ultra3d', '3-D Ultra Pinball', '1995 · Sierra, and its sequels'],
    ['extreme', 'Extreme Pinball', '1995 · Epic MegaGames'],
    ['psycho', 'Psycho Pinball', '1994 · Codemasters'],
    ['hyper3d', 'Hyper 3-D Pinball', '1995 · also known as Tilt!'],
    ['mspa', 'Microsoft Pinball Arcade', '1998 · seven Gottlieb tables'],
    ['absolute', 'Obsession / Absolute Pinball', '1995 · Unique Development Sweden']
  ];
  var results = box.dataset.mode === 'results';
  var mine = [];
  var max = 3;
  var seen = false;
  var warning = '';

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  }

  function show(data) {
    mine = data.mine || [];
    max = data.max || max;
    box.textContent = '';
    box.classList.toggle('compact', results);
    games.forEach(function (g, i) {
      var votes = data.votes[g[0]] || 0;
      var share = data.total ? Math.round(votes * 100 / data.total) : 0;
      var picked = mine.indexOf(g[0]) >= 0;
      var row = el(results ? 'div' : 'button', 'poll-row' + (picked ? ' mine' : ''));
      if (!results) {
        row.type = 'button';
        row.title = picked ? 'Take your vote back' : 'Vote for ' + g[1];
        row.setAttribute('aria-pressed', picked ? 'true' : 'false');
        row.onclick = function () { vote(g[0]); };
      }
      var text = el('span', 'poll-text');
      text.appendChild(el('strong', null, results && g[3] || g[1]));
      if (!results) text.appendChild(el('small', null, g[2]));
      row.appendChild(text);
      var result = el('span', 'poll-result');
      var track = el('span', 'poll-track');
      var fill = el('span', 'poll-fill');
      fill.style.setProperty('--share', share + '%');
      fill.style.transitionDelay = (i * 0.06) + 's';
      track.appendChild(fill);
      result.appendChild(track);
      result.appendChild(el('span', 'poll-share', share + '%'));
      row.appendChild(result);
      box.appendChild(row);
    });
    var count = data.total + (data.total === 1 ? ' vote' : ' votes') + ' so far.';
    var note;
    if (results) note = data.total ? count : 'No votes yet.';
    else if (mine.length) {
      // A rank from the game for every pick.
      note = 'Thank you, ' + (['Cadet', 'Ensign', 'Lieutenant'][mine.length - 1] || 'Cadet') + '! You picked ' + mine.length + ' of ' + max + '. ' + count +
        ' Click a pick again to take it back.';
    } else {
      note = data.total ? count : 'No votes yet: be the first.';
    }
    var line = el('p', 'note poll-count', note);
    if (!results) {
      line.appendChild(document.createTextNode(' Missing a game? '));
      var write = el('a', null, 'Leave a message');
      write.href = '/message/';
      line.appendChild(write);
      line.appendChild(document.createTextNode('.'));
    }
    box.appendChild(line);
    if (warning) box.appendChild(el('p', 'poll-warning', warning));
    warning = '';
    if (seen) requestAnimationFrame(function () { box.classList.add('shown'); });
  }

  // The bars grow in when the poll comes into view.
  if ('IntersectionObserver' in window) {
    new IntersectionObserver(function (entries, watcher) {
      if (!entries.some(function (e) { return e.isIntersecting; })) return;
      seen = true;
      box.classList.add('shown');
      watcher.disconnect();
    }, { threshold: 0.25 }).observe(box);
  } else {
    seen = true;
  }

  function load() {
    fetch('/api/poll.php', { cache: 'no-store' })
      .then(function (r) { if (!r.ok) throw r; return r.json(); })
      .then(show)
      .catch(function () {
        box.textContent = '';
        box.appendChild(el('p', 'note', 'The poll cannot be reached right now. Try again later.'));
      });
  }

  function vote(choice) {
    if (mine.indexOf(choice) < 0 && mine.length >= max) {
      warning = 'You already picked ' + max + ' games. Click one of them first to take that vote back.';
      var old = box.querySelector('.poll-warning');
      if (old) old.remove();
      box.appendChild(el('p', 'poll-warning', warning));
      warning = '';
      return;
    }
    var adding = mine.indexOf(choice) < 0;
    box.classList.add('busy');
    fetch('/api/poll.php', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ choice: choice }) })
      .then(function (r) {
        if (r.status === 409) warning = 'You already picked ' + max + ' games. Click one of them first to take that vote back.';
        else if (r.status !== 200) throw r;
        else if (window.visits && window.visits.event) window.visits.event(adding ? 'vote' : 'vote-undo');
        return r.json();
      })
      .then(show)
      .catch(function () { box.appendChild(el('p', 'note', 'Your vote could not be sent. Try again later.')); })
      .then(function () { box.classList.remove('busy'); });
  }

  load();
})();

// /vote/: a strip of small screenshots, one per game; a click shows it full
// size in a dialog, with the game's name and where the screenshot comes from.
(function () {
  var strip = document.getElementById('shots');
  var dialog = document.getElementById('shot');
  if (!strip || !dialog || !dialog.showModal) return;
  var moby = 'https://www.mobygames.com/game/';
  var shots = [
    ['fulltilt', 'Full Tilt! Pinball', 'Skulduggery', moby + '4476/full-tilt-pinball/screenshots/windows/256793/'],
    ['fulltilt2', 'Full Tilt! 2 Pinball', 'Mad Scientist', moby + '903/full-tilt-2-pinball/screenshots/win3x/772901/'],
    ['ultra3d', '3-D Ultra Pinball', 'The colony', moby + '935/3-d-ultra-pinball/screenshots/macintosh/466664/'],
    ['extreme', 'Extreme Pinball', 'Rock Fantasy', moby + '278/extreme-pinball/screenshots/dos/1818/'],
    ['psycho', 'Psycho Pinball', 'Psycho', moby + '4944/psycho-pinball/screenshots/dos/18819/'],
    ['hyper3d', 'Hyper 3-D Pinball', 'Funfair', moby + '5715/hyper-3-d-pinball/screenshots/dos/244766/'],
    ['mspa', 'Microsoft Pinball Arcade', 'Haunted House', moby + '1302/microsoft-pinball-arcade/screenshots/windows/10628/'],
    ['absolute', 'Absolute Pinball', 'Desert Run', moby + '2260/absolute-pinball/screenshots/dos/379102/']
  ];
  var img = dialog.querySelector('img');
  var title = dialog.querySelector('.shot-title');
  var source = dialog.querySelector('.shot-source');
  var at = 0;

  shots.forEach(function (s, i) {
    var b = document.createElement('button');
    b.type = 'button';
    b.className = 'shot-thumb';
    b.setAttribute('aria-label', 'Show ' + s[1] + ' larger');
    var t = document.createElement('img');
    t.src = '/vote/img/' + s[0] + '-thumb.webp';
    t.alt = s[1] + ': ' + s[2];
    t.loading = 'lazy';
    t.width = 320; t.height = 240;
    var c = document.createElement('span');
    c.textContent = s[1];
    b.appendChild(t);
    b.appendChild(c);
    b.onclick = function () { open(i); };
    strip.appendChild(b);
  });

  function show(i) {
    at = (i + shots.length) % shots.length;
    var s = shots[at];
    img.src = '/vote/img/' + s[0] + '.webp';
    img.alt = s[1] + ': ' + s[2];
    title.textContent = s[1] + ' · ' + s[2];
    source.href = s[3];
  }
  function open(i) {
    show(i);
    dialog.showModal();
    if (window.visits && window.visits.event) window.visits.event('screenshot');
  }
  dialog.querySelector('.shot-prev').onclick = function () { show(at - 1); };
  dialog.querySelector('.shot-next').onclick = function () { show(at + 1); };
  dialog.querySelector('.shot-close').onclick = function () { dialog.close(); };
  // A click beside the picture (on the backdrop) closes it; Esc does by itself.
  dialog.addEventListener('click', function (e) { if (e.target === dialog) dialog.close(); });
  dialog.addEventListener('keydown', function (e) {
    if (e.key === 'ArrowLeft') show(at - 1);
    if (e.key === 'ArrowRight') show(at + 1);
  });
  // On a phone: swipe the picture left or right for the next or previous game.
  var startX = null;
  img.addEventListener('touchstart', function (e) { startX = e.touches[0].clientX; }, { passive: true });
  img.addEventListener('touchend', function (e) {
    if (startX === null) return;
    var dx = e.changedTouches[0].clientX - startX;
    startX = null;
    if (Math.abs(dx) > 40) show(at + (dx < 0 ? 1 : -1));
  });
})();
