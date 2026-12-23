import React from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useTranslation } from 'react-i18next';
import { LiquidGlassSurface } from './LiquidGlassSurface';
import { useApp } from '../context/AppProviders';
import { colors } from '../theme/colors';

/** Pulsante compatto IT/EN: un tocco cambia lingua in tutta l'app e salva la preferenza. */
export function LanguageToggle({ compact = false }: { compact?: boolean }) {
  const { i18n } = useTranslation();
  const { changeLanguage } = useApp();
  const isEn = i18n.language?.startsWith('en');
  const next = isEn ? 'it' : 'en';
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={isEn ? 'Passa all’italiano' : 'Switch to English'}
      onPress={() => void changeLanguage(next)}
      hitSlop={6}
      style={({ pressed }) => [{ opacity: pressed ? 0.75 : 1 }]}
    >
      <LiquidGlassSurface radius={21} interactive style={[styles.pill, compact && styles.compact]}>
        <View style={styles.inner}>
          <Text style={[styles.code, !isEn && styles.active]}>IT</Text>
          <View style={styles.sep} />
          <Text style={[styles.code, isEn && styles.active]}>EN</Text>
        </View>
      </LiquidGlassSurface>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  pill: { height: 42, paddingHorizontal: 12, justifyContent: 'center' },
  compact: { height: 34, paddingHorizontal: 10 },
  inner: { flexDirection: 'row', alignItems: 'center', gap: 6 },
  code: { color: colors.textMuted, fontSize: 13, fontWeight: '700', letterSpacing: 0.4 },
  active: { color: colors.orange },
  sep: { width: 1, height: 14, backgroundColor: 'rgba(255,255,255,0.2)' },
});
