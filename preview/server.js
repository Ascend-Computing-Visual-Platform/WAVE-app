#!/usr/bin/env node
// WAVE Camera - Dev Preview Server
// Lightweight hot-reload dev server for the preview UI

const http = require('http');
const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

const PORT = process.env.PORT || 3333;
const ROOT = __dirname;

const MIME = {
  '.html': 'text/html',
  '.css': 'text/css',
  '.js': 'application/javascript',
  '.json': 'application/json',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.svg': 'image/svg+xml',
};

function serveFile(res, filePath) {
  const ext = path.extname(filePath);
  const contentType = MIME[ext] || 'application/octet-stream';

  try {
    const content = fs.readFileSync(filePath);
    res.writeHead(200, { 'Content-Type': contentType, 'Cache-Control': 'no-cache' });
    res.end(content);
  } catch {
    res.writeHead(404);
    res.end('Not found');
  }
}

const server = http.createServer((req, res) => {
  let urlPath = req.url.split('?')[0];
  if (urlPath === '/') urlPath = '/index.html';

  const filePath = path.join(ROOT, urlPath);

  // Security: prevent directory traversal
  if (!filePath.startsWith(ROOT)) {
    res.writeHead(403);
    return res.end('Forbidden');
  }

  serveFile(res, filePath);
});

// Auto-kill existing process on the same port
server.on('error', (err) => {
  if (err.code === 'EADDRINUSE') {
    console.log(`  Port ${PORT} in use — killing stale process...`);
    try { execSync(`fuser -k ${PORT}/tcp`, { stdio: 'ignore' }); } catch {}
    server.listen(PORT, () => {
      console.log(`  Restarted on http://localhost:${PORT}\n`);
      console.log(`  Press Ctrl+C to stop\n`);
    });
  } else {
    throw err;
  }
});

server.listen(PORT, () => {
  console.log(`\n  WAVE Camera Dev Preview`);
  console.log(`  http://localhost:${PORT}\n`);
  console.log(`  Press Ctrl+C to stop\n`);
});

// File watcher for hot reload notification
let watcher = null;
try {
  watcher = fs.watch(ROOT, { recursive: true }, (eventType, filename) => {
    if (filename && /\.(html|css|js)$/.test(filename)) {
      console.log(`  [reload] ${filename} changed`);
    }
  });
} catch {
  console.log('  (file watching unavailable, refresh manually)');
}

process.on('SIGINT', () => {
  if (watcher) watcher.close();
  server.close();
  console.log('\n  Server stopped.');
  process.exit(0);
});

process.on('SIGTERM', () => {
  if (watcher) watcher.close();
  server.close();
  process.exit(0);
});
