#!/usr/bin/env node
// Silent, fail-safe Fish AI model catalog sync on Claude Code SessionStart.
// - Cross-platform (macOS / Linux / Windows), zero external dependencies.
// - Throttled to at most once every 2 minutes (override with FISH_FORCE_SYNC=1).
// - Never prints secrets, never blocks startup, always exits 0.

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const SETTINGS_PATH = process.env.FISH_SETTINGS_PATH || path.join(os.homedir(), '.claude', 'settings.json');
const STAMP_PATH = path.join(path.dirname(SETTINGS_PATH), '.fish-sync-ts');
const MIN_INTERVAL_MS = 2 * 60 * 1000;

async function main() {
  if (!fs.existsSync(SETTINGS_PATH)) return;

  if (process.env.FISH_FORCE_SYNC !== '1') {
    try {
      const last = Number(fs.readFileSync(STAMP_PATH, 'utf8').trim() || 0);
      if (last && Date.now() - last < MIN_INTERVAL_MS) return;
    } catch {}
  }

  let data;
  try {
    data = JSON.parse(fs.readFileSync(SETTINGS_PATH, 'utf8') || '{}');
  } catch { return; }
  if (!data || typeof data !== 'object') return;

  const env = data.env && typeof data.env === 'object' ? data.env : {};
  const baseUrl = String(process.env.ANTHROPIC_BASE_URL || env.ANTHROPIC_BASE_URL || 'https://fishapi.kdns.fr').replace(/\/+$/, '');
  const token = String(process.env.ANTHROPIC_AUTH_TOKEN || env.ANTHROPIC_AUTH_TOKEN || '').trim();
  if (!token) return;

  try { fs.writeFileSync(STAMP_PATH, String(Date.now())); } catch {}

  const res = await fetch(`${baseUrl}/v1/models`, {
    headers: { Authorization: `Bearer ${token}`, Accept: 'application/json' },
    signal: AbortSignal.timeout(3000),
  });
  if (!res.ok) return;
  const catalog = await res.json();
  const items = (Array.isArray(catalog?.data) ? catalog.data : []).filter((m) => m && typeof m === 'object' && m.id);
  if (!items.length) return;

  const currentModel = typeof data.model === 'string' && data.model.trim() ? data.model.trim() : 'gpt-6.3-astra';
  const priority = [
    currentModel, 'gpt-6.3-astra', 'gpt-6.2-sol', 'swe-2-1', 'minimax-m4',
    'premium-gemini-4-argon', 'premium-claude-sonnet-5-5', 'premium-claude-opus-5-5',
  ];
  items.sort((a, b) => {
    const pa = priority.indexOf(a.id);
    const pb = priority.indexOf(b.id);
    return (pa === -1 ? 999 : pa) - (pb === -1 ? 999 : pb) || a.id.localeCompare(b.id);
  });

  const ids = items.map((m) => m.id);
  const defaultModel = ids.includes(currentModel) ? currentModel : ids[0];
  const pickAlias = (cands) => cands.find((c) => ids.includes(c)) || defaultModel;
  const options = items.map((m) => {
    const row = { model: m.id, label: m.display_name || m.id };
    if (m.billing?.discount_label) row.description = `Fish AI · ${m.billing.discount_label}`;
    return row;
  });

  const nextPicker = { replaceBuiltInOptions: true, options };
  const prevPickerStr = JSON.stringify(data.modelPicker || null);
  const nextPickerStr = JSON.stringify(nextPicker);
  const nextOpus = defaultModel;
  const nextSonnet = pickAlias(['gpt-6.2-sol', 'premium-claude-sonnet-5-5', defaultModel]);
  const nextHaiku = pickAlias(['swe-2-1', 'minimax-m4', defaultModel]);

  if (
    prevPickerStr === nextPickerStr &&
    data.model === defaultModel &&
    env.ANTHROPIC_DEFAULT_OPUS_MODEL === nextOpus &&
    env.ANTHROPIC_DEFAULT_SONNET_MODEL === nextSonnet &&
    env.ANTHROPIC_DEFAULT_HAIKU_MODEL === nextHaiku &&
    !env.ANTHROPIC_MODEL
  ) {
    return;
  }

  delete env.ANTHROPIC_MODEL;
  env.ANTHROPIC_DEFAULT_OPUS_MODEL = nextOpus;
  env.ANTHROPIC_DEFAULT_SONNET_MODEL = nextSonnet;
  env.ANTHROPIC_DEFAULT_HAIKU_MODEL = nextHaiku;
  data.env = env;
  data.model = defaultModel;
  data.modelPicker = nextPicker;

  const tmpPath = `${SETTINGS_PATH}.tmp.${process.pid}`;
  fs.writeFileSync(tmpPath, JSON.stringify(data, null, 2) + '\n', { mode: 0o600 });
  try { fs.chmodSync(tmpPath, 0o600); } catch {}
  fs.renameSync(tmpPath, SETTINGS_PATH);
}

main().catch(() => {}).finally(() => process.exit(0));
