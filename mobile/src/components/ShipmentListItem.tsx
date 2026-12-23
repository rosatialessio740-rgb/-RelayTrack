import React from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { colors } from '../theme/colors';
import { radius } from '../theme/spacing';
import { BoxIcon } from './PackageIllustration';
import type { Shipment } from '../lib/types';

export function ShipmentListItem({ shipment, onPress }: { shipment: Shipment; onPress: () => void }) {
  const { t } = useTranslation();
  const title = shipment.title || shipment.courier_name || t('home.untitled');
  const accent = shipment.status_category === 'delivered' ? colors.success : shipment.status_category === 'exception' ? colors.danger : colors.orange;
  return (
    <Pressable
      onPress={onPress}
      style={({ pressed }) => [styles.item, pressed && { backgroundColor: colors.cardAlt }]}
    >
      <View style={styles.iconCircle}>
        <BoxIcon size={22} color={accent} />
      </View>
      <View style={styles.texts}>
        <Text style={styles.title} numberOfLines={1}>
          {title}
        </Text>
        <Text style={styles.id} numberOfLines={1}>
          ID {shipment.tracking_number}
          {shipment.courier_name && shipment.title ? ` · ${shipment.courier_name}` : ''}
        </Text>
      </View>
      <Ionicons name="chevron-forward" size={18} color={colors.textMuted} />
    </Pressable>
  );
}

const styles = StyleSheet.create({
  item: {
    flexDirection: 'row',
    alignItems: 'center',
    backgroundColor: colors.card,
    borderRadius: radius.lg,
    paddingVertical: 14,
    paddingHorizontal: 14,
    gap: 14,
  },
  iconCircle: {
    width: 46,
    height: 46,
    borderRadius: 23,
    backgroundColor: '#141416',
    alignItems: 'center',
    justifyContent: 'center',
  },
  texts: { flex: 1 },
  title: { color: colors.text, fontSize: 15, fontWeight: '600' },
  id: { color: colors.textMuted, fontSize: 12, marginTop: 4 },
});
