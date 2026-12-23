import React from 'react';
import { Pressable, ScrollView, StyleSheet, Text } from 'react-native';
import { useTranslation } from 'react-i18next';
import { colors } from '../theme/colors';
import { radius } from '../theme/spacing';
import type { StatusCategory } from '../lib/types';

export type FilterKey = 'all' | StatusCategory;

const FILTERS: { key: FilterKey; label: string }[] = [
  { key: 'all', label: 'home.all' },
  { key: 'pending', label: 'home.pending' },
  { key: 'on_delivery', label: 'home.onDelivery' },
  { key: 'delivered', label: 'home.delivered' },
];

export function FilterPills({ value, onChange }: { value: FilterKey; onChange: (key: FilterKey) => void }) {
  const { t } = useTranslation();
  return (
    <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.row}>
      {FILTERS.map((f) => {
        const active = f.key === value;
        return (
          <Pressable key={f.key} onPress={() => onChange(f.key)} style={[styles.pill, active && styles.pillActive]}>
            <Text style={[styles.text, active && styles.textActive]}>{t(f.label)}</Text>
          </Pressable>
        );
      })}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  row: { gap: 10, paddingVertical: 4 },
  pill: {
    paddingHorizontal: 20,
    paddingVertical: 10,
    borderRadius: radius.pill,
    backgroundColor: colors.card,
  },
  pillActive: { backgroundColor: colors.orange },
  text: { color: colors.textMuted, fontSize: 14, fontWeight: '500' },
  textActive: { color: colors.white, fontWeight: '600' },
});
