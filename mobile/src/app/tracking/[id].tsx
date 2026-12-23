import React, { useCallback, useMemo, useRef, useState } from 'react';
import {
  ActivityIndicator,
  Alert,
  Animated,
  PanResponder,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  View,
  useWindowDimensions,
} from 'react-native';
import { useFocusEffect, useLocalSearchParams, useRouter } from 'expo-router';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTranslation } from 'react-i18next';
import { Ionicons } from '@expo/vector-icons';
import { colors } from '../../theme/colors';
import { radius } from '../../theme/spacing';
import { deleteShipment, getShipment, listEvents } from '../../lib/storage';
import { syncShipment } from '../../lib/sync';
import { currentLanguage } from '../../i18n';
import { formatDate } from '../../lib/format';
import type { Shipment, ShipmentEvent } from '../../lib/types';
import { TrackingMap, type MapPoint } from '../../components/TrackingMap';
import { CourierTimeline } from '../../components/CourierTimeline';
import { StatusBadge } from '../../components/StatusBadge';
import { BoxIcon } from '../../components/PackageIllustration';
import { CircleButton } from '../../components/UI';
import { LiquidGlassSurface } from '../../components/LiquidGlassSurface';
import { LanguageToggle } from '../../components/LanguageToggle';

export default function LiveTracking() {
  const { t } = useTranslation();
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const { id } = useLocalSearchParams<{ id: string }>();
  const [shipment, setShipment] = useState<Shipment | null>(null);
  const [events, setEvents] = useState<ShipmentEvent[]>([]);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [expanded, setExpanded] = useState(false);
  const [message, setMessage] = useState('');

  // Tendina abbassabile: aperta (translateY 0) o chiusa (solo maniglia + intestazione corriere).
  const { height: windowHeight } = useWindowDimensions();
  const sheetHeight = Math.round(windowHeight * 0.56);
  const collapsedVisible = 112 + insets.bottom;
  const collapsedOffset = Math.max(0, sheetHeight - collapsedVisible);
  const translateY = useRef(new Animated.Value(0)).current;
  const [sheetOpen, setSheetOpen] = useState(true);
  const sheetOpenRef = useRef(true);
  const collapsedOffsetRef = useRef(collapsedOffset);
  collapsedOffsetRef.current = collapsedOffset;
  const dragStart = useRef(0);

  const snapSheet = useCallback(
    (open: boolean) => {
      sheetOpenRef.current = open;
      setSheetOpen(open);
      Animated.spring(translateY, {
        toValue: open ? 0 : collapsedOffsetRef.current,
        useNativeDriver: true,
        damping: 22,
        stiffness: 220,
        mass: 0.9,
      }).start();
    },
    [translateY],
  );

  const panResponder = useMemo(
    () =>
      PanResponder.create({
        onStartShouldSetPanResponder: () => false,
        onMoveShouldSetPanResponder: (_e, g) => Math.abs(g.dy) > 6 && Math.abs(g.dy) > Math.abs(g.dx),
        onPanResponderGrant: () => {
          translateY.stopAnimation((v) => {
            dragStart.current = v;
          });
        },
        onPanResponderMove: (_e, g) => {
          const next = Math.min(Math.max(dragStart.current + g.dy, 0), collapsedOffsetRef.current);
          translateY.setValue(next);
        },
        onPanResponderRelease: (_e, g) => {
          if (Math.abs(g.dy) < 6) {
            snapSheet(!sheetOpenRef.current);
            return;
          }
          const current = Math.min(Math.max(dragStart.current + g.dy, 0), collapsedOffsetRef.current);
          const open = g.vy < -0.3 ? true : g.vy > 0.3 ? false : current < collapsedOffsetRef.current / 2;
          snapSheet(open);
        },
        onPanResponderTerminate: () => snapSheet(sheetOpenRef.current),
      }),
    [snapSheet, translateY],
  );

  const load = useCallback(async () => {
    if (!id) return;
    const [s, ev] = await Promise.all([getShipment(id), listEvents(id)]);
    setShipment(s);
    setEvents(ev);
    setLoading(false);
  }, [id]);

  const refresh = useCallback(
    async (force: boolean) => {
      if (!id) return;
      setRefreshing(true);
      try {
        const summary = await syncShipment(id);
        const e0 = summary.errors[0];
        setMessage(e0 ? (e0.code === 'backend_unreachable' ? t('common.backendUnreachable', { url: e0.message }) : e0.message) : '');
      } catch (err) {
        setMessage(err instanceof Error ? err.message : '');
      }
      await load();
      setRefreshing(false);
    },
    [id, load],
  );

  // Tracking automatico all'apertura della schermata.
  useFocusEffect(
    useCallback(() => {
      void load().then(() => refresh(false));
    }, [load, refresh]),
  );

  // Punti mappa: solo eventi con coordinate derivate da località reali, dal più vecchio al più recente, senza duplicati consecutivi.
  const points = useMemo<MapPoint[]>(() => {
    const ordered = [...events].reverse();
    const result: MapPoint[] = [];
    for (const e of ordered) {
      if (e.latitude == null || e.longitude == null) continue;
      const prev = result[result.length - 1];
      if (prev && Math.abs(prev.latitude - e.latitude) < 1e-5 && Math.abs(prev.longitude - e.longitude) < 1e-5) continue;
      result.push({ latitude: e.latitude, longitude: e.longitude, label: e.location });
    }
    return result;
  }, [events]);

  const confirmDelete = () => {
    Alert.alert(t('common.delete'), t('tracking.deleteConfirm'), [
      { text: t('common.cancel'), style: 'cancel' },
      {
        text: t('common.delete'),
        style: 'destructive',
        onPress: async () => {
          if (!id) return;
          await deleteShipment(id);
          router.back();
        },
      },
    ]);
  };

  const visibleEvents = expanded ? events : events.slice(0, 4);
  const lang = currentLanguage();

  return (
    <View style={styles.screen}>
      <TrackingMap points={points} delivered={shipment?.status_category === 'delivered'} />

      <View style={[styles.header, { top: insets.top + 6 }]}>
        <CircleButton icon="chevron-back" onPress={() => (router.canGoBack() ? router.back() : router.replace('/(tabs)'))} label={t('common.back')} />
        <Text style={styles.headerTitle}>{t('tracking.title')}</Text>
        <CircleButton icon="scan-outline" onPress={() => router.push({ pathname: '/scanner', params: { target: 'home' } })} />
      </View>

      {shipment ? (
        <LiquidGlassSurface radius={radius.lg} style={[styles.summary, { top: insets.top + 64 }]}>
          <View style={styles.summaryIcon}>
            <BoxIcon size={22} />
          </View>
          <View style={{ flex: 1 }}>
            <Text style={styles.summaryTitle} numberOfLines={1}>
              {shipment.title || shipment.courier_name || t('home.untitled')}
            </Text>
            <Text style={styles.summaryId} numberOfLines={1}>
              ID {shipment.tracking_number}
            </Text>
          </View>
          <StatusBadge milestone={shipment.status_milestone} category={shipment.status_category} />
        </LiquidGlassSurface>
      ) : null}

      {!loading && shipment && points.length === 0 ? (
        <View style={[styles.banner, { top: insets.top + 146 }]}>
          <Ionicons name="map-outline" size={18} color={colors.orange} />
          <View style={{ flex: 1 }}>
            <Text style={styles.bannerTitle}>{t('tracking.noLocationTitle')}</Text>
            <Text style={styles.bannerBody}>{t('tracking.noLocationBody')}</Text>
          </View>
        </View>
      ) : null}

      <Animated.View
        style={[
          styles.sheetWrap,
          { height: sheetHeight, transform: [{ translateY }] },
        ]}
      >
      <LiquidGlassSurface radius={28} intensity={60} style={[styles.sheet, { paddingBottom: insets.bottom + 12 }]}>
        <View {...panResponder.panHandlers} style={styles.sheetTop}>
          <Pressable
            onPress={() => snapSheet(!sheetOpenRef.current)}
            hitSlop={12}
            accessibilityRole="button"
            accessibilityLabel={sheetOpen ? t('tracking.collapse') : t('tracking.expand')}
            style={styles.handleArea}
          >
            <View style={styles.handle} />
          </Pressable>
          {shipment ? (
            <View style={styles.sheetTopRow}>
              <Pressable style={styles.sheetTopInfo} onPress={() => snapSheet(!sheetOpenRef.current)}>
                <Text style={styles.sheetTopTitle} numberOfLines={1}>
                  {shipment.courier_name || t('tracking.unknownCourier')}
                </Text>
                <Text style={styles.sheetTopSub} numberOfLines={1}>
                  {t(`status.${shipment.status_milestone ?? 'pending'}`, { defaultValue: t('status.unknown') })} ·{' '}
                  {t('tracking.eventsCount', { count: events.length })}
                </Text>
              </Pressable>
              <LanguageToggle compact />
              <Pressable
                onPress={() => snapSheet(!sheetOpenRef.current)}
                style={styles.chevronBtn}
                accessibilityRole="button"
                accessibilityLabel={sheetOpen ? t('tracking.collapse') : t('tracking.expand')}
              >
                <Ionicons name={sheetOpen ? 'chevron-down' : 'chevron-up'} size={20} color={colors.text} />
              </Pressable>
            </View>
          ) : null}
        </View>
        {loading ? (
          <ActivityIndicator color={colors.orange} style={{ marginVertical: 40 }} />
        ) : !shipment ? (
          <Text style={styles.notFound}>{t('tracking.notFound')}</Text>
        ) : (
          <ScrollView showsVerticalScrollIndicator={false}>
            <View style={styles.courierRow}>
              <View style={styles.courierAvatar}>
                <Ionicons name="car-outline" size={24} color={colors.orange} />
              </View>
              <View style={{ flex: 1 }}>
                <Text style={styles.courierName} numberOfLines={1}>
                  {shipment.courier_name || t('tracking.unknownCourier')}
                </Text>
                <Text style={styles.courierRole}>
                  {t('tracking.courier')}
                  {shipment.courier_code ? ` · ${shipment.courier_code}` : ''}
                </Text>
              </View>
              <Pressable style={styles.action} onPress={() => void refresh(true)} accessibilityLabel={t('tracking.refresh')}>
                {refreshing ? <ActivityIndicator color={colors.orange} /> : <Ionicons name="refresh" size={20} color={colors.orange} />}
              </Pressable>
              <Pressable style={styles.action} onPress={confirmDelete} accessibilityLabel={t('common.delete')}>
                <Ionicons name="trash-outline" size={20} color={colors.textMuted} />
              </Pressable>
            </View>

            <View style={styles.metaRow}>
              {shipment.origin_location ? (
                <Text style={styles.meta}>
                  {t('tracking.origin')}: {shipment.origin_location}
                </Text>
              ) : null}
              {shipment.destination_location ? (
                <Text style={styles.meta}>
                  {t('tracking.destination')}: {shipment.destination_location}
                </Text>
              ) : null}
              {shipment.last_synced_at ? (
                <Text style={styles.meta}>
                  {t('tracking.lastUpdate')}: {formatDate(shipment.last_synced_at, lang, true)}
                </Text>
              ) : null}
            </View>
            {message ? <Text style={styles.error}>{message}</Text> : null}

            <View style={styles.statusHeader}>
              <Text style={styles.statusTitle}>{t('tracking.courierStatus')}</Text>
              <Text style={styles.statusCount}>{t('tracking.eventsCount', { count: events.length })}</Text>
            </View>

            {events.length ? (
              <>
                <CourierTimeline events={visibleEvents} />
                {events.length > 4 ? (
                  <Pressable onPress={() => setExpanded((v) => !v)} style={styles.expand}>
                    <Text style={styles.expandText}>{expanded ? t('tracking.showLess') : t('tracking.showAll')}</Text>
                  </Pressable>
                ) : null}
              </>
            ) : (
              <View style={{ paddingVertical: 16 }}>
                <Text style={styles.emptyTitle}>{t('tracking.noEvents')}</Text>
                <Text style={styles.emptyBody}>{t('tracking.noEventsBody')}</Text>
              </View>
            )}
            {points.length ? <Text style={styles.mapNote}>{t('tracking.mapNote')}</Text> : null}
          </ScrollView>
        )}
      </LiquidGlassSurface>
      </Animated.View>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: colors.background },
  header: {
    position: 'absolute',
    left: 20,
    right: 20,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
  },
  headerTitle: { color: colors.white, fontSize: 18, fontWeight: '600' },
  summary: {
    position: 'absolute',
    left: 20,
    right: 20,
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    borderRadius: radius.lg,
    padding: 14,
  },
  summaryIcon: { width: 44, height: 44, borderRadius: 22, backgroundColor: '#141416', alignItems: 'center', justifyContent: 'center' },
  summaryTitle: { color: colors.text, fontSize: 15, fontWeight: '600' },
  summaryId: { color: colors.textMuted, fontSize: 12, marginTop: 3 },
  banner: {
    position: 'absolute',
    left: 20,
    right: 20,
    flexDirection: 'row',
    gap: 10,
    backgroundColor: 'rgba(20,20,22,0.92)',
    borderRadius: radius.md,
    padding: 12,
    borderWidth: StyleSheet.hairlineWidth,
    borderColor: colors.border,
  },
  bannerTitle: { color: colors.text, fontWeight: '600', fontSize: 13 },
  bannerBody: { color: colors.textMuted, fontSize: 12, marginTop: 2, lineHeight: 16 },
  sheetWrap: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: 0,
  },
  sheet: {
    flex: 1,
    borderTopLeftRadius: 28,
    borderTopRightRadius: 28,
    borderBottomLeftRadius: 0,
    borderBottomRightRadius: 0,
    paddingHorizontal: 20,
    paddingTop: 6,
  },
  sheetTop: { paddingBottom: 6 },
  handleArea: { alignSelf: 'stretch', alignItems: 'center', paddingVertical: 6 },
  handle: { width: 44, height: 5, borderRadius: 3, backgroundColor: 'rgba(255,255,255,0.35)' },
  sheetTopRow: { flexDirection: 'row', alignItems: 'center', gap: 8, minHeight: 44 },
  sheetTopInfo: { flex: 1 },
  sheetTopTitle: { color: colors.white, fontSize: 16, fontWeight: '600' },
  sheetTopSub: { color: colors.textMuted, fontSize: 12, marginTop: 2 },
  chevronBtn: {
    width: 34,
    height: 34,
    borderRadius: 17,
    backgroundColor: 'rgba(255,255,255,0.08)',
    alignItems: 'center',
    justifyContent: 'center',
  },
  courierRow: { flexDirection: 'row', alignItems: 'center', gap: 12, paddingBottom: 12 },
  courierAvatar: {
    width: 50,
    height: 50,
    borderRadius: 25,
    backgroundColor: colors.orangeSoft,
    alignItems: 'center',
    justifyContent: 'center',
  },
  courierName: { color: colors.white, fontSize: 16, fontWeight: '600' },
  courierRole: { color: colors.textMuted, fontSize: 12, marginTop: 2 },
  action: { width: 44, height: 44, borderRadius: 22, backgroundColor: colors.cardAlt, alignItems: 'center', justifyContent: 'center' },
  metaRow: { gap: 3, paddingBottom: 6 },
  meta: { color: colors.textMuted, fontSize: 12 },
  error: { color: colors.warning, fontSize: 12, marginTop: 4 },
  statusHeader: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', marginTop: 10, marginBottom: 14 },
  statusTitle: { color: colors.white, fontSize: 17, fontWeight: '600' },
  statusCount: { color: colors.textMuted, fontSize: 12 },
  expand: { alignSelf: 'center', paddingVertical: 8, paddingHorizontal: 16 },
  expandText: { color: colors.orange, fontWeight: '600' },
  emptyTitle: { color: colors.text, fontWeight: '600', fontSize: 15 },
  emptyBody: { color: colors.textMuted, fontSize: 13, marginTop: 4 },
  mapNote: { color: colors.textDim, fontSize: 11, textAlign: 'center', marginTop: 8 },
  notFound: { color: colors.textMuted, textAlign: 'center', marginVertical: 40 },
});
