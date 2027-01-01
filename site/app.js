// Both videos are local, so playback also works directly from file://.
const motion = window.matchMedia('(prefers-reduced-motion: reduce)');
const intro = document.getElementById('intro-overlay');
const impact = document.getElementById('impact');
const mascot = document.querySelector('.hero-img');
const toggle = document.querySelector('.motion-control');
let inView = false;
let paused = false;
let timeout;

function syncMascot() {
  const visible = inView && !document.hidden && !intro.open;
  if (visible && !motion.matches && !paused) {
    mascot.play().catch(error => {
      if (error.name !== 'AbortError') toggle.hidden = true;
    });
  } else {
    mascot.pause();
  }
  if (motion.matches) toggle.hidden = true;
  document.body.classList.toggle('motion-paused', paused);
  toggle.textContent = paused ? '▶' : 'Ⅱ';
  toggle.setAttribute('aria-label', paused ? 'Play animation' : 'Pause animation');
}
mascot.addEventListener('playing', () => { toggle.hidden = motion.matches; });
toggle.addEventListener('click', () => {
  paused = !paused;
  syncMascot();
});

// Use the video clock so the camera and reveal stay in sync even on slow loads.
// Keep the obsidian overlay opaque while buffering so the hero never flashes underneath.
let diveFrame;
function followDive() {
  const t = impact.currentTime;
  // Start expanding early enough that the 4:3 video's flat edges stay off-screen
  // before the spreading blood pool touches them.
  const progress = Math.max(0, Math.min(1, (t - 1.62) / .92));
  const zoom = progress * progress * (3 - 2 * progress);
  const cover = Math.max(innerWidth / impact.clientWidth, innerHeight / impact.clientHeight);
  const scale = 1 + zoom * (cover * 1.42 - 1);
  impact.style.transform = `translate(-50%, -50%) scale(${scale})`;
  impact.style.opacity = Math.min(1, t / .14);
  if (t > 1.75) {
    // Relax the radial vignette as the blood fills the viewport so no dark edges linger.
    const open = Math.max(0, Math.min(1, (t - 1.75) / .55));
    const inner = (58 + open * 42).toFixed(1);
    const outer = (99 + open * 45).toFixed(1);
    const mask = `radial-gradient(ellipse closest-side at 50% 50%, black ${inner}%, transparent ${outer}%)`;
    impact.style.webkitMaskImage = mask;
    impact.style.maskImage = mask;
  }
  const reveal = Math.max(0, Math.min(1, (t - 2.48) / .38));
  intro.style.opacity = 1 - reveal * reveal * (3 - 2 * reveal);
  diveFrame = requestAnimationFrame(followDive);
}

function finishIntro() {
  document.documentElement.classList.remove('intro-pending');
  if (!intro.open) return;
  clearTimeout(timeout);
  cancelAnimationFrame(diveFrame);
  impact.pause();
  intro.close();
  intro.style.removeProperty('opacity');
  impact.style.removeProperty('transform');
  impact.style.removeProperty('opacity');
  impact.style.removeProperty('mask-image');
  impact.style.removeProperty('webkit-mask-image');
  syncMascot();
}

function playIntro() {
  if (motion.matches || !intro.showModal || intro.open) {
    document.documentElement.classList.remove('intro-pending');
    return;
  }
  impact.preload = 'auto';
  impact.style.opacity = '0';
  intro.showModal();
  document.documentElement.classList.remove('intro-pending');
  syncMascot();
  timeout = setTimeout(finishIntro, 4800);
  followDive();
  impact.play().catch(finishIntro);
}
// Any deliberate interaction dismisses the first-visit film. Wait for click
// rather than pointerdown so a tap cannot activate a link underneath it.
intro.addEventListener('click', finishIntro);
intro.addEventListener('wheel', finishIntro, { passive: true });
intro.addEventListener('touchmove', finishIntro, { passive: true });
intro.addEventListener('keydown', event => {
  if (event.ctrlKey || event.altKey || event.metaKey || event.key === 'Shift') return;
  event.preventDefault();
  finishIntro();
});
intro.addEventListener('cancel', event => { event.preventDefault(); finishIntro(); });
impact.addEventListener('ended', finishIntro);
impact.addEventListener('error', finishIntro);
impact.addEventListener('playing', () => {
  clearTimeout(timeout);
  timeout = setTimeout(finishIntro, 4200);
}, { once: true });
motion.addEventListener('change', () => {
  if (motion.matches) finishIntro();
  syncMascot();
});
document.addEventListener('visibilitychange', () => {
  if (document.hidden) finishIntro();
  syncMascot();
});

