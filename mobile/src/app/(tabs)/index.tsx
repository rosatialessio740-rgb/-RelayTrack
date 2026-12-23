import React, { useCallback, useEffect, useMemo, useState } from 'react';
import {
  ActivityIndicator,
  Dimensions,
  FlatList,
  Pressable,
  RefreshControl,
  ScrollView,
  StyleSheet,
  Text,
  View,
  type NativeScrollEvent,
  type NativeSyntheticEvent,
} from 'react-native';
import { useFocusEffect, useLocalSearchParams, useRouter } from 'expo-router';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTranslation } from 'react-i18next';
import { Ionicons } from '@expo/vector-icons';
import { useApp } from '../../context/AppProviders';
import { colors } from '../../theme/colors';
import { radius } from '../../theme/spacing';
import { useShipments, useUnreadNotifications } from '../../lib/useShipments';
import { syncActiveShipments } from '../../lib/sync';
import { firstName, initials } from '../../lib/format';
import { HeroShipmentCard, CarouselDots } from '../../components/HeroShipmentCard';
import { ShipmentListItem } from '../../components/ShipmentListItem';
import { FilterPills, type FilterKey } from '../../components/FilterPills';
import { SearchBar } from '../../components/SearchBar';
import { EmptyState } from '../../components/EmptyState';
import { CircleButton } from '../../components/UI';
import { LiquidGlassSurface } from '../../components/LiquidGlassSurface';
import { LanguageToggle } from '../../components/LanguageToggle';
import type { Shipment } from '../../lib/types';

const { width } = Dimensions.get('window');
const HERO_WIDTH = width - 40;

