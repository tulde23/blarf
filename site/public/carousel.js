// The filter shelves on the home page: arrows that wrap around (past the last sticker back to the
// first, and the other way) and a dot for each sticker. This is
// the site's only script. It stores nothing and sends nothing anywhere. Without it the shelves
// still scroll, with the browser's own CSS arrows and dots where it has them (site.css).
(() => {
  const still = window.matchMedia('(prefers-reduced-motion: reduce)');

  for (const shelf of document.querySelectorAll('.shelf')) {
    const row = shelf.querySelector('.filters');
    const stickers = row ? [...row.querySelectorAll('.filter')] : [];
    if (stickers.length < 2) continue;
    shelf.classList.add('js-carousel');

    // The row goes in a frame that the arrows sit on, halfway over its ends.
    const frame = document.createElement('div');
    frame.className = 'shelf-frame';
    row.before(frame);
    frame.append(row);

    const glide = () => (still.matches ? 'auto' : 'smooth');
    const most = () => row.scrollWidth - row.clientWidth;
    const step = () => stickers[1].offsetLeft - stickers[0].offsetLeft;
    // The first sticker that's fully in view: the one the dots show.
    const current = () => {
      if (row.scrollLeft >= most() - 2) return stickers.length - 1;
      return Math.max(0, Math.min(stickers.length - 1, Math.round(row.scrollLeft / step())));
    };
    const show = (i) => row.scrollTo({ left: Math.min(most(), stickers[i].offsetLeft - stickers[0].offsetLeft), behavior: glide() });

    const arrow = (way, label, text) => {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = `shelf-arrow ${way}`;
      b.setAttribute('aria-label', label);
      b.textContent = text;
      frame.append(b);
      return b;
    };
    arrow('back', `Back through ${shelf.querySelector('.shelf-title')?.textContent.trim() ?? 'these'}`, '←').addEventListener('click', () => {
      if (row.scrollLeft <= 2) row.scrollTo({ left: most(), behavior: glide() });  // round to the end
      else row.scrollBy({ left: -step(), behavior: glide() });
    });
    arrow('more', 'More', '→').addEventListener('click', () => {
      if (row.scrollLeft >= most() - 2) row.scrollTo({ left: 0, behavior: glide() });  // round to the start
      else row.scrollBy({ left: step(), behavior: glide() });
    });

    const dots = document.createElement('div');
    dots.className = 'shelf-dots';
    const buttons = stickers.map((sticker, i) => {
      const d = document.createElement('button');
      d.type = 'button';
      d.className = 'shelf-dot';
      d.setAttribute('aria-label', `Show ${sticker.querySelector('h4')?.textContent ?? i + 1}`);
      d.addEventListener('click', () => show(i));
      dots.append(d);
      return d;
    });
    frame.after(dots);

    let queued = false;
    const update = () => {
      queued = false;
      const at = current();
      buttons.forEach((d, i) => d.toggleAttribute('aria-current', i === at));
    };
    const later = () => {
      if (!queued) {
        queued = true;
        requestAnimationFrame(update);
      }
    };
    row.addEventListener('scroll', later, { passive: true });
    window.addEventListener('resize', later);
    update();
  }
})();
