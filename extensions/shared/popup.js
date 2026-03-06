/**
 * mfwa Browser Extension — Popup Script
 * Renders the extension popup UI with block stats and controls.
 */

const app = document.getElementById('app');

async function init() {
  const available = await MfwaAPI.isAvailable();
  if (!available) {
    renderOffline();
    return;
  }

  const [status, tabs] = await Promise.all([
    MfwaAPI.getStatus(),
    chrome.tabs ? chrome.tabs.query({ active: true, currentWindow: true })
      : browser.tabs.query({ active: true, currentWindow: true }),
  ]);

  const currentUrl = tabs[0]?.url || '';
  const currentDomain = extractDomain(currentUrl);

  let pageBlocks = { blocks: [] };
  if (currentDomain) {
    try {
      pageBlocks = await MfwaAPI.getBlocksForPage(currentUrl);
    } catch { /* no blocks data */ }
  }

  render(status, currentDomain, pageBlocks);
}

function extractDomain(url) {
  try {
    return new URL(url).hostname;
  } catch {
    return '';
  }
}

function formatNumber(n) {
  if (n >= 1000000) return (n / 1000000).toFixed(1) + 'M';
  if (n >= 1000) return (n / 1000).toFixed(1) + 'K';
  return String(n);
}

function formatBytes(bytes) {
  if (bytes < 1024) return bytes + ' B';
  if (bytes < 1048576) return (bytes / 1024).toFixed(1) + ' KB';
  return (bytes / 1048576).toFixed(1) + ' MB';
}

function categoryClass(cat) {
  const map = { advertising: 'bc-ad', tracking: 'bc-track', malware: 'bc-malware' };
  return map[cat?.toLowerCase()] || 'bc-ad';
}

function render(status, currentDomain, pageBlocks) {
  const blocks = pageBlocks.blocks || [];
  const pageCount = blocks.length;

  app.innerHTML = `
    <div class="header">
      <div class="header-left">
        <div class="logo">&#x1F6E1;</div>
        <h1>mfwa</h1>
      </div>
      <div class="toggle-wrap">
        <input type="checkbox" id="main-toggle" ${status.enabled ? 'checked' : ''}>
        <label class="toggle-track" for="main-toggle"></label>
        <div class="toggle-thumb"></div>
      </div>
    </div>

    <div class="stats">
      <div class="stat">
        <div class="stat-value">${pageCount}</div>
        <div class="stat-label">This Page</div>
      </div>
      <div class="stat">
        <div class="stat-value">${formatNumber(status.blocked_today || 0)}</div>
        <div class="stat-label">Today</div>
      </div>
      <div class="stat">
        <div class="stat-value">${formatBytes(status.bytes_saved_today || 0)}</div>
        <div class="stat-label">Saved</div>
      </div>
    </div>

    ${currentDomain ? `
    <div class="section">
      <div class="site-control">
        <div class="site-info">
          <div class="site-domain">${currentDomain}</div>
          <div class="site-status">${pageCount} blocked resources</div>
        </div>
        <div class="block-actions">
          <button class="mini-btn" id="pause-5m" title="Allow ads for 5 minutes">5m</button>
          <button class="mini-btn" id="pause-1h" title="Allow ads for 1 hour">1h</button>
          <button class="mini-btn" id="pause-perm" title="Always allow ads on this site">&#x2713;</button>
        </div>
      </div>
    </div>` : ''}

    ${blocks.length > 0 ? `
    <div class="section">
      <div class="section-title">Blocked on this page</div>
      <ul class="block-list">
        ${blocks.slice(0, 8).map(b => `
          <li class="block-item">
            <span class="block-domain" title="${b.domain}">${b.domain}</span>
            <div style="display:flex;align-items:center;gap:6px;">
              <span class="block-category ${categoryClass(b.category)}">${b.category}</span>
              <button class="mini-btn unblock-btn" data-domain="${b.domain}">Allow</button>
            </div>
          </li>
        `).join('')}
        ${blocks.length > 8 ? `
          <li class="block-item" style="justify-content:center;color:var(--muted);">
            +${blocks.length - 8} more blocked
          </li>
        ` : ''}
      </ul>
    </div>` : ''}

    <div class="footer">
      <a href="http://127.0.0.1:9876/dashboard" target="_blank">Open mfwa Dashboard</a>
    </div>
  `;

  // Event listeners
  const toggle = document.getElementById('main-toggle');
  if (toggle) {
    toggle.addEventListener('change', async () => {
      // Toggle blocking on/off via API
      await fetch(`${MFWA_API_BASE}/adblock/toggle`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ enabled: toggle.checked }),
      });
    });
  }

  // Site pause buttons
  const pauseButtons = [
    { id: 'pause-5m', duration: '5m' },
    { id: 'pause-1h', duration: '1h' },
    { id: 'pause-perm', duration: 'permanent' },
  ];
  for (const { id, duration } of pauseButtons) {
    const btn = document.getElementById(id);
    if (btn) {
      btn.addEventListener('click', async () => {
        await MfwaAPI.pauseForSite(currentDomain, true, duration);
        reloadTab();
      });
    }
  }

  // Individual unblock buttons
  document.querySelectorAll('.unblock-btn').forEach(btn => {
    btn.addEventListener('click', async () => {
      const domain = btn.dataset.domain;
      await MfwaAPI.addOverride(domain, 'allow', '1h');
      btn.textContent = 'Allowed';
      btn.disabled = true;
      btn.style.color = 'var(--green)';
      btn.style.borderColor = 'var(--green)';
    });
  });
}

function renderOffline() {
  app.innerHTML = `
    <div class="header">
      <div class="header-left">
        <div class="logo">&#x1F6E1;</div>
        <h1>mfwa</h1>
      </div>
    </div>
    <div class="offline">
      <div class="offline-icon">&#x26A0;</div>
      <p>mfwa daemon is not running.</p>
      <p style="margin-top:8px;font-size:12px;">
        Start the mfwa app to enable ad blocking and firewall management.
      </p>
    </div>
  `;
}

async function reloadTab() {
  const tabs = chrome?.tabs
    ? await chrome.tabs.query({ active: true, currentWindow: true })
    : await browser.tabs.query({ active: true, currentWindow: true });
  if (tabs[0]?.id) {
    (chrome?.tabs || browser.tabs).reload(tabs[0].id);
  }
  window.close();
}

// Initialize
init().catch(console.error);
