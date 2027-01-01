const filters = Array.from(document.querySelectorAll('.cl-filter'));
const groups = Array.from(document.querySelectorAll('.cl-group'));
const releases = Array.from(document.querySelectorAll('.cl-release'));

filters.forEach((btn) => {
  btn.addEventListener('click', () => {
    const kind = btn.dataset.filter;
    filters.forEach((b) => b.setAttribute('aria-pressed', String(b === btn)));
    groups.forEach((g) => {
      g.hidden = kind !== 'all' && g.dataset.kind !== kind;
    });
    releases.forEach((r) => {
      const anyVisible = Array.from(r.querySelectorAll('.cl-group')).some((g) => !g.hidden);
      r.hidden = !anyVisible;
    });
  });
});
