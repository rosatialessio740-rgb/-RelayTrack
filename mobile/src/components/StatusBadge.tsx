import React from 'react';
import { StyleSheet, Text, View } from 'react-native';
import { useTranslation } from 'react-i18next';
import { colors } from '../theme/colors';
import { radius } from '../theme/spacing';

export function statusColor(milestone: string | null | undefined, category?: string | null): string {
  const m = milestone ?? '';
  if (m === 'delivered' || category === 'delivered') return colors.success;
  if (m === 'exception' || category === 'exception') return colors.danger;
  if (category === 'on_delivery') return colors.orange;
  return colors.warning;
}

export function StatusBadge({ milestone, category }: { milestone: string | null; category?: string | null }) {
  const { t } = useTranslation();
  const key = milestone && ['info_received', 'in_transit', 'out_for_delivery', 'failed_attempt', 'available_for_pickup', 'delivered', 'exception', 'pending'].includes(milestone)
    ? milestone
    : 'unknown';
  const color = statusColor(milestone, category);
  return (
    <View style={[styles.badge, { borderColor: color }]}>
      <View style={[styles.dot, { backgroundColor: color }]} />
      <Text style={[styles.text, { color }]}>{t(`status.${key}`)}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  badge: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    paddingHorizontal: 10,
    paddingVertical: 5,
    borderRadius: radius.pill,
    borderWidth: StyleSheet.hairlineWidth,
    alignSelf: 'flex-start',
  },
  dot: { width: 6, height: 6, borderRadius: 3 },
  text: { fontSize: 12, fontWeight: '600' },
});
