import React from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTranslation } from 'react-i18next';
import { useRouter } from 'expo-router';
import type { BottomTabBarProps } from 'expo-router/js-tabs';
import { colors } from '../theme/colors';
import { LiquidGlassSurface } from './LiquidGlassSurface';
import { radius } from '../theme/spacing';

type IconName = keyof typeof Ionicons.glyphMap;

const ICONS: Record<string, { active: IconName; inactive: IconName; label: string }> = {
  index: { active: 'home', inactive: 'home-outline', label: 'tabs.home' },
  delivered: { active: 'cube', inactive: 'cube-outline', label: 'tabs.delivered' },
  profile: { active: 'person', inactive: 'person-outline', label: 'tabs.profile' },
};

/** Barra inferiore flottante a pillola scura, tab attivo in arancione (come nel riferimento). */
export function FloatingTabBar({ state, navigateToTab }: BottomTabBarProps) {
  const insets = useSafeAreaInsets();
  const { t } = useTranslation();
  const router = useRouter();

  const renderTab = (routeName: string) => {
    const index = state.routes.findIndex((r) => r.name === routeName);
    if (index < 0) return null;
    const route = state.routes[index];
    const focused = state.index === index;
    const meta = ICONS[routeName];
    return (
      <Pressable
        key={route.key}
        accessibilityRole="button"
        accessibilityState={focused ? { selected: true } : {}}
        accessibilityLabel={t(meta.label)}
        onPress={() => {
          if (!focused) navigateToTab(route.key);
        }}
        style={[styles.tab, focused && styles.tabActive]}
      >
        <Ionicons name={focused ? meta.active : meta.inactive} size={22} color={focused ? colors.white : colors.textMuted} />
        {focused ? <Text style={styles.label}>{t(meta.label)}</Text> : null}
      </Pressable>
    );
  };

  return (
    <View pointerEvents="box-none" style={[styles.container, { bottom: Math.max(insets.bottom, 12) }]}>
      <LiquidGlassSurface radius={30} style={styles.bar}>
        {renderTab('index')}
        {renderTab('delivered')}
        <Pressable
          accessibilityRole="button"
          accessibilityLabel={t('tabs.add')}
          onPress={() => router.push('/add-shipment')}
          style={styles.tab}
        >
          <Ionicons name="add-circle-outline" size={24} color={colors.textMuted} />
        </Pressable>
        {renderTab('profile')}
        <View style={styles.tab}>
          <Ionicons name="chevron-forward" size={18} color={colors.textDim} />
        </View>
      </LiquidGlassSurface>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { position: 'absolute', left: 0, right: 0, alignItems: 'center' },
  bar: {
    flexDirection: 'row',
    alignItems: 'center',
    borderRadius: 30,
    padding: 6,
    gap: 4,
    shadowColor: '#000',
    shadowOpacity: 0.4,
    shadowRadius: 16,
    shadowOffset: { width: 0, height: 8 },
  },
  tab: {
    minWidth: 48,
    height: 46,
    borderRadius: 23,
    paddingHorizontal: 12,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 6,
  },
  tabActive: { backgroundColor: colors.orange, paddingHorizontal: 18 },
  label: { color: colors.white, fontWeight: '600', fontSize: 13 },
});
