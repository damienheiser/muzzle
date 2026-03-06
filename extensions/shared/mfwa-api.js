/**
 * mfwa Browser Extension — Shared API Client
 *
 * Communicates with the local mfwa daemon REST API.
 * Used by Chrome, Firefox, and Safari extensions.
 */

const MFWA_API_BASE = 'http://127.0.0.1:9876/api/v1';

const MfwaAPI = {
  /**
   * Get current ad blocker status and stats.
   * @returns {{ enabled, blocked_today, blocked_total, bytes_saved_today, lists_enabled }}
   */
  async getStatus() {
    const res = await fetch(`${MFWA_API_BASE}/adblock/status`);
    if (!res.ok) throw new Error(`mfwa API error: ${res.status}`);
    return res.json();
  },

  /**
   * Get blocks for a specific page URL.
   * @param {string} pageUrl - The page URL to check blocks for
   * @returns {{ blocks: Array<{ domain, list, category, timestamp }> }}
   */
  async getBlocksForPage(pageUrl) {
    const res = await fetch(
      `${MFWA_API_BASE}/adblock/blocks?url=${encodeURIComponent(pageUrl)}`
    );
    if (!res.ok) throw new Error(`mfwa API error: ${res.status}`);
    return res.json();
  },

  /**
   * Add an allow/block override for a domain.
   * @param {string} domain
   * @param {'allow'|'block'} action
   * @param {'5m'|'1h'|'session'|'permanent'} duration
   */
  async addOverride(domain, action, duration) {
    const res = await fetch(`${MFWA_API_BASE}/adblock/override`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ domain, action, duration }),
    });
    if (!res.ok) throw new Error(`mfwa API error: ${res.status}`);
    return res.json();
  },

  /**
   * Remove an override by ID.
   * @param {string} overrideId
   */
  async removeOverride(overrideId) {
    const res = await fetch(`${MFWA_API_BASE}/adblock/override/${overrideId}`, {
      method: 'DELETE',
    });
    if (!res.ok) throw new Error(`mfwa API error: ${res.status}`);
    return res.json();
  },

  /**
   * Get all configured blocklists.
   * @returns {{ lists: Array<{ id, name, enabled, entries, category }> }}
   */
  async getLists() {
    const res = await fetch(`${MFWA_API_BASE}/adblock/lists`);
    if (!res.ok) throw new Error(`mfwa API error: ${res.status}`);
    return res.json();
  },

  /**
   * Enable or disable a blocklist.
   * @param {string} listId
   * @param {boolean} enabled
   */
  async toggleList(listId, enabled) {
    const res = await fetch(`${MFWA_API_BASE}/adblock/lists/${listId}/toggle`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ enabled }),
    });
    if (!res.ok) throw new Error(`mfwa API error: ${res.status}`);
    return res.json();
  },

  /**
   * Report a false positive.
   * @param {string} domain
   * @param {string} list - Which list matched
   */
  async reportFalsePositive(domain, list) {
    const res = await fetch(`${MFWA_API_BASE}/adblock/report`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ domain, list, type: 'false_positive' }),
    });
    if (!res.ok) throw new Error(`mfwa API error: ${res.status}`);
    return res.json();
  },

  /**
   * Pause/resume blocking for a specific site.
   * @param {string} domain - Site domain
   * @param {boolean} paused
   * @param {'5m'|'1h'|'session'|'permanent'} duration
   */
  async pauseForSite(domain, paused, duration = 'session') {
    if (paused) {
      return this.addOverride(domain, 'allow', duration);
    } else {
      return this.addOverride(domain, 'block', 'permanent');
    }
  },

  /**
   * Check if the mfwa daemon is running and reachable.
   * @returns {boolean}
   */
  async isAvailable() {
    try {
      const res = await fetch(`${MFWA_API_BASE}/health`, {
        signal: AbortSignal.timeout(2000),
      });
      return res.ok;
    } catch {
      return false;
    }
  },
};

// Export for use in extension scripts
if (typeof module !== 'undefined') {
  module.exports = MfwaAPI;
}
