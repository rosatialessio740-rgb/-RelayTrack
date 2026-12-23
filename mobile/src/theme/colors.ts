// Palette derivata dall'immagine di riferimento: nero profondo, antracite, arancione acceso.
export const colors = {
  background: '#0E0E10',
  backgroundElevated: '#141416',
  card: '#1C1C1E',
  cardAlt: '#242428',
  cardSoft: '#2A2A2E',
  border: '#2E2E33',
  orange: '#FF6B2C',
  orangeLight: '#FF8547',
  orangeSoft: 'rgba(255, 107, 44, 0.16)',
  orangeGlow: 'rgba(255, 107, 44, 0.45)',
  white: '#FFFFFF',
  text: '#F5F5F7',
  textMuted: '#8E8E93',
  textDim: '#636368',
  success: '#34C759',
  warning: '#FFB020',
  danger: '#FF453A',
  black: '#000000',
} as const;

export const gradients = {
  hero: ['#FF7A3D', '#FF6B2C', '#F25A1C'] as const,
  orange: ['#FF8547', '#FF6B2C'] as const,
};
