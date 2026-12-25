// Shared 15-key pool (Gemini -> Groq -> OpenRouter) for ai-gateway.
// Secret values are never logged or returned.

export type ProviderId = "gemini" | "groq" | "openrouter";

export interface PooledKey {
  name: string;
  value: string;
}

const MAX_NUMBERED_KEYS = 10;
const cooldownUntil = new Map<string, number>();
const cursors = new Map<ProviderId, number>();

const BASE_NAMES: Record<ProviderId, string[]> = {
  gemini: ["GEMINI_API_KEY", "GEMINI_OVERFLOW_API_KEY"],
  groq: ["GROQ_API_KEY"],
  openrouter: ["OPENROUTER_API_KEY"],
};

const NUMBERED_PREFIX: Record<ProviderId, string> = {
  gemini: "GEMINI_API_KEY_",
  groq: "GROQ_API_KEY_",
  openrouter: "OPENROUTER_API_KEY_",
};

export function discoverKeys(provider: ProviderId): PooledKey[] {
  const names = [...BASE_NAMES[provider]];
  for (let i = 1; i <= MAX_NUMBERED_KEYS; i++) names.push(`${NUMBERED_PREFIX[provider]}${i}`);
  const seen = new Set<string>();
  const keys: PooledKey[] = [];
  for (const name of names) {
    const value = (Deno.env.get(name) ?? "").trim();
    if (!value || seen.has(value)) continue;
    seen.add(value);
    keys.push({ name, value });
  }
  return keys;
}

function slot(provider: ProviderId, keyName: string, model: string): string {
  return `${provider}|${keyName}|${model}`;
}

export function isCooled(provider: ProviderId, keyName: string, model: string): boolean {
  const now = Date.now();
  return (cooldownUntil.get(slot(provider, keyName, model)) ?? 0) > now ||
    (cooldownUntil.get(slot(provider, keyName, "*")) ?? 0) > now ||
    (cooldownUntil.get(slot(provider, "*", model)) ?? 0) > now;
}

export function markCooldown(provider: ProviderId, keyName: string, model: string, ms: number): void {
  cooldownUntil.set(slot(provider, keyName, model), Date.now() + ms);
}

function randomStart(length: number): number {
  const buf = new Uint32Array(1);
  crypto.getRandomValues(buf);
  return buf[0] % length;
}

export function rotatedKeys(provider: ProviderId, keys: PooledKey[]): PooledKey[] {
  if (keys.length <= 1) return keys;
  const start = (cursors.get(provider) ?? randomStart(keys.length)) % keys.length;
  cursors.set(provider, start + 1);
  return [...keys.slice(start), ...keys.slice(0, start)];
}

export function hasAnyProvider(): boolean {
  return discoverKeys("gemini").length > 0 ||
    discoverKeys("groq").length > 0 ||
    discoverKeys("openrouter").length > 0;
}

export function poolHealthSnapshot(): Record<ProviderId, { keys: number; cooledSlots: number }> {
  const now = Date.now();
  const cooled: Record<ProviderId, number> = { gemini: 0, groq: 0, openrouter: 0 };
  for (const [k, until] of cooldownUntil) {
    if (until <= now) continue;
    const prov = k.split("|")[0] as ProviderId;
    if (prov in cooled) cooled[prov]++;
  }
  return {
    gemini: { keys: discoverKeys("gemini").length, cooledSlots: cooled.gemini },
    groq: { keys: discoverKeys("groq").length, cooledSlots: cooled.groq },
    openrouter: { keys: discoverKeys("openrouter").length, cooledSlots: cooled.openrouter },
  };
}
