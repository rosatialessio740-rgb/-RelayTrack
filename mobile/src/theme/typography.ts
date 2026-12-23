import { Platform, type TextStyle } from 'react-native';

// Su iOS il font di sistema è SF Pro, come nel riferimento.
const family = Platform.select({ ios: undefined, default: undefined });

export const typography = {
  largeTitle: { fontSize: 30, fontWeight: '700', letterSpacing: 0.2, fontFamily: family } as TextStyle,
  title: { fontSize: 24, fontWeight: '700', fontFamily: family } as TextStyle,
  heading: { fontSize: 19, fontWeight: '600', fontFamily: family } as TextStyle,
  body: { fontSize: 15, fontWeight: '500', fontFamily: family } as TextStyle,
  bodyRegular: { fontSize: 15, fontWeight: '400', fontFamily: family } as TextStyle,
  caption: { fontSize: 13, fontWeight: '400', fontFamily: family } as TextStyle,
  small: { fontSize: 11, fontWeight: '500', fontFamily: family } as TextStyle,
} as const;
