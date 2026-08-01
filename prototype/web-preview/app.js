// ═══════════════════════════════════════════════════════
// WAVE Camera — Dev Preview App
// Connects to WAVE-cloud: auth, datasets, upload
// ═══════════════════════════════════════════════════════

// ── State ──────────────────────────────────────────────
const S = {
  // Auth
  token: sessionStorage.getItem('wave_token') || '',
  user: null,

  // Connection
  serverUrl: localStorage.getItem('wave_server_url') || 'http://localhost:8000',

  // Data from cloud
  datasets: [],
  currentDatasetId: localStorage.getItem('wave_dataset_id') || '',
  currentImages: [],
  datasetImageCount: 0,

  // Camera
  stream: null,
  cameraActive: false,
  capturedBlob: null,
  capturedUrl: null,

  // UI
  view: 'loading', // 'loading' | 'login' | 'main'
  uploadState: '', // '' | 'uploading' | 'success' | 'error'
  uploadMsg: '',
};

// ── Helpers ────────────────────────────────────────────
const $ = (s) => document.querySelector(s);
const $$ = (s) => document.querySelectorAll(s);

function h(tag, attrs = {}, ...children) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k === 'class') el.className = v;
    else if (k.startsWith('on')) el.addEventListener(k.slice(2).toLowerCase(), v);
    else if (v !== undefined && v !== null && v !== false) el.setAttribute(k, v);
  }
  for (const c of children) {
    if (typeof c === 'string') el.appendChild(document.createTextNode(c));
    else if (c) el.appendChild(c);
  }
  return el;
}

function toast(msg, type = '') {
  const t = $('#toast');
  t.textContent = msg;
  t.className = `toast ${type} show`;
  clearTimeout(t._timer);
  t._timer = setTimeout(() => t.classList.remove('show'), 3000);
}

// ── API ────────────────────────────────────────────────
function api(path, opts = {}) {
  const headers = { ...opts.headers };
  if (S.token) headers['Authorization'] = `Bearer ${S.token}`;
  // Don't set Content-Type for FormData (browser sets it with boundary)
  if (!(opts.body instanceof FormData)) {
    headers['Content-Type'] = 'application/json';
  }
  return fetch(`${S.serverUrl}/api${path}`, { ...opts, headers })
    .then(r => r.json().then(data => ({ ok: r.ok, status: r.status, data })))
    .catch(err => ({ ok: false, status: 0, data: { ok: false, error: err.message } }));
}

async function apiJSON(path, opts = {}) {
  const headers = { ...opts.headers };
  if (S.token) headers['Authorization'] = `Bearer ${S.token}`;
  if (!(opts.body instanceof FormData)) {
    headers['Content-Type'] = 'application/json';
  }
  const res = await fetch(`${S.serverUrl}/api${path}`, { ...opts, headers });
  return { ok: res.ok, status: res.status, data: await res.json() };
}

// ── Auth ───────────────────────────────────────────────
async function checkAuth() {
  if (!S.token) return false;
  try {
    const res = await api('/auth/me');
    if (res.data.ok) {
      S.user = res.data.data;
      return true;
    }
  } catch (e) { /* token invalid */ }
  S.token = '';
  sessionStorage.removeItem('wave_token');
  return false;
}