const firstVisit = document.documentElement.classList.contains('intro-pending');
if (firstVisit) {
  try { sessionStorage.setItem('spot-intro', 'seen'); } catch { /* Some file:// policies disable storage. */ }
  playIntro();
} else {
  document.documentElement.classList.remove('intro-pending');
}
new IntersectionObserver(([entry]) => {
  inView = entry.isIntersecting;
  syncMascot();
}).observe(mascot);

// 3. ACCESSIBLE COPY BUTTONS (Invoker Commands + click fallback)
// =========================================================================
const copyTimers = new WeakMap();
let lastCopyMessage = '';

function legacyCopy(text) {
  const prev = document.activeElement;
  const field = Object.assign(document.createElement('textarea'), { value: text });
  field.setAttribute('readonly', '');
  field.style.cssText = 'position:fixed;inset-block-start:0;opacity:0';
  document.body.append(field);
  field.select();
  try { return document.execCommand('copy'); }
  finally { field.remove(); prev?.focus({ preventScroll: true }); }
}

function reportCopy(button, ok) {
  const tip = button.nextElementSibling;
  clearTimeout(copyTimers.get(button));
  button.removeAttribute('data-copied');
  button.removeAttribute('data-failed');
  let msg = ok ? 'Copied' : 'Copy failed';
  if (msg === lastCopyMessage) msg += '\u00A0';
  lastCopyMessage = msg;
  tip.textContent = '';
  void button.offsetWidth;
  button.setAttribute(ok ? 'data-copied' : 'data-failed', '');
  requestAnimationFrame(() => { tip.textContent = msg; });
  copyTimers.set(button, setTimeout(() => {
    button.removeAttribute('data-copied');
    button.removeAttribute('data-failed');
    tip.textContent = '';
  }, 1800));
}

async function copyFrom(button, target) {
  const text = target.matches('input, textarea') ? target.value : target.innerText.trim();
  if (!text) return;
  try {
    await navigator.clipboard.writeText(text);
    reportCopy(button, true);
  } catch {
    reportCopy(button, legacyCopy(text));
  }
}

if ('CommandEvent' in window) {
  document.addEventListener('command', (e) => {
    if (e.command === '--copy') copyFrom(e.source, e.target);
  }, true);
} else {
  document.addEventListener('click', (e) => {
    if (e.defaultPrevented) return;
    const btn = e.target.closest('button[command="--copy"]');
    if (!btn) return;
    const target = document.getElementById(btn.getAttribute('commandfor'));
    if (target) copyFrom(btn, target);
  });
}

// =========================================================================
// 4. ACCESSIBLE TABS FOR FIG. 1–6 CHALKBOARD PLATES
// =========================================================================
const tabs = Array.from(document.querySelectorAll('.tablist [role="tab"]'));
const panels = tabs.map((t) => document.getElementById(t.id.replace('tab-', 'panel-')));

function selectTab(selected, moveFocus = false) {
  tabs.forEach((tab, i) => {
    const active = tab === selected;
    tab.ariaSelected = String(active);
    tab.tabIndex = active ? 0 : -1;
    const panel = panels[i];
    if (active) {
      panel.removeAttribute('hidden');
      panel.tabIndex = 0;
    } else {
      panel.setAttribute('hidden', 'until-found');
      panel.removeAttribute('tabindex');
    }
  });
  if (moveFocus) {
    selected.focus();
    selected.scrollIntoView({ block: 'nearest', inline: 'nearest' });
  }
}

tabs.forEach((tab, i) => {
  tab.addEventListener('click', () => selectTab(tab));
  tab.addEventListener('keydown', (e) => {
    let next = null;
    if (e.key === 'ArrowRight') next = (i + 1) % tabs.length;
    else if (e.key === 'ArrowLeft') next = (i - 1 + tabs.length) % tabs.length;
    else if (e.key === 'Home') next = 0;
    else if (e.key === 'End') next = tabs.length - 1;
    if (next !== null) {
      e.preventDefault();
      selectTab(tabs[next], true);
    }
  });
});
panels.forEach((panel, i) => panel.addEventListener('beforematch', () => selectTab(tabs[i])));

