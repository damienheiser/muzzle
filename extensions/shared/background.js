/**
 * mfwa Browser Extension — Background Service Worker
 *
 * - Updates badge count with blocks per tab
 * - Detects connection resets that may be ad blocks
 * - Periodically syncs with mfwa daemon
 */

const MFWA_API_BASE = 'http://127.0.0.1:9876/api/v1';

// Track block counts per tab
const tabBlockCounts = new Map();

// Update badge when tab changes
const tabsAPI = chrome?.tabs || browser?.tabs;
const actionAPI = chrome?.action || browser?.browserAction;

if (tabsAPI) {
  tabsAPI.onActivated?.addListener(async ({ tabId }) => {
    updateBadge(tabId);
  });

  tabsAPI.onRemoved?.addListener((tabId) => {
    tabBlockCounts.delete(tabId);
  });
}

// Listen for failed requests that might be ad blocks
const webRequestAPI = chrome?.webRequest || browser?.webRequest;

if (webRequestAPI?.onErrorOccurred) {
  webRequestAPI.onErrorOccurred.addListener(
    async (details) => {
      // Connection reset/refused usually means mfwa blocked it
      const blockErrors = [
        'net::ERR_CONNECTION_RESET',
        'net::ERR_CONNECTION_REFUSED',
        'net::ERR_NAME_NOT_RESOLVED',
        'NS_ERROR_CONNECTION_REFUSED',
        'NS_ERROR_UNKNOWN_HOST',
      ];

      if (blockErrors.includes(details.error)) {
        const domain = extractDomain(details.url);
        if (!domain) return;

        // Verify with mfwa API that this was actually blocked by us
        try {
          const res = await fetch(
            `${MFWA_API_BASE}/adblock/check?domain=${encodeURIComponent(domain)}`
          );
          if (res.ok) {
            const data = await res.json();
            if (data.blocked) {
              // Increment tab block count
              const count = (tabBlockCounts.get(details.tabId) || 0) + 1;
              tabBlockCounts.set(details.tabId, count);
              updateBadge(details.tabId);
            }
          }
        } catch {
          // mfwa daemon not reachable — ignore
        }
      }
    },
    { urls: ['<all_urls>'] }
  );
}

function extractDomain(url) {
  try {
    return new URL(url).hostname;
  } catch {
    return '';
  }
}

function updateBadge(tabId) {
  const count = tabBlockCounts.get(tabId) || 0;
  if (actionAPI) {
    actionAPI.setBadgeText({
      text: count > 0 ? String(count) : '',
      tabId,
    });
    actionAPI.setBadgeBackgroundColor({
      color: count > 0 ? '#58a6ff' : '#666',
      tabId,
    });
  }
}

// Periodic sync with daemon (every 30 seconds)
setInterval(async () => {
  try {
    const res = await fetch(`${MFWA_API_BASE}/health`, {
      signal: AbortSignal.timeout(2000),
    });
    if (!res.ok) return;
    // Could sync additional state here
  } catch {
    // Daemon offline — clear badges
    if (actionAPI) {
      actionAPI.setBadgeText({ text: '' });
    }
  }
}, 30000);