async function doLogin() {
  const username = $('#login-username').value.trim();
  const password = $('#login-password').value.trim();
  const serverUrl = $('#login-server').value.trim();

  if (!username || !password) {
    toast('Enter username and password', 'error');
    return;
  }

  S.serverUrl = serverUrl;
  localStorage.setItem('wave_server_url', serverUrl);

  const form = new URLSearchParams();
  form.append('username', username);
  form.append('password', password);

  try {
    const res = await fetch(`${serverUrl}/api/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: form,
    });
    const data = await res.json();
    if (data.ok) {
      S.token = data.data.access_token;
      S.user = data.data.user;
      sessionStorage.setItem('wave_token', S.token);
      await loadDatasets();
      S.view = 'main';
      render();
      toast(`Welcome, ${S.user.display_name || S.user.username}`, 'success');
    } else {
      toast(data.error || 'Login failed', 'error');
    }
  } catch (e) {
    toast(`Connection error: ${e.message}`, 'error');
  }
}

function doLogout() {
  S.token = '';
  S.user = null;
  S.datasets = [];
  S.currentImages = [];
  S.capturedBlob = null;
  S.capturedUrl = null;
  sessionStorage.removeItem('wave_token');
  stopCamera();
  S.view = 'login';
  render();
}

// ── Datasets ───────────────────────────────────────────
async function loadDatasets() {
  try {
    const res = await api('/datasets');
    if (res.data.ok) {
      S.datasets = res.data.data;
      // Auto-select first or restore saved
      if (S.currentDatasetId && S.datasets.find(d => d.id === S.currentDatasetId)) {
        // keep it
      } else if (S.datasets.length > 0) {
        S.currentDatasetId = S.datasets[0].id;
      }
      if (S.currentDatasetId) await loadImages();
    }
  } catch (e) {
    toast('Failed to load datasets', 'error');
  }
}

async function loadImages() {
  if (!S.currentDatasetId) return;
  try {
    const res = await api(`/datasets/${S.currentDatasetId}/browse?page_size=30`);
    if (res.data.ok) {
      S.currentImages = res.data.data.images || [];
      S.datasetImageCount = res.data.data.pagination?.total || S.currentImages.length;
    }
  } catch (e) { /* silent */ }
}

async function selectDataset(id) {
  S.currentDatasetId = id;
  localStorage.setItem('wave_dataset_id', id);
  S.capturedBlob = null;
  S.capturedUrl = null;
  await loadImages();
  render();
}

async function uploadPhoto() {
  if (!S.capturedBlob || !S.currentDatasetId) return;

  S.uploadState = 'uploading';
  S.uploadMsg = 'Uploading...';
  render();

  try {
    const formData = new FormData();
    formData.append('file', S.capturedBlob, `camera_${Date.now()}.jpg`);

    const res = await fetch(
      `${S.serverUrl}/api/datasets/${S.currentDatasetId}/images`,
      {
        method: 'POST',
        headers: { 'Authorization': `Bearer ${S.token}` },
        body: formData,
      }
    );
    const data = await res.json();

    if (data.ok) {
      S.uploadState = 'success';
      S.uploadMsg = `Sent! Image #${data.data.image_id}`;
      S.capturedBlob = null;
      S.capturedUrl = null;
      // Refresh the image grid
      await loadImages();
      render();
      toast('Photo sent to WAVE-cloud!', 'success');
    } else {
      S.uploadState = 'error';
      S.uploadMsg = data.error || 'Upload failed';
      render();
      toast(data.error || 'Upload failed', 'error');
    }
  } catch (e) {
    S.uploadState = 'error';
    S.uploadMsg = e.message;
    render();
    toast(`Upload error: ${e.message}`, 'error');
  }

  // Clear upload state after a moment
  setTimeout(() => {
    S.uploadState = '';
    S.uploadMsg = '';
    render();
  }, 4000);
}

// ── Camera ─────────────────────────────────────────────
async function startCamera() {
  try {
    S.stream = await navigator.mediaDevices.getUserMedia({
      video: { facingMode: 'environment', width: { ideal: 1920 }, height: { ideal: 1080 } },
      audio: false,
    });
    S.cameraActive = true;
    S.capturedBlob = null;
    S.capturedUrl = null;
    render();
    // Attach stream after DOM update
    requestAnimationFrame(() => {
      const video = $('#camera-video');
      if (video) video.srcObject = S.stream;
    });
  } catch (e) {
    toast('Camera access denied', 'error');
  }
}

function stopCamera() {
  if (S.stream) {
    S.stream.getTracks().forEach(t => t.stop());
    S.stream = null;
  }
  S.cameraActive = false;
}

function capturePhoto() {
  const video = $('#camera-video');
  if (!video) return;

  const flash = $('#capture-flash');
  if (flash) { flash.classList.add('active'); setTimeout(() => flash.classList.remove('active'), 150); }

  const canvas = document.createElement('canvas');
  canvas.width = video.videoWidth || 1920;
  canvas.height = video.videoHeight || 1080;
  canvas.getContext('2d').drawImage(video, 0, 0);

  canvas.toBlob((blob) => {
    if (S.capturedUrl) URL.revokeObjectURL(S.capturedUrl);
    S.capturedBlob = blob;
    S.capturedUrl = URL.createObjectURL(blob);
    render();
    // Re-attach video stream after re-render
    requestAnimationFrame(() => {
      const v = $('#camera-video');
      if (v && S.stream) v.srcObject = S.stream;
    });
  }, 'image/jpeg', 0.92);
}