export default function Home() {
  const { t } = useTranslation();
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const { profile } = useApp();
  const params = useLocalSearchParams<{ scanned?: string }>();
  const { shipments, loading, reload } = useShipments();
  const unread = useUnreadNotifications();
  const [filter, setFilter] = useState<FilterKey>('all');
  const [search, setSearch] = useState('');
  const [refreshing, setRefreshing] = useState(false);
  const [heroIndex, setHeroIndex] = useState(0);
  const [syncMessage, setSyncMessage] = useState('');

  useEffect(() => {
    if (typeof params.scanned === 'string' && params.scanned) setSearch(params.scanned);
  }, [params.scanned]);

  const sync = useCallback(
    async (force = false) => {
      try {
        const summary = await syncActiveShipments({ force });
        if (summary.errors.length) setSyncMessage(t('home.syncError', { message: summary.errors[0].message }));
        else setSyncMessage('');
      } catch (err) {
        setSyncMessage(t('home.syncError', { message: err instanceof Error ? err.message : '' }));
      }
      await Promise.all([reload(), unread.reload()]);
    },
    [reload, unread, t],
  );

  // Tracking automatico: all'apertura/ritorno sulla Home aggiorna le spedizioni attive (il backend limita la frequenza).
  useFocusEffect(
    useCallback(() => {
      void sync(false);
    }, [sync]),
  );

  const onRefresh = async () => {
    setRefreshing(true);
    await sync(false);
    setRefreshing(false);
  };

  const active = useMemo(() => shipments.filter((s) => s.status_category !== 'delivered'), [shipments]);
  const heroes = active.length ? active : shipments;

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return shipments.filter((s) => {
      if (filter !== 'all' && s.status_category !== filter) return false;
      if (!q) return true;
      return (
        s.tracking_number.toLowerCase().includes(q) ||
        (s.title ?? '').toLowerCase().includes(q) ||
        (s.courier_name ?? '').toLowerCase().includes(q)
      );
    });
  }, [shipments, filter, search]);

  const open = (s: Shipment) => router.push({ pathname: '/tracking/[id]', params: { id: s.id } });

  const name = firstName(profile?.full_name) || '👋';

  const onHeroScroll = (e: NativeSyntheticEvent<NativeScrollEvent>) => {
    setHeroIndex(Math.round(e.nativeEvent.contentOffset.x / (HERO_WIDTH + 12)));
  };

  return (
    <ScrollView
      style={styles.screen}
      contentContainerStyle={{ paddingTop: insets.top + 8, paddingBottom: insets.bottom + 110 }}
      refreshControl={<RefreshControl refreshing={refreshing} onRefresh={() => void onRefresh()} tintColor={colors.orange} />}
      keyboardShouldPersistTaps="handled"
    >
      <View style={styles.header}>
        <Pressable onPress={() => router.push('/(tabs)/profile')} style={({ pressed }) => [{ opacity: pressed ? 0.8 : 1 }]}>
        <LiquidGlassSurface radius={26} interactive style={styles.profilePill}>
          <View style={styles.avatar}>
            <Text style={styles.avatarText}>{initials(profile?.full_name)}</Text>
          </View>
          <View>
            <Text style={styles.hello}>{t('home.hello', { name })}</Text>
            {profile?.location_label ? <Text style={styles.location}>{profile.location_label}</Text> : null}
          </View>
        </LiquidGlassSurface>
        </Pressable>
        <View style={styles.headerActions}>
        <LanguageToggle />
        <CircleButton icon="notifications-outline" badge={unread.count} onPress={() => router.push('/notifications')} label={t('notifications.title')} />
        </View>
      </View>

      <Text style={styles.sectionTitle}>{t('home.currentShipping')}</Text>
      {heroes.length ? (
        <>
          <FlatList
            horizontal
            data={heroes}
            keyExtractor={(s) => s.id}
            showsHorizontalScrollIndicator={false}
            snapToInterval={HERO_WIDTH + 12}
            decelerationRate="fast"
            onMomentumScrollEnd={onHeroScroll}
            contentContainerStyle={{ paddingHorizontal: 20, gap: 12 }}
            renderItem={({ item }) => (
              <View style={{ width: HERO_WIDTH }}>
                <HeroShipmentCard
                  title={item.title || item.courier_name || t('home.untitled')}
                  subtitle={t(`status.${item.status_milestone ?? 'pending'}`, { defaultValue: t('status.unknown') })}
                  trackingNumber={item.tracking_number}
                  onPress={() => open(item)}
                />
              </View>
            )}
          />
          <CarouselDots count={heroes.length} index={heroIndex} />
        </>
      ) : (
        <View style={{ paddingHorizontal: 20 }}>
          <Pressable style={styles.heroEmpty} onPress={() => router.push('/add-shipment')}>
            <Ionicons name="add" size={28} color={colors.orange} />
            <Text style={styles.heroEmptyText}>{t('home.addShipment')}</Text>
          </Pressable>
        </View>
      )}

      <View style={styles.rowBetween}>
        <Text style={styles.sectionTitleInline}>{t('home.recent')}</Text>
        <Pressable onPress={() => setFilter('all')} hitSlop={8}>
          <Text style={styles.viewMore}>{t('home.viewMore')}</Text>
        </Pressable>
      </View>

      <View style={{ paddingHorizontal: 20, gap: 14 }}>
        <SearchBar value={search} onChangeText={setSearch} onScan={() => router.push({ pathname: '/scanner', params: { target: 'home' } })} />
        <FilterPills value={filter} onChange={setFilter} />
        {syncMessage ? <Text style={styles.sync}>{syncMessage}</Text> : null}
        {loading ? (
          <ActivityIndicator color={colors.orange} style={{ marginTop: 24 }} />
        ) : filtered.length ? (
          <View style={{ gap: 10 }}>
            {filtered.map((s) => (
              <ShipmentListItem key={s.id} shipment={s} onPress={() => open(s)} />
            ))}
          </View>
        ) : shipments.length ? (
          <EmptyState title={t('home.noResults')} body={t('home.noResultsBody')} />
        ) : (
          <EmptyState
            title={t('home.noShipments')}
            body={t('home.noShipmentsBody')}
            actionLabel={t('home.addShipment')}
            onAction={() => router.push('/add-shipment')}
          />
        )}
      </View>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: colors.background },
  header: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', paddingHorizontal: 20, marginBottom: 22 },
  headerActions: { flexDirection: 'row', alignItems: 'center', gap: 8 },
  profilePill: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    borderRadius: radius.pill,
    paddingVertical: 6,
    paddingLeft: 6,
    paddingRight: 18,
  },
  avatar: {
    width: 40,
    height: 40,
    borderRadius: 20,
    backgroundColor: colors.orangeSoft,
    alignItems: 'center',
    justifyContent: 'center',
    overflow: 'hidden',
  },
  avatarImg: { width: 40, height: 40 },
  avatarText: { color: colors.orange, fontWeight: '700' },
  hello: { color: colors.text, fontSize: 15, fontWeight: '600' },
  location: { color: colors.textMuted, fontSize: 12, marginTop: 1 },
  sectionTitle: { color: colors.text, fontSize: 19, fontWeight: '600', paddingHorizontal: 20, marginBottom: 14 },
  sectionTitleInline: { color: colors.text, fontSize: 19, fontWeight: '600' },
  rowBetween: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    paddingHorizontal: 20,
    marginTop: 22,
    marginBottom: 14,
  },
  viewMore: { color: colors.textMuted, fontSize: 13 },
  heroEmpty: {
    height: 150,
    borderRadius: radius.xl,
    borderWidth: 1.5,
    borderStyle: 'dashed',
    borderColor: colors.orange,
    backgroundColor: colors.card,
    alignItems: 'center',
    justifyContent: 'center',
    gap: 8,
  },
  heroEmptyText: { color: colors.orange, fontWeight: '600', fontSize: 15 },
  sync: { color: colors.warning, fontSize: 12 },
});
