// HemoSight upload page: preview the photo, let the health worker draw a box around the
// inner eyelid, send it to /api/predict, and show the answer.
// Without JavaScript the form still posts to /check and the server renders the result.
(() => {
  const form = document.getElementById('check-form');
  const input = document.getElementById('photo');
  const area = document.getElementById('crop-area');
  const canvas = document.getElementById('crop-canvas');
  const ctx = canvas.getContext('2d');
  const clearBtn = document.getElementById('clear-box');
  const submitBtn = document.getElementById('submit-btn');
  const busy = document.getElementById('busy');
  const result = document.getElementById('result');
  const body = document.getElementById('result-body');
  const again = document.getElementById('again');
  const fields = ['crop_x', 'crop_y', 'crop_w', 'crop_h'].map((id) => document.getElementById(id));

  let bitmap = null;   // the photo, already turned upright (EXIF orientation applied)
  let scale = 1;       // canvas pixels per photo pixel
  let box = null;      // in photo pixels: {x, y, w, h}
  let start = null;

  function draw() {
    if (!bitmap) return;
    ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
    if (box) {
      ctx.fillStyle = 'rgb(0 0 0 / 0.45)';
      const b = { x: box.x * scale, y: box.y * scale, w: box.w * scale, h: box.h * scale };
      ctx.fillRect(0, 0, canvas.width, b.y);
      ctx.fillRect(0, b.y + b.h, canvas.width, canvas.height - b.y - b.h);
      ctx.fillRect(0, b.y, b.x, b.h);
      ctx.fillRect(b.x + b.w, b.y, canvas.width - b.x - b.w, b.h);
      ctx.lineWidth = 3;
      ctx.strokeStyle = '#ffd400';
      ctx.strokeRect(b.x, b.y, b.w, b.h);
    }
  }

  function saveBox() {
    const v = box ? [box.x, box.y, box.w, box.h].map(Math.round) : ['', '', '', ''];
    fields.forEach((f, i) => { f.value = v[i]; });
  }

  input.addEventListener('change', async () => {
    box = null; saveBox();
    result.hidden = true;
    const file = input.files[0];
    if (!file) { area.hidden = true; return; }
    try {
      bitmap = await createImageBitmap(file, { imageOrientation: 'from-image' });
    } catch {
      area.hidden = true; bitmap = null; return; // the server will report an unreadable file
    }
    area.hidden = false;
    const maxW = canvas.parentElement.clientWidth;
    scale = Math.min(1, maxW / bitmap.width);
    canvas.width = Math.round(bitmap.width * scale);
    canvas.height = Math.round(bitmap.height * scale);
    draw();
  });

  function toPhoto(e) {
    const r = canvas.getBoundingClientRect();
    const cx = ((e.clientX - r.left) / r.width) * canvas.width;
    const cy = ((e.clientY - r.top) / r.height) * canvas.height;
    return {
      x: Math.max(0, Math.min(bitmap.width, cx / scale)),
      y: Math.max(0, Math.min(bitmap.height, cy / scale)),
    };
  }

  canvas.addEventListener('pointerdown', (e) => {
    if (!bitmap) return;
    canvas.setPointerCapture(e.pointerId);
    start = toPhoto(e);
    box = { x: start.x, y: start.y, w: 0, h: 0 };
  });
  canvas.addEventListener('pointermove', (e) => {
    if (!start) return;
    const p = toPhoto(e);
    box = { x: Math.min(start.x, p.x), y: Math.min(start.y, p.y), w: Math.abs(p.x - start.x), h: Math.abs(p.y - start.y) };
    draw();
  });
  const end = () => {
    if (!start) return;
    start = null;
    if (box && (box.w < 10 || box.h < 10)) box = null; // a tap, not a box
    saveBox(); draw();
  };
  canvas.addEventListener('pointerup', end);
  canvas.addEventListener('pointercancel', end);

  clearBtn.addEventListener('click', () => { box = null; saveBox(); draw(); });

  function el(tag, text, attrs = {}) {
    const n = document.createElement(tag);
    if (text) n.textContent = text; // textContent only: server text is never parsed as HTML
    Object.entries(attrs).forEach(([k, v]) => n.setAttribute(k, v));
    return n;
  }
  const pct = (x) => `${Math.round(x * 100)}%`;

  function show(r) {
    body.replaceChildren();
    if (r.ok) {
      const refer = r.label === 'likely_anemic';
      const v = el('p', null, { class: `verdict ${refer ? 'verdict-refer' : 'verdict-ok'}` });
      v.append(el('span', refer ? '!' : '✓', { class: 'verdict-icon', 'aria-hidden': 'true' }),
        refer ? 'Likely anemic: refer for a blood test' : 'Likely not anemic');
      body.append(v, el('p', r.advice.en), el('p', r.advice.rw, { lang: 'rw' }));
      const dl = el('dl', null, { class: 'numbers' });
      dl.append(el('dt', 'Confidence'), el('dd', pct(r.confidence)),
        el('dt', 'Model probability of anemia'), el('dd', `${pct(r.probability_anemic)} (refer at ${pct(r.threshold)} or more)`));
      body.append(dl);
    } else {
      const v = el('p', null, { class: 'verdict verdict-retake' });
      v.append(el('span', '↻', { class: 'verdict-icon', 'aria-hidden': 'true' }), 'Please take the photo again');
      const ul = el('ul');
      (r.problem_messages || []).forEach((m) => {
        const li = el('li', m.en); li.append(el('br'), el('span', m.rw, { lang: 'rw' })); ul.append(li);
      });
      if (r.error) ul.append(el('li', r.detail || 'The photo could not be sent.'));
      body.append(v, ul);
    }
    if (r.note) {
      const note = el('p', r.note.en, { class: 'note' });
      note.append(el('br'), el('span', r.note.rw, { lang: 'rw' }));
      body.append(note);
    }
    result.hidden = false;
    result.focus();
  }

  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    if (!input.files[0]) { input.reportValidity(); return; }
    submitBtn.disabled = true; busy.hidden = false;
    try {
      const resp = await fetch(form.dataset.api || '/api/predict', { method: 'POST', body: new FormData(form) });
      show(await resp.json());
    } catch {
      show({ ok: false, error: 'network', detail: 'Could not reach the server. Check the connection and try again.' });
    } finally {
      submitBtn.disabled = false; busy.hidden = true;
    }
  });

  again.addEventListener('click', () => {
    form.reset(); box = null; saveBox(); bitmap = null;
    area.hidden = true; result.hidden = true; input.focus();
  });
})();