function discardCapture() {
  if (S.capturedUrl) URL.revokeObjectURL(S.capturedUrl);
  S.capturedBlob = null;
  S.capturedUrl = null;
  render();
  requestAnimationFrame(() => {
    const v = $('#camera-video');
    if (v && S.stream) v.srcObject = S.stream;
  });
}

// ── Image preview modal ────────────────────────────────
function imageUrl(img) {
  const value = img.preview_url || img.presign_url || img.thumbnail_url || '';
  if (!value) return '';
  try { return new URL(value, S.serverUrl).href; } catch { return value; }
}

function previewImage(img) {
  const url = imageUrl(img);
  if (!url) return;
  // Open image in new tab for simplicity, matching mobile behavior
  window.open(url, '_blank');
}

// ── Render ─────────────────────────────────────────────
function render() {
  const app = $('#app');
  if (!app) return;

  if (S.view === 'loading') {
    app.replaceChildren(renderLoading());
    return;
  }

  if (S.view === 'login') {
    app.replaceChildren(renderLogin());
    return;
  }

  // Main view
  app.replaceChildren(
    renderTopbar(),
    renderDatasetSelector(),
    renderContent(),
    renderUploadStatus(),
  );
}

function renderLoading() {
  return h('div', { class: 'loading-screen' },
    h('div', { class: 'spinner' }),
    h('span', {}, 'Connecting to WAVE-cloud...'),
  );
}

// ── Login view ─────────────────────────────────────────
function renderLogin() {
  return h('div', { class: 'login-screen' },
    h('div', { class: 'login-logo' }, 'WAVE'),
    h('div', { class: 'login-subtitle' }, 'Camera & Cloud'),
    h('div', { class: 'login-card' },
      h('h3', {}, 'Connect to WAVE-cloud'),
      h('div', { class: 'form-group' },
        h('label', {}, 'Server URL'),
        h('input', {
          id: 'login-server',
          type: 'text',
          value: S.serverUrl,
          placeholder: 'http://localhost:8000',
        }),
      ),
      h('div', { class: 'form-group' },
        h('label', {}, 'Username'),
        h('input', {
          id: 'login-username',
          type: 'text',
          placeholder: 'Your username',
          autocomplete: 'username',
        }),
      ),
      h('div', { class: 'form-group' },
        h('label', {}, 'Password'),
        h('input', {
          id: 'login-password',
          type: 'password',
          placeholder: 'Your password',
          autocomplete: 'current-password',
          onkeydown: (e) => { if (e.key === 'Enter') doLogin(); },
        }),
      ),
      h('button', { class: 'btn btn-primary', style: 'width:100%', onclick: doLogin }, 'Sign In'),
    ),
  );
}

// ── Topbar ─────────────────────────────────────────────
function renderTopbar() {
  const userName = S.user ? (S.user.display_name || S.user.username) : 'User';
  return h('div', { class: 'topbar' },
    h('span', { class: 'topbar-title' },
      h('span', { class: 'topbar-brand' }, 'WAVE'),
      ' Camera',
    ),
    h('button', { class: 'topbar-btn', onclick: doLogout }, userName, ' ▸'),
  );
}

// ── Dataset selector ───────────────────────────────────
function renderDatasetSelector() {
  const sel = h('select', {
    id: 'dataset-select',
    onchange: (e) => selectDataset(e.target.value),
  });

  if (S.datasets.length === 0) {
    sel.appendChild(h('option', { value: '' }, 'No datasets found'));
  } else {
    S.datasets.forEach(d => {
      const opt = h('option', { value: d.id }, `${d.name} (${d.image_count})`);
      if (d.id === S.currentDatasetId) opt.selected = true;
      sel.appendChild(opt);
    });
  }

  return h('div', { class: 'dataset-selector' },
    h('label', {}, 'Dataset:'),
    sel,
    h('button', {
      class: 'btn btn-secondary',
      style: 'height:36px;padding:0 12px;font-size:13px',
      onclick: async () => { await loadDatasets(); render(); }
    }, '↻'),
  );
}

// ── Content (camera + image grid) ──────────────────────
function renderContent() {
  const container = h('div', { class: 'content' });

  // Camera section (always visible at top)
  container.appendChild(renderCameraPreview());

  // Image grid below
  container.appendChild(renderImageGrid());

  return container;
}

