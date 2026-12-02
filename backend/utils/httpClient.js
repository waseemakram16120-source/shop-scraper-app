// Shared HTTP helpers for the Shop Scraper backend (Step 3).
// Built-in Node only: global fetch, no npm dependencies.
// - loadEnv(): tiny .env loader (no dotenv).
// - cache: in-memory TTL cache (default 5 min).
// - checkRateLimit(ip): 60 requests / minute per IP.
// - fetchWithRetry(): timeout + exponential back-off on 429 / 5xx.
// - stripHtml(): description cleanup.
// No marketplace API key is ever read here except through process.env.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export function loadEnv() {
  const __dirname = path.dirname(fileURLToPath(import.meta.url));
  const envPath = path.join(__dirname, '..', '.env');
  if (!fs.existsSync(envPath)) return;
  for (const line of fs.readFileSync(envPath, 'utf8').split('\n')) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eq = trimmed.indexOf('=');
    if (eq === -1) continue;
    const key = trimmed.slice(0, eq).trim();
    const value = trimmed.slice(eq + 1).trim();
    if (!(key in process.env)) process.env[key] = value;
  }
}

const cacheStore = new Map(); // key -> { expiresAt, value }

export const cache = {
  get(key) {
    const hit = cacheStore.get(key);
    if (!hit || hit.expiresAt <= Date.now()) {
      if (hit) cacheStore.delete(key);
      return null;
    }
    return hit.value;
  },
  set(key, value, ttlMs = 5 * 60 * 1000) {
    cacheStore.set(key, { expiresAt: Date.now() + ttlMs, value });
  },
  clear() {
    cacheStore.clear();
  },
};

const rateLimits = new Map(); // ip -> { windowStart, count }

export function checkRateLimit(ip, limitPerMinute = 60) {
  const now = Date.now();
  const entry = rateLimits.get(ip);
  if (!entry || now - entry.windowStart >= 60_000) {
    rateLimits.set(ip, { windowStart: now, count: 1 });
    return { allowed: true };
  }
  entry.count += 1;
  return { allowed: entry.count <= limitPerMinute };
}

export function stripHtml(s) {
  return String(s || '')
    .replace(/<[^>]+>/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/** fetch with timeout; retries 429 / 5xx with back-off. Returns the Response. */
export async function fetchWithRetry(url, options = {}, { retries = 2, timeoutMs = 10000 } = {}) {
  let lastError;
  for (let attempt = 0; attempt <= retries; attempt++) {
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), timeoutMs);
    try {
      const res = await fetch(url, { ...options, signal: ctrl.signal });
      if (res.ok || (res.status < 429 && res.status < 500)) return res;
      lastError = new Error(`HTTP ${res.status} from ${new URL(url).host}`);
      if (attempt < retries) await sleep(500 * (attempt + 1));
    } catch (err) {
      lastError = err;
      if (attempt < retries) await sleep(500 * (attempt + 1));
    } finally {
      clearTimeout(timer);
    }
  }
  throw lastError || new Error('Upstream request failed');
}

/** fetch + JSON parse; throws on non-2xx with the upstream body (truncated). */
export async function fetchJson(url, options = {}, retryOpts) {
  const res = await fetchWithRetry(url, options, retryOpts);
  if (!res.ok) {
    let body = '';
    try {
      body = (await res.text()).slice(0, 300);
    } catch (_) {}
    throw new Error(`HTTP ${res.status} from ${new URL(url).host}${body ? `: ${body}` : ''}`);
  }
  return res.json();
}

export function isConfigured(value) {
  return typeof value === 'string' && value.trim().length > 0;
}
