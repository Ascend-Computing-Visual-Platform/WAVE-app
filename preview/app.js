// WAVE Camera - Dev Preview App
// Mirrors the ArkUI Index.ets and Settings.ets behavior

// ── State ──────────────────────────────────────────────
const state = {
  serverUrl: localStorage.getItem('wave_server_url') || 'http://localhost:8000',
  datasetId: localStorage.getItem('wave_dataset_id') || 'wave-camera-uploads',
  authToken: localStorage.getItem('wave_auth_token') || '',
  stream: null,
  capturedBlob: null,
  isUploading: false,
  cameraActive: false,
};

// ── DOM refs ───────────────────────────────────────────
const $ = (sel) => document.querySelector(sel);
const $$ = (sel) => document.querySelectorAll(sel);

// ── Render ─────────────────────────────────────────────
function render() {
  const app = $('#app');

  // Header
  const header = ce('div', { class: 'header' },
    ce('h1', {}, 'WAVE Camera')
  );

  // Camera area
  const videoVisible = state.cameraActive && !state.capturedBlob;
  const capturedVisible = !!state.capturedBlob;
  const placeholderVisible = !videoVisible && !capturedVisible;

  const cameraArea = ce('div', { class: 'camera-area' });

  // Placeholder
  if (placeholderVisible) {
    cameraArea.appendChild(
      ce('div', { class: 'camera-placeholder' },
        ce('div', { class: 'camera-icon' }),
        ce('div', { class: 'label' }, 'Camera Preview'),
        ce('div', { class: 'hint' }, 'Tap "Take Photo" to capture')
      )
    );
  }

  // Video preview
  if (videoVisible) {
    const videoContainer = ce('div', { class: 'video-container' });
    const video = ce('video', { id: 'camera-video', autoplay: true, playsinline: true });
    const flash = ce('div', { class: 'capture-flash', id: 'capture-flash' });
    videoContainer.appendChild(video);
    videoContainer.appendChild(flash);
    cameraArea.appendChild(videoContainer);
  }

  // Captured image
  if (capturedVisible) {
    const preview = ce('div', { class: 'captured-preview' });
    const img = ce('img', { src: URL.createObjectURL(state.capturedBlob) });
    preview.appendChild(img);
    cameraArea.appendChild(preview);
  }

  // Status
  const statusClass = state.isUploading ? 'uploading' : '';
  const statusText = state.isUploading ? 'Uploading...' : state.capturedBlob ? 'Photo captured! Ready to send.' : 'Ready';
  const status = ce('div', { class: `status ${statusClass}` }, statusText);

  // Actions
  const actions = ce('div', { class: 'actions' });

  const btnCapture = ce('button', {
    class: `btn-capture ${state.cameraActive ? 'recording' : ''}`,
    onclick: () => (state.cameraActive ? capturePhoto() : startCamera())
  }, state.cameraActive ? 'Capture' : 'Take Photo');
  actions.appendChild(btnCapture);

  const btnUpload = ce('button', {
    class: 'btn-upload',
    disabled: !state.capturedBlob || state.isUploading
  });
  if (state.isUploading) {
    btnUpload.appendChild(ce('span', { class: 'spinner' }));
  } else {
    btnUpload.textContent = 'Send to Cloud';
  }
  btnUpload.onclick = () => uploadPhoto();
  actions.appendChild(btnUpload);

  // Settings link
  const footer = ce('div', { class: 'footer' },
    ce('button', { class: 'btn-settings', onclick: openSettings }, 'Settings')
  );

  app.replaceChildren(header, cameraArea, status, actions, footer);

  // Start video stream after DOM update if camera is active
  if (videoVisible) {
    attachVideoStream(state.stream);
  }
}

// ── Camera ─────────────────────────────────────────────
async function startCamera() {
  try {
    const stream = await navigator.mediaDevices.getUserMedia({
      video: { facingMode: 'environment', width: { ideal: 1920 }, height: { ideal: 1080 } },
      audio: false,
    });
    state.stream = stream;
    state.cameraActive = true;
    render();
  } catch (err) {
    showToast('Camera access denied or unavailable', 'error');
    console.error('Camera error:', err);
  }
}

function attachVideoStream(stream) {
  const video = $('#camera-video');
  if (video && stream) {
    video.srcObject = stream;
  }
}