function renderCameraPreview() {
  const area = h('div', { class: 'camera-preview-area' });

  if (S.cameraActive) {
    const video = h('video', { id: 'camera-video', autoplay: true, playsinline: true });
    area.appendChild(video);
    const flash = h('div', { class: 'flash', id: 'capture-flash' });
    area.appendChild(flash);

    if (S.capturedBlob) {
      const overlay = h('div', { class: 'captured-overlay' },
        h('img', { src: S.capturedUrl }),
      );
      area.appendChild(overlay);
    }
  } else {
    // Camera not active — show placeholder
    area.style.minHeight = '200px';
    area.style.display = 'flex';
    area.style.alignItems = 'center';
    area.style.justifyContent = 'center';
    area.style.flexDirection = 'column';
    area.style.gap = '8px';
    area.style.background = 'var(--surface-low)';
    area.style.border = '2px dashed var(--outline)';
    area.appendChild(h('div', { style: 'font-size:40px;opacity:0.3' }, '📷'));
    area.appendChild(h('div', { style: 'color:var(--text-muted);font-size:16px' }, 'Camera off'));
    area.appendChild(h('div', { style: 'color:var(--text-dim);font-size:13px' }, 'Tap the camera button below'));
  }

  // Camera controls
  let captureBtn;
  if (S.cameraActive) {
    if (S.capturedBlob) {
      captureBtn = h('button', {
        class: 'capture-btn danger',
        onclick: discardCapture,
        title: 'Discard',
      });
    } else {
      captureBtn = h('button', {
        class: 'capture-btn',
        onclick: capturePhoto,
        title: 'Capture',
      });
    }
  } else {
    captureBtn = h('button', {
      class: 'capture-btn',
      style: 'opacity:0.6',
      onclick: startCamera,
      title: 'Start Camera',
    });
  }

  const controls = h('div', { class: 'camera-controls' },
    // Upload button (when captured)
    S.capturedBlob
      ? h('button', { class: 'camera-action-btn primary', onclick: uploadPhoto, title: 'Send to Cloud' }, '↑')
      : h('div', { style: 'width:44px' }),
    captureBtn,
    // Toggle camera
    S.cameraActive
      ? h('button', { class: 'camera-action-btn', onclick: () => { stopCamera(); render(); }, title: 'Stop Camera' }, '✕')
      : h('div', { style: 'width:44px' }),
  );

  const wrapper = h('div', { class: 'camera-view' }, area, controls);
  return wrapper;
}

function renderImageGrid() {
  const grid = h('div', { class: 'image-grid' });

  if (S.currentImages.length === 0) {
    grid.appendChild(
      h('div', { class: 'image-grid-empty' },
        h('div', { class: 'icon' }, '🖼'),
        h('div', { class: 'label' }, 'No images yet'),
        h('div', { class: 'hint' }, 'Take a photo or upload via WAVE-cloud'),
      )
    );
  } else {
    S.currentImages.forEach(img => {
      const item = h('div', { class: 'image-grid-item', onclick: () => previewImage(img) });
      const url = imageUrl(img);
      if (url) {
        item.appendChild(h('img', { src: url, loading: 'lazy' }));
      } else {
        item.style.display = 'flex';
        item.style.alignItems = 'center';
        item.style.justifyContent = 'center';
        item.style.color = 'var(--text-dim)';
        item.style.fontSize = '12px';
        item.textContent = img.filename || 'img';
      }
      grid.appendChild(item);
    });
  }

  return grid;
}

function renderUploadStatus() {
  if (!S.uploadState) return h('div', {});

  const cls = `upload-status ${S.uploadState}`;
  const content = S.uploadState === 'uploading'
    ? [h('div', { class: 'spinner' }), h('span', {}, S.uploadMsg)]
    : [h('span', {}, S.uploadMsg)];

  return h('div', { class: cls }, ...content);
}

// ── Init ───────────────────────────────────────────────
async function init() {
  S.view = 'loading';
  render();

  const authed = await checkAuth();

  if (authed) {
    await loadDatasets();
    S.view = 'main';
    render();
    toast(`Connected · ${S.user?.display_name || S.user?.username}`, 'success');
  } else {
    S.view = 'login';
    render();
  }

  // Clean up camera on tab hide
  document.addEventListener('visibilitychange', () => {
    if (document.hidden && S.cameraActive) {
      stopCamera();
      render();
    }
  });
}

document.addEventListener('DOMContentLoaded', init);
