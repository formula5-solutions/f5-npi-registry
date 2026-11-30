/* Document kit behaviour. Everything here is progressive: the page reads fine without it. */
(function () {
  'use strict';
  var doc = document;
  function $(s, r) { return (r || doc).querySelector(s); }
  function $$(s, r) { return Array.prototype.slice.call((r || doc).querySelectorAll(s)); }
  function store(k, v) { try { if (v === undefined) return localStorage.getItem(k); localStorage.setItem(k, v); } catch (e) { return null; } }

  /* Theme: follows the system until the reader picks one; the choice is remembered per browser. */
  var tbtn = $('.theme-toggle');
  function dark() {
    var t = doc.documentElement.getAttribute('data-theme');
    return t ? t === 'dark' : matchMedia('(prefers-color-scheme: dark)').matches;
  }
  function label() {
    if (!tbtn) return;
    tbtn.textContent = dark() ? 'Light' : 'Dark';
    tbtn.setAttribute('aria-label', dark() ? 'Switch to the light theme' : 'Switch to the dark theme');
  }
  if (tbtn) {
    tbtn.hidden = false; label();
    tbtn.addEventListener('click', function () {
      var t = dark() ? 'light' : 'dark';
      doc.documentElement.setAttribute('data-theme', t); store('doc-theme', t); label();
    });
  }

  /* Tables scroll inside a frame on a phone. */
  $$('.content table').forEach(function (t) {
    if (t.parentElement.classList.contains('tw')) return;
    var w = doc.createElement('div'); w.className = 'tw';
    t.parentNode.insertBefore(w, t); w.appendChild(t);
  });

  /* Heading anchors and a PDF button per chapter and section. */
  var page = location.pathname.split('/').pop();
  $$('.content section[id] > h1, .content section[id] > h2').forEach(function (h) {
    var id = h.parentElement.id;
    h.dataset.label = h.textContent.trim();
    var a = doc.createElement('a'); a.className = 'anchor'; a.href = '#' + id; a.textContent = '#';
    a.setAttribute('aria-label', 'Link to this section');
    var p = doc.createElement('a'); p.className = 'pdf-part'; p.textContent = 'PDF'; p.target = '_blank'; p.rel = 'noopener';
    p.href = page + '?print=' + encodeURIComponent(id) + '&dialog=1';
    p.setAttribute('aria-label', 'Print or save this section as PDF');
    h.appendChild(a); h.appendChild(p);
  });

  /* Open every fold on the way to a target, then scroll to it. */
  function reveal(hash) {
    var t = hash && doc.getElementById(decodeURIComponent(hash.slice(1)));
    if (!t) return;
    for (var n = t; n; n = n.parentElement) if (n.tagName === 'DETAILS') n.open = true;
    t.scrollIntoView({ block: 'start' });
    /* move keyboard focus with the view, as the browser would have without this handler */
    var f = t.tagName === 'DETAILS' ? $(':scope > summary', t) : ($(':scope > h1, :scope > h2, :scope > h3', t) || t);
    if (!f.hasAttribute('tabindex') && !/^(A|BUTTON|SUMMARY|INPUT)$/.test(f.tagName)) f.tabIndex = -1;
    f.focus({ preventScroll: true });
  }
  doc.addEventListener('click', function (e) {
    var a = e.target.closest && e.target.closest('a[href^="#"]');
    if (!a || a.classList.contains('anchor')) return;
    var t = doc.getElementById(decodeURIComponent(a.getAttribute('href').slice(1)));
    if (!t) return;
    e.preventDefault(); history.pushState(null, '', a.getAttribute('href')); reveal(a.getAttribute('href'));
    sheet(false);
  });
  window.addEventListener('hashchange', function () { reveal(location.hash); });

  /* Contents: scroll-spy, the phone sheet, and the current section's name in the phone bar. */
  var toc = $('#toc'), tbar = $('.toc-toggle'), here = $('.mbar .here');
  var links = toc ? $$('a[href^="#"]', toc) : [];
  var heads = links.map(function (a) { return doc.getElementById(decodeURIComponent(a.getAttribute('href').slice(1))); });
  /* On a phone the contents is a sheet; while closed it is inert, so Tab does not walk into hidden links. */
  var phone = matchMedia('(max-width: 900px)');
  function sheet(open) {
    if (!toc || !tbar) return;
    var was = toc.classList.contains('open');
    toc.classList.toggle('open', open); tbar.setAttribute('aria-expanded', open ? 'true' : 'false');
    toc.inert = phone.matches && !open;
    if (open && !was) { var f = $('a', toc); if (f) f.focus(); }
    if (!open && was && toc.contains(doc.activeElement)) tbar.focus();
  }
  if (toc) { toc.inert = phone.matches; phone.addEventListener('change', function () { sheet(false); }); }
  if (tbar) tbar.addEventListener('click', function () { sheet(!toc.classList.contains('open')); });
  doc.addEventListener('keydown', function (e) { if (e.key === 'Escape' && toc && toc.classList.contains('open')) sheet(false); });
  var bar = $('.progress span');
  function update() {
    var y = scrollY + 80, on = -1;
    heads.forEach(function (h, i) { if (h && h.offsetTop <= y) on = i; });
    links.forEach(function (a, i) { a.classList.toggle('on', i === on); });
    if (here) here.textContent = on >= 0 ? links[on].textContent.trim() : '';
    if (bar) bar.style.width = Math.min(100, 100 * scrollY / Math.max(1, doc.documentElement.scrollHeight - innerHeight)) + '%';
  }
  addEventListener('scroll', update, { passive: true });

  /* Copy button on every folded code block. */
  $$('details.fold.code pre').forEach(function (pre) {
    if (!navigator.clipboard) return;
    var b = pre.parentElement;
    if (!b.classList.contains('code-body')) { b = doc.createElement('div'); b.className = 'code-body'; pre.parentNode.insertBefore(b, pre); b.appendChild(pre); }
    pre.classList.add('has-copy');
    var c = doc.createElement('button'); c.type = 'button'; c.className = 'copy'; c.textContent = 'Copy';
    c.addEventListener('click', function () {
      navigator.clipboard.writeText(pre.textContent).then(function () { c.textContent = 'Copied'; setTimeout(function () { c.textContent = 'Copy'; }, 1500); });
    });
    b.appendChild(c);
  });

  /* Catalogue: one search box over its folded groups. A search opens the groups with hits and hides the rest. */
  $$('.catalogue').forEach(function (cat) {
    var groups = $$('details', cat), rows = $$('tbody tr', cat);
    var tools = doc.createElement('div'); tools.className = 'cat-tools';
    tools.innerHTML = '<input type="search" placeholder="Search" aria-label="Search this catalogue">' +
      '<button type="button" data-a="open">Expand all</button><button type="button" data-a="close">Collapse all</button><span class="cat-count"></span>';
    cat.insertBefore(tools, cat.firstChild);
    var input = $('input', tools), count = $('.cat-count', tools);
    count.textContent = rows.length + ' rows';
    input.addEventListener('input', function () {
      var q = input.value.trim().toLowerCase(), n = 0;
      rows.forEach(function (r) {
        var hit = !q || r.textContent.toLowerCase().indexOf(q) >= 0;
        r.hidden = !hit; r.classList.toggle('hit', !!q && hit); if (hit) n++;
      });
      groups.forEach(function (g) {
        var any = $$('tbody tr', g).some(function (r) { return !r.hidden; });
        g.hidden = !!q && !any; if (q) g.open = any;
      });
      count.textContent = q ? n + ' of ' + rows.length + ' rows' : rows.length + ' rows';
    });
    tools.addEventListener('click', function (e) {
      var a = e.target.getAttribute && e.target.getAttribute('data-a');
      if (a) groups.forEach(function (g) { g.open = a === 'open'; });
    });
  });

  /* Print. Ctrl+P prints everything with every fold open. pdf.sh and the per-section buttons use the URL:
       ?print            whole document, with a contents page (pdf.sh passes &pages={id: page} on its second pass)
       ?print=<id>       only that chapter or section, its heading as the page title
       &dialog=1         open the browser's print dialog once loaded */
  function openAll() { $$('details').forEach(function (d) { d.dataset.was = d.open ? '1' : ''; d.open = true; d.hidden = false; }); }
  function restore() { $$('details').forEach(function (d) { if (d.dataset.was !== undefined) { d.open = d.dataset.was === '1'; delete d.dataset.was; } }); }
  /* Paper is light: a reader printing from the dark theme gets the light colours, then their theme back. */
  var themeBefore = null;
  addEventListener('beforeprint', function () {
    themeBefore = doc.documentElement.getAttribute('data-theme');
    doc.documentElement.setAttribute('data-theme', 'light'); openAll();
  });
  addEventListener('afterprint', function () {
    if (themeBefore) doc.documentElement.setAttribute('data-theme', themeBefore);
    else doc.documentElement.removeAttribute('data-theme');
    restore();
  });

  function only(id) {
    var t = doc.getElementById(id);
    if (!t) return;
    doc.documentElement.setAttribute('data-print-part', id);
    t.classList.add('print-part');
    for (var n = t; n && !n.classList.contains('content'); n = n.parentElement) {
      Array.prototype.forEach.call(n.parentElement.children, function (c) { if (c !== n) c.classList.add('print-hide'); });
    }
    var title = $('.hero .title'), sub = $('.hero .subtitle'), h = $(':scope > h1, :scope > h2', t);
    if (title && h) {
      if (sub) sub.textContent = title.textContent;
      title.textContent = h.dataset.label || h.textContent;
      h.classList.add('print-hide');
    }
    $$('.hero .figures').forEach(function (f) { f.classList.add('print-hide'); });
  }
  function contents() {
    var main = $('main.content'), list = toc && $(':scope > ul', toc);
    if (!main || !list) return;
    var pages = {};
    try { pages = JSON.parse(new URLSearchParams(location.search).get('pages') || '{}'); } catch (e) {}
    var nav = doc.createElement('nav'); nav.className = 'print-toc';
    nav.innerHTML = '<h2>Contents</h2><ol></ol>';
    var ol = $('ol', nav);
    function add(a, level) {
      var id = decodeURIComponent(a.getAttribute('href').slice(1));
      var li = doc.createElement('li'); li.className = 'l' + level;
      li.innerHTML = '<a href="#' + id + '"><span></span><span class="lead"></span><span class="pg"></span></a>';
      $('span', li).textContent = a.textContent.replace(/\s+/g, ' ').trim();
      $('.pg', li).textContent = pages[id] || '';
      ol.appendChild(li);
    }
    Array.prototype.forEach.call(list.children, function (li) {
      add($('a', li), 1);
      $$(':scope ul a', li).forEach(function (a) { add(a, 2); });
    });
    main.insertBefore(nav, main.firstChild);
  }
  var pm = /[?&]print(?:=([^&]*))?/.exec(location.search);
  if (pm) {
    doc.documentElement.setAttribute('data-theme', 'light');
    if (pm[1]) only(decodeURIComponent(pm[1])); else contents();
    openAll();
    if (/[?&]dialog=1/.test(location.search)) addEventListener('load', function () { doc.fonts.ready.then(function () { print(); }); });
  }

  update();
  if (location.hash) reveal(location.hash);
})();
