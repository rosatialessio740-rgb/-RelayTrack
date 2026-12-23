import type { Language } from '../i18n';

export function formatDate(value: string | null | undefined, lang: Language, withTime = false): string {
  if (!value) return '';
  const d = new Date(value);
  if (Number.isNaN(d.getTime())) return '';
  const locale = lang === 'en' ? 'en-GB' : 'it-IT';
  const date = d.toLocaleDateString(locale, { day: 'numeric', month: 'short', year: 'numeric' });
  if (!withTime) return date;
  return `${date} · ${d.toLocaleTimeString(locale, { hour: '2-digit', minute: '2-digit' })}`;
}

export function initials(name: string | null | undefined, email?: string | null): string {
  const base = (name ?? '').trim() || (email ?? '').split('@')[0] || '';
  const parts = base.split(/\s+/).filter(Boolean);
  if (!parts.length) return '?';
  return (parts[0][0] + (parts[1]?.[0] ?? '')).toUpperCase();
}

export function firstName(name: string | null | undefined, email?: string | null): string {
  const base = (name ?? '').trim();
  if (base) return base.split(/\s+/)[0];
  return (email ?? '').split('@')[0] || '';
}
