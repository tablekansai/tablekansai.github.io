// TABLE KANSAI · kleine Helfer, ohne Bibliotheken
document.documentElement.classList.add('js');

(function () {
  const header = document.querySelector('.site-header');
  const hero = document.querySelector('.hero, .page-hero');
  const darkTop = document.body.classList.contains('top-dark') && hero;

  // Header ist über dunklen Bildern transparent und wird hell, sobald man daran vorbei scrollt
  const setHeader = () => {
    const pastHero = darkTop ? window.scrollY > hero.offsetHeight - 80 : true;
    header.classList.toggle('is-solid', pastHero || document.body.classList.contains('menu-open'));
  };
  setHeader();
  window.addEventListener('scroll', setHeader, { passive: true });

  // Mobile-Menü
  const toggle = document.querySelector('.menu-toggle');
  const menu = document.getElementById('mobile-menu');
  const setMenu = (open) => {
    toggle.setAttribute('aria-expanded', String(open));
    menu.hidden = !open;
    document.body.classList.toggle('menu-open', open);
    document.body.style.overflow = open ? 'hidden' : '';
    setHeader();
  };
  toggle.addEventListener('click', () => setMenu(toggle.getAttribute('aria-expanded') !== 'true'));
  menu.querySelectorAll('a').forEach((a) => a.addEventListener('click', () => setMenu(false)));
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape') setMenu(false); });

  // Hero-Video nur auf grösseren Bildschirmen laden (spart ~5 MB auf dem Handy)
  const video = document.getElementById('hero-video');
  const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (video && !reduce && window.matchMedia('(min-width: 821px)').matches) {
    // Standbild nicht kurz aufblitzen lassen: erst dunkler Grund, dann Video weich einblenden
    const bild = video.getAttribute('poster');
    video.removeAttribute('poster');
    video.classList.add('is-loading');
    const zeigen = () => video.classList.add('is-playing');
    const zurueck = () => { video.setAttribute('poster', bild); video.classList.remove('is-loading'); };
    video.addEventListener('playing', zeigen, { once: true });
    video.src = video.dataset.src;
    video.play().catch(zurueck);
    setTimeout(() => { if (!video.classList.contains('is-playing')) { zurueck(); zeigen(); } }, 4000);
  }

  // Sanftes Einblenden beim Scrollen
  const items = document.querySelectorAll('.reveal');
  if ('IntersectionObserver' in window) {
    const io = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) { entry.target.classList.add('is-in'); io.unobserve(entry.target); }
      });
    }, { rootMargin: '0px 0px -8% 0px' });
    items.forEach((el) => io.observe(el));
  } else {
    items.forEach((el) => el.classList.add('is-in'));
  }

  // Währung CHF / EUR (gleicher Betrag, nur die Bezeichnung wechselt)
  const PRICE = (document.querySelector('.price-amount') || {}).textContent || '';
  const label = document.querySelector('[data-cur-label]');
  const inline = document.querySelectorAll('[data-price-inline]');
  document.querySelectorAll('.currency button').forEach((btn) => {
    btn.addEventListener('click', () => {
      document.querySelectorAll('.currency button').forEach((b) => b.setAttribute('aria-pressed', String(b === btn)));
      label.textContent = btn.dataset.cur;
      inline.forEach((el) => { el.textContent = btn.dataset.cur + ' ' + PRICE; });
    });
  });
})();