// =========================================================================
// 5. LIVE BLOOD SPOT SEARCH BAR SIMULATOR
// =========================================================================
const CORPUS = [
  { icon: 'EXE', kind: 'app', name: 'explorer.exe', path: 'C:\\Windows', ext: 'exe', age: '2m ago' },
  { icon: 'EXE', kind: 'app', name: 'explorer.exe', path: 'C:\\Windows\\SysWOW64', ext: 'exe' },
  { icon: 'LNK', kind: 'app', name: 'File Explorer.lnk', path: 'C:\\Users\\you\\AppData\\Roaming\\Microsoft\\Windows\\Start Menu', ext: 'lnk' },
  { icon: 'DIR', kind: 'dir', name: 'Explorer', path: 'C:\\Users\\you\\AppData\\Local\\Microsoft\\Windows', ext: '' },
  { icon: '>_', kind: 'sys', name: 'Terminal', path: 'Windows Terminal · wt.exe', ext: 'exe', sys: true, alias: 'terminal wt console' },
  { icon: 'C:', kind: 'sys', name: 'Command Prompt', path: 'Windows App · cmd.exe', ext: 'exe', sys: true, alias: 'terminal cmd' },
  { icon: 'PS', kind: 'sys', name: 'PowerShell', path: 'Windows App · powershell.exe', ext: 'exe', sys: true, alias: 'terminal powershell' },
  { icon: 'DIR', kind: 'dir', name: 'terminal', path: 'C:\\Users\\you\\AppData\\Local\\Programs\\Python\\Python312\\Lib\\site-packages\\humanfriendly', ext: '' },
  { icon: 'EXE', kind: 'app', name: 'chrome.exe', path: 'C:\\Program Files\\Google\\Chrome\\Application', ext: 'exe', alias: 'chrme' },
  { icon: 'DLL', kind: 'file', name: 'chrome_elf.dll', path: 'C:\\Program Files\\Google\\Chrome\\Application', ext: 'dll', noise: true },
  { icon: 'LNK', kind: 'app', name: 'Google Chrome.lnk', path: 'C:\\ProgramData\\Microsoft\\Windows\\Start Menu\\Programs', ext: 'lnk' },
  { icon: 'PDF', kind: 'file', name: 'Resume.pdf', path: 'C:\\Users\\you\\Downloads', ext: 'pdf', age: '14m ago' },
  { icon: 'PDF', kind: 'file', name: 'Resume_2027_Systems.pdf', path: 'C:\\Users\\you\\Documents', ext: 'pdf', age: '3h ago' },
  { icon: 'DIR', kind: 'dir', name: 'Downloads', path: 'C:\\Users\\you', ext: '', age: '14m ago' },
  { icon: 'SYS', kind: 'sys', name: 'Settings', path: 'Windows Settings · ms-settings:', ext: '', sys: true, alias: 'settings' },
  { icon: 'EXE', kind: 'app', name: 'notepad.exe', path: 'C:\\Windows\\System32', ext: 'exe' },
  { icon: 'MD', kind: 'file', name: 'README.md', path: 'C:\\Users\\you\\Projects', ext: 'md', age: 'just now' },
  { icon: 'EXE', kind: 'app', name: 'BloodSpot-Setup-v0.2.1-win-x64.exe', path: 'C:\\Users\\you\\Downloads', ext: 'exe', age: '1h ago' },
];
function ageMinutes(item) {
  if (item.age === 'just now') return 0;
  return parseInt(item.age, 10) * (item.age.includes('h') ? 60 : 1);
}
const RECENT_ITEMS = CORPUS.filter(item => item.age).sort((a,b) => ageMinutes(a) - ageMinutes(b));

const spotInput = document.getElementById('spot-input');
const spotList = document.getElementById('spot-results');
const spotSubhead = document.getElementById('spot-subhead');
const spotStats = document.getElementById('spot-stats');
const presetBtns = Array.from(document.querySelectorAll('.preset-btn'));
let selectedIdx = 0;

function scoreMatch(item, rawQuery) {
  const q = rawQuery.trim().toLowerCase();
  if (!q) return 0;
  const tokens = q.split(/\s+/).filter(Boolean);
  const nameLo = item.name.toLowerCase();
  const hay = `${nameLo} ${item.path.toLowerCase()} ${item.alias || ''}`;
  let score = item.kind === 'sys' ? 140 : item.kind === 'app' ? 110 : item.kind === 'dir' ? 60 : 40;
  for (const tok of tokens) {
    if (tok.startsWith('!')) {
      const excl = tok.slice(1);
      if (excl && hay.includes(excl)) return null;
      continue;
    }
    if (tok.startsWith('ext:')) {
      if (item.ext !== tok.slice(4)) return null;
      score += 120; continue;
    }
    if (tok.startsWith('folder:')) {
      if (item.kind !== 'dir') return null;
      const t = tok.slice(7);
      if (t && !hay.includes(t)) return null;
      score += 100; continue;
    }
    if (tok === 'chrme' && nameLo.includes('chrome')) { score += 90; continue; }
    if (!hay.includes(tok)) return null;
    const stem = nameLo.includes('.') ? nameLo.slice(0, nameLo.lastIndexOf('.')) : nameLo;
    if (nameLo === tok || (item.kind === 'app' && stem === tok)) score += 220;
    else if (nameLo.startsWith(tok)) score += 120;
    else score += 60;
    if (item.path.toLowerCase() === 'c:\\windows') score += 40;
  }
  if (item.noise && !q.includes('dll')) score -= 400;
  return score;
}

