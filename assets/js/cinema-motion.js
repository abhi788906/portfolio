/**
 * Portfolio Cinema Motion Engine (25 Vetted Repos)
 * Zero external dependencies · Safe DOM only (zero innerHTML) · 0% idle CPU
 * Full-page fluid wake + shockwaves across ALL slides · 3D specular cards · Exploded teardown
 */
(() => {
  'use strict';

  const reduced = Boolean(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
  const canHover = Boolean(window.matchMedia && window.matchMedia('(hover: hover) and (pointer: fine)').matches);
  const isDark = () => document.body.getAttribute('data-theme') === 'dark' || document.documentElement.getAttribute('data-theme') === 'dark';

  // ---------------------------------------------------------------------------
  // LAYER 1: Full-Viewport Fluid Wake + Directional Sparks + Click Shockwaves
  // Works on EVERY slide/section, never slices layout, auto-sleeps after 1.2s idle
  // ---------------------------------------------------------------------------
  let fxCanvas = null, fxCtx = null, fxRafId = null, lastFxTs = 0;
  const wake = [], sparks = [], rings = [];

  function startFx() {
    if (reduced || document.hidden || !fxCtx || fxRafId !== null) return;
    fxRafId = requestAnimationFrame(renderFx);
  }
  function stopFx() {
    if (fxRafId !== null) { cancelAnimationFrame(fxRafId); fxRafId = null; }
  }

  function spawnShockwave(x, y) {
    if (reduced || !fxCtx) return;
    lastFxTs = performance.now();
    const colA = isDark() ? '#ef4444' : '#dc2626';
    const colB = isDark() ? '#38bdf8' : '#0284c7';
    rings.push({ x, y, r: 8, a: 0.72, color: colA });
    for (let i = 0; i < 22; i++) {
      const ang = (i / 22) * Math.PI * 2 + Math.random() * 0.25;
      const spd = 2.4 + Math.random() * 4.8;
      sparks.push({ x, y, vx: Math.cos(ang) * spd, vy: Math.sin(ang) * spd, life: 1, color: i % 2 === 0 ? colA : colB });
    }
    startFx();
  }

  function renderFx(now) {
    fxRafId = null;
    if (reduced || document.hidden || !fxCtx || !fxCanvas) return;
    const w = window.innerWidth, h = window.innerHeight;
    fxCtx.clearRect(0, 0, w, h);

    if (wake.length > 1) {
      for (let i = wake.length - 1; i >= 0; i--) {
        wake[i].life -= 0.042;
        if (wake[i].life <= 0) wake.splice(i, 1);
      }
      for (let i = 1; i < wake.length; i++) {
        const a = wake[i - 1], b = wake[i];
        fxCtx.save();
        fxCtx.globalAlpha = b.life * (isDark() ? 0.34 : 0.22);
        fxCtx.strokeStyle = b.color;
        fxCtx.lineWidth = 1.2 + b.life * 3.4;
        fxCtx.lineCap = 'round';
        fxCtx.beginPath();
        fxCtx.moveTo(a.x, a.y);
        fxCtx.lineTo(b.x, b.y);
        fxCtx.stroke();
        fxCtx.restore();
      }
    }

    for (let i = rings.length - 1; i >= 0; i--) {
      const rg = rings[i]; rg.r += 6.8; rg.a -= 0.028;
      if (rg.a <= 0) { rings.splice(i, 1); continue; }
      fxCtx.save(); fxCtx.globalAlpha = rg.a; fxCtx.strokeStyle = rg.color; fxCtx.lineWidth = 2;
      fxCtx.beginPath(); fxCtx.arc(rg.x, rg.y, rg.r, 0, Math.PI * 2); fxCtx.stroke(); fxCtx.restore();
    }

    for (let i = sparks.length - 1; i >= 0; i--) {
      const s = sparks[i];
      s.x += s.vx; s.y += s.vy; s.vx *= 0.95; s.vy *= 0.95; s.life -= 0.032;
      if (s.life <= 0) { sparks.splice(i, 1); continue; }
      fxCtx.save(); fxCtx.globalAlpha = s.life * (isDark() ? 0.78 : 0.56); fxCtx.fillStyle = s.color;
      fxCtx.beginPath(); fxCtx.arc(s.x, s.y, 1 + s.life * 2.1, 0, Math.PI * 2); fxCtx.fill(); fxCtx.restore();
    }

    if (wake.length > 0 || rings.length > 0 || sparks.length > 0 || (now - lastFxTs < 1200)) {
      fxRafId = requestAnimationFrame(renderFx);
    }
  }

  if (!reduced) {
    fxCanvas = document.createElement('canvas');
    fxCanvas.id = 'portfolioFxCanvas';
    fxCanvas.setAttribute('aria-hidden', 'true');
    document.body.appendChild(fxCanvas);
    fxCtx = fxCanvas.getContext('2d');

    const resizeFx = () => {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      fxCanvas.width = Math.max(1, Math.round(window.innerWidth * dpr));
      fxCanvas.height = Math.max(1, Math.round(window.innerHeight * dpr));
      fxCtx.setTransform(dpr, 0, 0, dpr, 0, 0);
    };
    resizeFx();
    window.addEventListener('resize', resizeFx, { passive: true });

    let prevX = 0, prevY = 0;
    window.addEventListener('pointermove', e => {
      const x = e.clientX, y = e.clientY;
      const dx = x - prevX, dy = y - prevY;
      const dist2 = dx * dx + dy * dy;
      if (dist2 < 28) return;
      prevX = x; prevY = y;
      lastFxTs = performance.now();
      const fast = dist2 > 900;
      const color = fast ? (isDark() ? '#38bdf8' : '#0284c7') : (isDark() ? '#ef4444' : '#dc2626');
      wake.push({ x, y, life: 1, color });
      if (wake.length > 22) wake.shift();
      if (fast && sparks.length < 32) {
        sparks.push({ x, y, vx: dx * 0.08 + (Math.random() - 0.5) * 1.4, vy: dy * 0.08 + (Math.random() - 0.5) * 1.4, life: 0.85, color });
      }
      startFx();
    }, { passive: true });

    document.addEventListener('click', e => {
      if (e.target && e.target.closest('a, button')) spawnShockwave(e.clientX, e.clientY);
    });
  }

  document.addEventListener('visibilitychange', () => {
    if (document.hidden) stopFx();
  });

  // ---------------------------------------------------------------------------
  // LAYER 2: Full-Page Scroll Telemetry Laser Beam (tracks ALL sections)
  // ---------------------------------------------------------------------------
  if (!reduced) {
    const rail = document.createElement('div');
    rail.className = 'cm-page-laser';
    rail.setAttribute('aria-hidden', 'true');
    const fill = document.createElement('div');
    fill.className = 'cm-page-laser-fill';
    rail.appendChild(fill);
    document.body.appendChild(rail);

    let ticking = false;
    const syncLaser = () => {
      ticking = false;
      const maxScroll = Math.max(1, document.documentElement.scrollHeight - window.innerHeight);
      const p = Math.max(0, Math.min(1, window.scrollY / maxScroll));
      fill.style.transform = `scaleY(${p.toFixed(3)})`;
    };
    window.addEventListener('scroll', () => {
      if (!ticking) { ticking = true; requestAnimationFrame(syncLaser); }
    }, { passive: true });
    syncLaser();
  }

  // ---------------------------------------------------------------------------
  // LAYER 3: 3D-Tilt & Exploded-View Architecture Teardown (#hairline-arch-box)
  // ---------------------------------------------------------------------------
  const archBox = document.getElementById('hairline-arch-box');
  const ANATOMY_SPECS = [
    ['LAYER 01 · IaC & CI/CD', 'Terraform + Helmfile + Snyk + Semgrep · 80% pre-prod policy block · -70% rollout effort.'],
    ['LAYER 02 · ZERO-TRUST IAM', 'Least-privilege AWS IAM + OIDC + Wiz runtime posture · 0 long-lived static keys.'],
    ['LAYER 03 · K8s RUNTIME', 'AKS / EKS distroless images + PodSecurity + RBAC · -65% container CVEs · 99.9% uptime.'],
    ['LAYER 04 · SPLUNK FINOPS', 'SmartStore S3 tiering + automated retention · -45% hot-tier storage spend.']
  ];

  if (archBox) {
    const eyebrow = archBox.querySelector('.hl-eyebrow');
    if (eyebrow) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'cm-explode-btn';
      btn.setAttribute('aria-pressed', 'false');
      btn.textContent = '⬡ Explode Layers';
      btn.addEventListener('click', e => {
        const exploded = archBox.classList.toggle('is-exploded');
        btn.classList.toggle('is-exploded', exploded);
        btn.setAttribute('aria-pressed', String(exploded));
        btn.textContent = exploded ? '⬢ Collapse Layers' : '⬡ Explode Layers';
        spawnShockwave(e.clientX, e.clientY);
      });
      eyebrow.appendChild(btn);
    }

    if (canHover && !reduced) {
      archBox.addEventListener('pointermove', e => {
        const r = archBox.getBoundingClientRect();
        const px = (e.clientX - r.left) / r.width;
        const py = (e.clientY - r.top) / r.height;
        archBox.style.setProperty('--mx', (px * 100).toFixed(1) + '%');
        archBox.style.setProperty('--my', (py * 100).toFixed(1) + '%');
        const rx = (py - 0.5) * -4.2;
        const ry = (px - 0.5) * 4.2;
        archBox.style.transform = `perspective(1100px) rotateX(${rx.toFixed(2)}deg) rotateY(${ry.toFixed(2)}deg)`;
      }, { passive: true });
      archBox.addEventListener('pointerleave', () => {
        archBox.style.transform = 'perspective(1100px) rotateX(0deg) rotateY(0deg)';
      }, { passive: true });
    }
  }

  // ---------------------------------------------------------------------------
  // LAYER 4: Kinetic Scroll Reveal + 3D Tactile Tilt & Specular Spotlight on ALL Cards
  // ---------------------------------------------------------------------------
  const cardSelectors = [
    '#about .grid > div',
    '#certifications .grid > div',
    '#skills .grid > div',
    '#experience .space-y-8 > div',
    '#experience .space-y-6 > div',
    '#projects .grid > div'
  ].join(', ');

  const cards = Array.from(document.querySelectorAll(cardSelectors));
  if (!reduced && 'IntersectionObserver' in window) {
    const revObs = new IntersectionObserver(entries => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          entry.target.classList.add('cm-in');
          revObs.unobserve(entry.target);
        }
      }
    }, { threshold: 0.01, rootMargin: '140px 0px 140px 0px' });

    cards.forEach((el, idx) => {
      el.classList.add('cm-reveal', 'cm-spotlight');
      el.style.transitionDelay = ((idx % 3) * 40) + 'ms';
      revObs.observe(el);
    });

    // Fast-scroll safety sweep: any card above or inside the viewport is guaranteed visible
    const sweepVisible = () => {
      const vh = window.innerHeight || 800;
      for (const el of cards) {
        if (el.classList.contains('cm-in')) continue;
        const r = el.getBoundingClientRect();
        if (r.top < vh + 120) { el.classList.add('cm-in'); revObs.unobserve(el); }
      }
    };
    window.addEventListener('scroll', sweepVisible, { passive: true });
    sweepVisible();
  } else {
    cards.forEach(el => el.classList.add('cm-spotlight'));
  }

  if (canHover && !reduced) {
    cards.forEach(card => {
      card.addEventListener('pointermove', e => {
        const r = card.getBoundingClientRect();
        const px = (e.clientX - r.left) / r.width;
        const py = (e.clientY - r.top) / r.height;
        card.style.setProperty('--mx', (px * 100).toFixed(1) + '%');
        card.style.setProperty('--my', (py * 100).toFixed(1) + '%');
        const rx = (py - 0.5) * -3.5;
        const ry = (px - 0.5) * 3.5;
        card.style.transform = `perspective(950px) rotateX(${rx.toFixed(2)}deg) rotateY(${ry.toFixed(2)}deg) translateY(-3px)`;
      }, { passive: true });
      card.addEventListener('pointerleave', () => {
        card.style.transform = '';
      }, { passive: true });
    });

    // Magnetic hover pull on primary CTAs across all sections
    document.querySelectorAll('#main-content a.bg-red-600, #projects a.bg-red-600, #contact button[type="submit"]').forEach(btn => {
      btn.classList.add('cm-magnetic');
      btn.addEventListener('pointermove', e => {
        const r = btn.getBoundingClientRect();
        const dx = (e.clientX - (r.left + r.width / 2)) * 0.16;
        const dy = (e.clientY - (r.top + r.height / 2)) * 0.2;
        btn.style.transform = `translate3d(${dx.toFixed(1)}px, ${dy.toFixed(1)}px, 0)`;
      }, { passive: true });
      btn.addEventListener('pointerleave', () => {
        btn.style.transform = 'translate3d(0, 0, 0)';
      }, { passive: true });
    });
  }

  // ---------------------------------------------------------------------------
  // LAYER 4b: Kinetic Hero Word Rise + Shimmer & Section Title Blur-to-Sharp Reveal
  // (Zero extra underlines; safe DOM textContent only)
  // ---------------------------------------------------------------------------
  const heroH1 = document.querySelector('#main-content h1.hero-title');
  if (heroH1 && !reduced) {
    const rawText = (heroH1.textContent || '').trim();
    const words = rawText.split(/\s+/).filter(Boolean);
    if (words.length > 0) {
      heroH1.replaceChildren();
      words.forEach((word, i) => {
        const mask = document.createElement('span');
        mask.className = 'cm-hero-word-mask';
        const inner = document.createElement('span');
        inner.className = 'cm-hero-word';
        inner.style.setProperty('--cm-delay', (i * 110) + 'ms');
        inner.textContent = word;
        mask.appendChild(inner);
        heroH1.appendChild(mask);
        if (i < words.length - 1) heroH1.appendChild(document.createTextNode(' '));
      });
      setTimeout(() => heroH1.classList.add('cm-shimmer-ready'), 520);
    }
  }

  const sectionTitles = Array.from(document.querySelectorAll('#about h2, #certifications h2, #skills h2, #experience h2, #projects h2, #blogs h2, #contact h2'));
  if (!reduced && 'IntersectionObserver' in window && sectionTitles.length) {
    const titleObs = new IntersectionObserver(entries => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          entry.target.classList.add('cm-in');
          titleObs.unobserve(entry.target);
        }
      }
    }, { threshold: 0.01, rootMargin: '120px 0px 120px 0px' });

    sectionTitles.forEach(h2 => {
      h2.classList.add('cm-title-reveal');
      titleObs.observe(h2);
    });

    const sweepTitles = () => {
      const vh = window.innerHeight || 800;
      for (const h2 of sectionTitles) {
        if (h2.classList.contains('cm-in')) continue;
        if (h2.getBoundingClientRect().top < vh + 100) { h2.classList.add('cm-in'); titleObs.unobserve(h2); }
      }
    };
    window.addEventListener('scroll', sweepTitles, { passive: true });
    sweepTitles();
  }

  // ---------------------------------------------------------------------------
  // LAYER 5: Circular Theme-Transition Ripple on Dark <-> Light Toggle
  // ---------------------------------------------------------------------------
  const themeToggle = document.getElementById('theme-toggle');
  if (themeToggle && !reduced) {
    themeToggle.addEventListener('change', () => {
      const track = document.getElementById('slider-track') || themeToggle;
      const r = track.getBoundingClientRect();
      const rip = document.createElement('div');
      rip.className = 'cm-theme-ripple';
      rip.style.left = (r.left + r.width / 2) + 'px';
      rip.style.top = (r.top + r.height / 2) + 'px';
      document.body.appendChild(rip);
      setTimeout(() => rip.remove(), 600);
    });
  }
})();
