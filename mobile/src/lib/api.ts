import Constants from 'expo-constants';
import { getApiUrlOverride } from './storage';
import type { Courier, TrackResult } from './types';

export const BACKEND_PORT = 8787;

export class ApiError extends Error {
  code: string;
  status: number;
  constructor(code: string, message: string, status: number) {
    super(message);
    this.code = code;
    this.status = status;
  }
}

/** IP del PC ricavato dall'indirizzo del server Expo (es. "192.168.1.10:8081"). */
export function discoverBackendUrl(): string | null {
  const hostUri =
    Constants.expoConfig?.hostUri ??
    (Constants as unknown as { expoGoConfig?: { debuggerHost?: string } }).expoGoConfig?.debuggerHost ??
    null;
  if (!hostUri) return null;
  const host = hostUri.replace(/^\w+:\/\//, '').split('/')[0].split(':')[0];
  if (!host) return null;
  return `http://${host}:${BACKEND_PORT}`;
}

export async function getBackendUrl(): Promise<string> {
  const override = await getApiUrlOverride();
  if (override) return override;
  const env = process.env.EXPO_PUBLIC_API_URL;
  if (env && /^https?:\/\//.test(env)) return env.replace(/\/+$/, '');
  return discoverBackendUrl() ?? `http://localhost:${BACKEND_PORT}`;
}

async function request<T>(pathname: string, init: { method?: 'GET' | 'POST'; body?: unknown; timeoutMs?: number } = {}): Promise<T> {
  const base = await getBackendUrl();
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), init.timeoutMs ?? 90000);
  let res: Response;
  try {
    res = await fetch(`${base}${pathname}`, {
      method: init.method ?? 'GET',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: init.body !== undefined ? JSON.stringify(init.body) : undefined,
      signal: controller.signal,
    });
  } catch {
    throw new ApiError('backend_unreachable', base, 0);
  } finally {
    clearTimeout(timer);
  }
  const text = await res.text();
  let json: Record<string, unknown> = {};
  try {
    json = text ? (JSON.parse(text) as Record<string, unknown>) : {};
  } catch {
    json = { message: text.slice(0, 200) };
  }
  if (!res.ok) {
    throw new ApiError(String(json.error ?? `http_${res.status}`), String(json.message ?? `HTTP ${res.status}`), res.status);
  }
  return json as T;
}

export interface TrackInput {
  trackingNumber: string;
  courierCode?: string;
  destinationCountryCode?: string;
  destinationPostCode?: string;
}

export function trackShipment(input: TrackInput) {
  return request<TrackResult>('/api/track', { method: 'POST', body: input });
}

export function getTrackerResults(trackerId: string) {
  return request<TrackResult>(`/api/track/${encodeURIComponent(trackerId)}`, { timeoutMs: 45000 });
}

export function listCouriers() {
  return request<{ couriers: Courier[] }>('/api/couriers', { timeoutMs: 30000 });
}

export interface HealthResponse {
  ok: boolean;
  ship24Configured: boolean;
}

export function checkHealth() {
  return request<HealthResponse>('/health', { timeoutMs: 8000 });
}

/**
 * true quando l'app gira come IPA installata (fuori da Expo Go) e non e' stato impostato
 * nessun URL: in quel caso non esiste un server Expo da cui ricavare l'IP del PC,
 * quindi si usa localhost, che sull'iPhone non raggiunge il backend.
 */
export async function needsManualBackendUrl(): Promise<boolean> {
  if (discoverBackendUrl()) return false;
  const override = await getApiUrlOverride();
  if (override) return false;
  const env = process.env.EXPO_PUBLIC_API_URL;
  if (env && /^https?:\/\//.test(env)) return false;
  return true;
}
