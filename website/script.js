/* =========================================================
   Kaarigar One-Page Showcase Interactions
   Keep simple and dependency-free.
   ========================================================= */

// Official Kaarigar Android APK release on GitHub Releases.
const APK_DOWNLOAD_URL = 'https://github.com/FarazAyaz/Kaarigar-Flutter-app/releases/download/v1.0.0/app-release.apk';

document.addEventListener('DOMContentLoaded', () => {
  initMobileNav();
  initJourneyToggle();
  initGalleryFilters();
  initLightbox();
  initApkButtons();
  initScrollReveal();
  initActiveNavLink();
});

// 1. Mobile navigation drawer toggle
function initMobileNav() {
  const toggle = document.getElementById('menu-toggle');
  const nav = document.getElementById('nav-links');
  if (!toggle || !nav) return;

  toggle.addEventListener('click', () => {
    const isOpen = nav.classList.toggle('open');
    toggle.setAttribute('aria-expanded', String(isOpen));
  });

  nav.querySelectorAll('a, button').forEach((item) => {
    item.addEventListener('click', () => {
      nav.classList.remove('open');
      toggle.setAttribute('aria-expanded', 'false');
    });
  });
}

// 2. Customer / Worker journey switcher
function initJourneyToggle() {
  const buttons = document.querySelectorAll('[data-journey]');
  const customerPanel = document.getElementById('journey-customer');
  const workerPanel = document.getElementById('journey-worker');

  buttons.forEach((btn) => {
    btn.addEventListener('click', () => {
      const target = btn.getAttribute('data-journey');
      buttons.forEach((b) => {
        const active = b === btn;
        b.classList.toggle('active', active);
        b.setAttribute('aria-selected', String(active));
      });
      if (customerPanel && workerPanel) {
        customerPanel.hidden = target !== 'customer';
        workerPanel.hidden = target !== 'worker';
      }
    });
  });
}

// 3. Screenshot gallery category filter
function initGalleryFilters() {
  const pills = document.querySelectorAll('[data-filter]');
  const cards = document.querySelectorAll('.shot-card');

  pills.forEach((pill) => {
    pill.addEventListener('click', () => {
      const filter = pill.getAttribute('data-filter');
      pills.forEach((p) => {
        const active = p === pill;
        p.classList.toggle('active', active);
        p.setAttribute('aria-selected', String(active));
      });

      cards.forEach((card) => {
        const category = card.getAttribute('data-category');
        const show = filter === 'all' || category === filter;
        card.hidden = !show;
        if (show) {
          card.classList.add('visible');
        }
      });
    });
  });
}

// 4. Screenshot Lightbox modal with Prev/Next and keyboard support
function initLightbox() {
  const lightbox = document.getElementById('lightbox');
  const img = document.getElementById('lightbox-img');
  const title = document.getElementById('lightbox-title');
  const desc = document.getElementById('lightbox-desc');
  const counter = document.getElementById('lightbox-counter');
  const prevBtn = document.getElementById('lightbox-prev');
  const nextBtn = document.getElementById('lightbox-next');

  if (!lightbox || !img) return;

  let currentCards = [];
  let currentIndex = 0;

  function visibleCards() {
    return Array.from(document.querySelectorAll('.shot-card:not([hidden])'));
  }

  function showSlide(index) {
    if (!currentCards.length) return;
    currentIndex = (index + currentCards.length) % currentCards.length;
    const card = currentCards[currentIndex];
    const sourceImg = card.querySelector('img');
    img.src = sourceImg.currentSrc || sourceImg.src;
    img.alt = sourceImg.alt;
    title.textContent = card.getAttribute('data-title') || '';
    desc.textContent = card.getAttribute('data-caption') || '';
    counter.textContent = `${currentIndex + 1} / ${currentCards.length}`;
  }

  function openLightbox(card) {
    currentCards = visibleCards();
    const idx = currentCards.indexOf(card);
    showSlide(idx >= 0 ? idx : 0);
    lightbox.hidden = false;
    document.body.style.overflow = 'hidden';
  }

  function closeLightbox() {
    lightbox.hidden = true;
    document.body.style.overflow = '';
  }

  document.querySelectorAll('.shot-trigger').forEach((btn) => {
    btn.addEventListener('click', () => {
      const card = btn.closest('.shot-card');
      if (card) openLightbox(card);
    });
  });

  lightbox.querySelectorAll('[data-close-lightbox]').forEach((el) => {
    el.addEventListener('click', closeLightbox);
  });

  prevBtn?.addEventListener('click', () => showSlide(currentIndex - 1));
  nextBtn?.addEventListener('click', () => showSlide(currentIndex + 1));

  document.addEventListener('keydown', (e) => {
    if (lightbox.hidden) return;
    if (e.key === 'Escape') closeLightbox();
    if (e.key === 'ArrowLeft') showSlide(currentIndex - 1);
    if (e.key === 'ArrowRight') showSlide(currentIndex + 1);
  });
}

// 5. Connect all Android APK download links to the release URL
function initApkButtons() {
  document.querySelectorAll('[data-download-apk]').forEach((el) => {
    if (el.tagName === 'A') {
      el.setAttribute('href', APK_DOWNLOAD_URL);
      el.setAttribute('target', '_blank');
      el.setAttribute('rel', 'noopener noreferrer');
    } else {
      el.addEventListener('click', () => {
        window.open(APK_DOWNLOAD_URL, '_blank', 'noopener,noreferrer');
      });
    }
  });
}

// 6. Subtle scroll-reveal animation
function initScrollReveal() {
  const items = document.querySelectorAll('.reveal');
  if (!('IntersectionObserver' in window)) {
    items.forEach((el) => el.classList.add('visible'));
    return;
  }

  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add('visible');
          observer.unobserve(entry.target);
        }
      });
    },
    { threshold: 0.12, rootMargin: '0px 0px -30px 0px' }
  );

  items.forEach((el) => observer.observe(el));
}

// 7. Highlight active nav link while scrolling
function initActiveNavLink() {
  const sections = document.querySelectorAll('main section[id]');
  const navLinks = document.querySelectorAll('#nav-links a[href^="#"]');
  if (!sections.length || !navLinks.length || !('IntersectionObserver' in window)) return;

  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (!entry.isIntersecting) return;
        const id = entry.target.getAttribute('id');
        navLinks.forEach((link) => {
          link.classList.toggle('active', link.getAttribute('href') === `#${id}`);
        });
      });
    },
    { rootMargin: '-40% 0px -50% 0px' }
  );

  sections.forEach((s) => observer.observe(s));
}
