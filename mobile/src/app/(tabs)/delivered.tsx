import React, { useCallback, useMemo, useState } from 'react';
import { RefreshControl, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useFocusEffect, useRouter } from 'expo-router';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTranslation } from 'react-i18next';
import { colors } from '../../theme/colors';
import { useShipments } from '../../lib/useShipments';
import { ShipmentListItem } from '../../components/ShipmentListItem';
import { SearchBar } from '../../components/SearchBar';
import { EmptyState } from '../../components/EmptyState';

export default function Delivered() {
  const { t } = useTranslation();
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const { shipments, reload } = useShipments();
  const [search, setSearch] = useState('');
  const [refreshing, setRefreshing] = useState(false);

  useFocusEffect(
    useCallback(() => {
      void reload();
    }, [reload]),
  );

  const delivered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return shipments
      .filter((s) => s.status_category === 'delivered')
      .filter((s) => !q || s.tracking_number.toLowerCase().includes(q) || (s.title ?? '').toLowerCase().includes(q) || (s.courier_name ?? '').toLowerCase().includes(q));
  }, [shipments, search]);

  return (
    <ScrollView
      style={styles.screen}
      contentContainerStyle={{ paddingTop: insets.top + 16, paddingBottom: insets.bottom + 110, paddingHorizontal: 20 }}
      refreshControl={
        <RefreshControl
          refreshing={refreshing}
          tintColor={colors.orange}
          onRefresh={async () => {
            setRefreshing(true);
            await reload();
            setRefreshing(false);
          }}
        />
      }
    >
      <Text style={styles.title}>{t('delivered.title')}</Text>
      <View style={{ marginBottom: 16 }}>
        <SearchBar value={search} onChangeText={setSearch} onScan={() => router.push({ pathname: '/scanner', params: { target: 'home' } })} />
      </View>
      {delivered.length ? (
        <View style={{ gap: 10 }}>
          {delivered.map((s) => (
            <ShipmentListItem key={s.id} shipment={s} onPress={() => router.push({ pathname: '/tracking/[id]', params: { id: s.id } })} />
          ))}
        </View>
      ) : (
        <EmptyState title={t('delivered.empty')} body={t('delivered.emptyBody')} />
      )}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: colors.background },
  title: { color: colors.white, fontSize: 26, fontWeight: '700', marginBottom: 18 },
});