function renderDemo(expand = false) {
  const raw = spotInput.value;
  const q = raw.trim().toLowerCase();
  let rows = [];
  if (!q) {
    spotSubhead.hidden = false;
    rows = RECENT_ITEMS.slice(0, 5);
    spotStats.textContent = `${rows.length} MOST RECENT`;
  } else {
    spotSubhead.hidden = true;
    rows = CORPUS.map((item) => ({ item, score: scoreMatch(item, q) }))
      .filter((x) => x.score !== null)
      .sort((a, b) => b.score - a.score)
      .map((x) => x.item);
    const count = rows.length;
    rows = rows.slice(0, 5);
    spotStats.textContent = (count > 5 ? '5 OF ' : '') + count + (count === 1 ? ' MATCH' : ' MATCHES');
  }
  if (selectedIdx >= rows.length) selectedIdx = 0;
  if (rows.length) spotInput.setAttribute('aria-activedescendant', 'sample-' + selectedIdx);
  else spotInput.removeAttribute('aria-activedescendant');
  spotList.innerHTML = '';
  if (!rows.length) {
    const li = document.createElement('li');
    li.className = 'spot-empty';
    li.textContent = `No matches for "${raw.trim()}". Try explorer, terminal, chrome !dll, ext:pdf resume, or chrme.`;
    spotList.append(li);
  } else {
    rows.forEach((it, idx) => {
      const li = document.createElement('li');
      li.className = 'spot-row';
      li.role = 'option';
      li.id = 'sample-' + idx;
      li.setAttribute('aria-selected', String(idx === selectedIdx));
      const icon = document.createElement('span');
      icon.className = `spot-icon ${it.sys ? 'is-sys' : it.kind === 'app' ? 'is-app' : ''}`;
      icon.textContent = it.icon;
      const meta = document.createElement('div');
      meta.className = 'spot-meta';
      const nameLine = document.createElement('div');
      nameLine.className = 'spot-name-line';
      const nm = document.createElement('span'); nm.textContent = it.name; nameLine.append(nm);
      if (it.sys) {
        const badge = document.createElement('span'); badge.className = 'tag tag-blood'; badge.textContent = 'SYS'; nameLine.append(badge);
      }
      const pEl = document.createElement('div'); pEl.className = 'spot-path'; pEl.textContent = it.path;
      if (expand && idx === selectedIdx) {
        li.dataset.expanded = '';
        if (!it.sys) pEl.textContent = it.path + '\\' + it.name;
      }
      meta.append(nameLine, pEl);
      const chip = document.createElement('span'); chip.className = 'spot-chip';
      chip.textContent = (!q && it.age) ? it.age : `ALT+${idx + 1}`;
      li.append(icon, meta, chip);
      li.addEventListener('click', () => {
        selectedIdx = idx;
        renderDemo(!li.hasAttribute('data-expanded'));
        spotInput.focus({ preventScroll: true });
      });
      spotList.append(li);
    });
  }
  presetBtns.forEach((btn) => btn.setAttribute('aria-pressed', String(btn.dataset.query.toLowerCase() === q)));
}

spotInput?.addEventListener('input', () => { selectedIdx = 0; renderDemo(); });
spotInput?.addEventListener('keydown', (e) => {
  const count = spotList.querySelectorAll('.spot-row').length;
  if (!count) return;
  if (e.isComposing) return;
  if (e.altKey && /^[1-5]$/.test(e.key) && Number(e.key) <= count) {
    e.preventDefault();
    selectedIdx = Number(e.key) - 1;
    renderDemo(true);
  }
  else if (e.key === 'Enter') {
    e.preventDefault();
    renderDemo(!spotList.querySelector('[data-expanded]'));
  }
  else if (e.key === 'Escape') renderDemo();
  else if (e.key === 'ArrowDown') { e.preventDefault(); selectedIdx = (selectedIdx + 1) % count; renderDemo(); }
  else if (e.key === 'ArrowUp') { e.preventDefault(); selectedIdx = (selectedIdx - 1 + count) % count; renderDemo(); }
});
presetBtns.forEach((btn) => {
  btn.addEventListener('click', () => {
    spotInput.value = btn.dataset.query;
    selectedIdx = 0;
    renderDemo();
    spotInput.focus({ preventScroll: true });
  });
});
renderDemo();