function stopCamera() {
  if (state.stream) {
    state.stream.getTracks().forEach(t => t.stop());
    state.stream = null;
  }
  state.cameraActive = false;
}

async function capturePhoto() {
  if (!state.stream) return;

  const video = $('#camera-video');
  if (!video) return;

  // Flash effect
  const flash = $('#capture-flash');
  if (flash) {
    flash.classList.add('active');
    setTimeout(() => flash.classList.remove('active'), 150);
  }

  // Capture frame to canvas
  const canvas = document.createElement('canvas');
  canvas.width = video.videoWidth;
  canvas.height = video.videoHeight;
  const ctx = canvas.getContext('2d');
  ctx.drawImage(video, 0, 0);

  canvas.toBlob((blob) => {
    state.capturedBlob = blob;
    stopCamera();
    render();
  }, 'image/jpeg', 0.9);
}

// ── Upload ─────────────────────────────────────────────
async function uploadPhoto() {
  if (!state.capturedBlob || state.isUploading) return;

  state.isUploading = true;
  render();

  try {
    const formData = new FormData();
    formData.append('file', state.capturedBlob, `camera_capture_${Date.now()}.jpg`);

    const response = await fetch(`${state.serverUrl}/api/datasets/${state.datasetId}/images`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${state.authToken}`,
      },
      body: formData,
    });

    if (response.ok) {
      const result = await response.json();
      if (result.ok) {
        showToast(`Photo sent! Image ID: ${result.data.image_id}`, 'success');
        // Clear the captured photo
        state.capturedBlob = null;
      } else {
        showToast(`Upload failed: ${result.error}`, 'error');
      }
    } else {
      const body = await response.text();
      showToast(`Upload failed: HTTP ${response.status}`, 'error');
      console.error('Upload response:', body);
    }
  } catch (err) {
    showToast(`Upload error: ${err.message}`, 'error');
    console.error('Upload error:', err);
  } finally {
    state.isUploading = false;
    render();
  }
}

// ── Settings ───────────────────────────────────────────
function openSettings() {
  $('#server-url').value = state.serverUrl;
  $('#dataset-id').value = state.datasetId;
  $('#auth-token').value = state.authToken;
  $('#settings-modal').classList.remove('hidden');
}

function closeSettings() {
  $('#settings-modal').classList.add('hidden');
}

function saveSettings() {
  state.serverUrl = $('#server-url').value;
  state.datasetId = $('#dataset-id').value;
  state.authToken = $('#auth-token').value;

  localStorage.setItem('wave_server_url', state.serverUrl);
  localStorage.setItem('wave_dataset_id', state.datasetId);
  localStorage.setItem('wave_auth_token', state.authToken);

  closeSettings();
  showToast('Settings saved', 'success');
}

// ── Toast ──────────────────────────────────────────────
function showToast(message, type) {
  let toast = $('#toast');
  if (!toast) {
    toast = ce('div', { id: 'toast', class: 'toast' });
    document.body.appendChild(toast);
  }
  toast.textContent = message;
  toast.className = `toast ${type} show`;
  clearTimeout(toast._timeout);
  toast._timeout = setTimeout(() => {
    toast.classList.remove('show');
  }, 2500);
}

// ── Helpers ────────────────────────────────────────────
function ce(tag, attrs = {}, ...children) {
  const el = document.createElement(tag);
  for (const [key, val] of Object.entries(attrs)) {
    if (key.startsWith('on')) {
      el.addEventListener(key.slice(2).toLowerCase(), val);
    } else if (key === 'class') {
      el.className = val;
    } else if (key === 'style') {
      Object.assign(el.style, val);
    } else if (val !== undefined && val !== null && val !== false) {
      el.setAttribute(key, val);
    }
  }
  for (const child of children) {
    if (typeof child === 'string') el.appendChild(document.createTextNode(child));
    else if (child) el.appendChild(child);
  }
  return el;
}

// ── Init ───────────────────────────────────────────────
function init() {
  // Settings modal events
  $('#modal-backdrop').addEventListener('click', closeSettings);
  $('#btn-settings-close').addEventListener('click', closeSettings);
  $('#btn-save').addEventListener('click', saveSettings);

  // Clean up camera on page hide
  document.addEventListener('visibilitychange', () => {
    if (document.hidden && state.cameraActive) {
      stopCamera();
      render();
    }
  });

  render();
}

document.addEventListener('DOMContentLoaded', init);
