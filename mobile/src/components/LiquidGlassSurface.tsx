import React from 'react';
import { Platform, StyleSheet, View, type StyleProp, type ViewProps, type ViewStyle } from 'react-native';
import { BlurView } from 'expo-blur';

// Caricamento protetto: se il runtime non include il modulo nativo, si usa il fallback BlurView.
type GlassModule = typeof import('expo-glass-effect');
let glassModule: GlassModule | null = null;
try {
  // eslint-disable-next-line @typescript-eslint/no-require-imports
  glassModule = require('expo-glass-effect') as GlassModule;
} catch {
  glassModule = null;
}

export function liquidGlassAvailable(): boolean {
  if (Platform.OS !== 'ios' || !glassModule) return false;
  try {
    const apiOk = typeof glassModule.isGlassEffectAPIAvailable === 'function' ? glassModule.isGlassEffectAPIAvailable() : true;
    return apiOk && glassModule.isLiquidGlassAvailable();
  } catch {
    return false;
  }
}

export interface LiquidGlassSurfaceProps extends ViewProps {
  children?: React.ReactNode;
  style?: StyleProp<ViewStyle>;
  /** Raggio degli angoli (default 24). */
  radius?: number;
  /** 'regular' (più presente) o 'clear' (più trasparente). */
  glassStyle?: 'regular' | 'clear';
  /** Rende il vetro interattivo (feedback al tocco) su Liquid Glass. */
  interactive?: boolean;
  /** Colore di tinta opzionale. */
  tintColor?: string;
  /** Intensità del blur di fallback. */
  intensity?: number;
}

/**
 * Superficie Liquid Glass nativa Apple (iOS 26+) con fallback expo-blur
 * (materiale scuro ultra sottile + bordo traslucido) su versioni precedenti.
 */
export function LiquidGlassSurface({
  children,
  style,
  radius = 24,
  glassStyle = 'regular',
  interactive = false,
  tintColor,
  intensity = 40,
  ...rest
}: LiquidGlassSurfaceProps) {
  const useNative = liquidGlassAvailable() && glassModule?.GlassView;

  if (useNative && glassModule) {
    const GlassView = glassModule.GlassView;
    return (
      <GlassView
        {...rest}
        glassEffectStyle={glassStyle}
        isInteractive={interactive}
        tintColor={tintColor}
        colorScheme="dark"
        style={[{ borderRadius: radius, overflow: 'hidden' }, style]}
      >
        {children}
      </GlassView>
    );
  }

  return (
    <View
      {...rest}
      style={[
        styles.fallback,
        { borderRadius: radius },
        tintColor ? { borderColor: tintColor } : null,
        style,
      ]}
    >
      <BlurView intensity={intensity} tint="systemUltraThinMaterialDark" style={StyleSheet.absoluteFill} />
      <View pointerEvents="none" style={[StyleSheet.absoluteFill, styles.fallbackTint, tintColor ? { backgroundColor: tintColor, opacity: 0.18 } : null]} />
      {children}
    </View>
  );
}

const styles = StyleSheet.create({
  fallback: {
    overflow: 'hidden',
    borderWidth: StyleSheet.hairlineWidth * 2,
    borderColor: 'rgba(255,255,255,0.14)',
    backgroundColor: 'rgba(28,28,30,0.55)',
  },
  fallbackTint: {
    backgroundColor: 'rgba(14,14,16,0.25)',
  },
});
