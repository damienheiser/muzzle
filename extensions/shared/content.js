/**
 * mfwa Browser Extension — Content Script
 *
 * Injected into web pages to:
 * - Detect blocked resources and show inline indicators
 * - Add right-click "Unblock with mfwa" context menu
 * - Show a subtle top banner when blocks occur on the page
 */

const MFWA_API_BASE = 'http://127.0.0.1:9876/api/v1';

let pageBlockCount = 0;
let bannerShown = false;

// Observe failed resource loads (images, scripts, iframes)
const observer = new MutationObserver((mutations) => {
  for (const mutation of mutations) {
    for (const node of mutation.addedNodes) {
      if (node.nodeType === 1) {
        observeResourceErrors(node);
      }
    }
  }
});

observer.observe(document.documentElement, {
  childList: true,
  subtree: true,
});

function observeResourceErrors(element) {
  const resourceTags = ['IMG', 'SCRIPT', 'IFRAME', 'LINK'];
  if (resourceTags.includes(element.tagName)) {
    element.addEventListener('error', () => handleResourceError(element), { once: true });
  }
  // Also check children
  element.querySelectorAll?.('img, script, iframe, link')?.forEach(el => {
    el.addEventListener('error', () => handleResourceError(el), { once: true });
  });
}

async function handleResourceError(element) {
  const src = element.src || element.href;
  if (!src) return;

  let domain;
  try {
    domain = new URL(src).hostname;
  } catch {
    return;
  }

  // Check with mfwa if this domain is blocked
  try {
    const res = await fetch(
      `${MFWA_API_BASE}/adblock/check?domain=${encodeURIComponent(domain)}`,
      { signal: AbortSignal.timeout(1000) }
    );
    if (!res.ok) return;

    const data = await res.json();
    if (data.blocked) {
      pageBlockCount++;
      markBlocked(element, domain, data.list, data.category);

      if (!bannerShown && pageBlockCount >= 1) {
        showBanner();
      } else {
        updateBannerCount();
      }
    }
  } catch {
    // mfwa not reachable — do nothing
  }
}

function markBlocked(element, domain, list, category) {
  // Add a subtle visual indicator to blocked elements
  if (element.tagName === 'IMG' || element.tagName === 'IFRAME') {
    element.style.opacity = '0.1';
    element.style.border = '1px dashed rgba(88, 166, 255, 0.3)';
    element.title = `Blocked by mfwa: ${domain} (${list})`;
    element.dataset.mfwaBlocked = domain;
  }
}

function showBanner() {
  if (bannerShown) return;
  bannerShown = true;

  const banner = document.createElement('div');
  banner.id = 'mfwa-block-banner';
  banner.innerHTML = `
    <span id="mfwa-banner-text">
      <strong>mfwa</strong> blocked <span id="mfwa-count">${pageBlockCount}</span>
      resource${pageBlockCount > 1 ? 's' : ''} on this page
    </span>
    <span id="mfwa-banner-actions">
      <button id="mfwa-review-btn">Review</button>
      <button id="mfwa-dismiss-btn">Dismiss</button>
    </span>
  `;

  const style = document.createElement('style');
  style.textContent = `
    #mfwa-block-banner {
      position: fixed;
      bottom: 16px;
      right: 16px;
      background: rgba(22, 27, 34, 0.95);
      color: #e6edf3;
      padding: 10px 16px;
      border-radius: 10px;
      font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif;
      font-size: 13px;
      display: flex;
      align-items: center;
      gap: 12px;
      z-index: 2147483647;
      backdrop-filter: blur(10px);
      border: 1px solid rgba(88, 166, 255, 0.3);
      box-shadow: 0 4px 16px rgba(0, 0, 0, 0.3);
      animation: mfwa-slide-in 0.3s ease;
      max-width: 400px;
    }
    @keyframes mfwa-slide-in {
      from { transform: translateY(20px); opacity: 0; }
      to { transform: translateY(0); opacity: 1; }
    }
    @media (prefers-color-scheme: light) {
      #mfwa-block-banner {
        background: rgba(255, 255, 255, 0.95);
        color: #1f2328;
        border-color: rgba(9, 105, 218, 0.3);
      }
    }
    #mfwa-block-banner button {
      padding: 4px 10px;
      border-radius: 6px;
      border: 1px solid rgba(88, 166, 255, 0.4);
      background: transparent;
      color: #58a6ff;
      font-size: 12px;
      cursor: pointer;
      font-family: inherit;
      transition: all 0.15s;
    }
    #mfwa-block-banner button:hover {
      background: rgba(88, 166, 255, 0.15);
    }
    #mfwa-banner-actions {
      display: flex;
      gap: 6px;
      flex-shrink: 0;
    }
  `;

  document.head.appendChild(style);
  document.body.appendChild(banner);

  document.getElementById('mfwa-dismiss-btn')?.addEventListener('click', () => {
    banner.remove();
  });

  document.getElementById('mfwa-review-btn')?.addEventListener('click', () => {
    // Send message to extension popup to open review
    const runtime = chrome?.runtime || browser?.runtime;
    if (runtime) {
      runtime.sendMessage({ type: 'open_popup' });
    }
  });

  // Auto-dismiss after 8 seconds
  setTimeout(() => {
    if (banner.parentNode) {
      banner.style.animation = 'mfwa-slide-in 0.3s ease reverse';
      setTimeout(() => banner.remove(), 300);
    }
  }, 8000);
}

function updateBannerCount() {
  const el = document.getElementById('mfwa-count');
  if (el) {
    el.textContent = pageBlockCount;
  }
  const text = document.getElementById('mfwa-banner-text');
  if (text) {
    text.innerHTML = `
      <strong>mfwa</strong> blocked <span id="mfwa-count">${pageBlockCount}</span>
      resource${pageBlockCount > 1 ? 's' : ''} on this page
    `;
  }
}

// Observe initial resource errors
document.querySelectorAll('img, script, iframe, link').forEach(el => {
  observeResourceErrors(el);
});
