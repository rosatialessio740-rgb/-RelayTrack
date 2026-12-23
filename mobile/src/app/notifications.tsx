import React, { useCallback, useState } from 'react';
import { Pressable, RefreshControl, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useFocusEffect, useRouter } from 'expo-router';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTranslation } from 'react-i18next';
import { Ionicons } from '@expo/vector-icons';
import { colors } from '../theme/colors';
import { radius } from '../theme/spacing';
import { listNotifications, markAllNotificationsRead, markNotificationRead } from '../lib/storage';
import { currentLanguage } from '../i18n';
import { formatDate } from '../lib/format';
import type { AppNotification } from '../lib/types';
import { ScreenHeader } from '../components/UI';
import { EmptyState } from '../components/EmptyState';

export default function NotificationsScreen() {
  const { t } = useTranslation();
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const [items, setItems] = useState<AppNotification[]>([]);
  const [refreshing, setRefreshing] = useState(false);

  const load = useCallback(async () => {
    setItems(await listNotifications());
  }, []);

  useFocusEffect(
    useCallback(() => {
      void load();
    }, [load]),
  );

  const markAll = async () => {
    await markAllNotificationsRead();
    await load();
  };

  const open = async (n: AppNotification) => {
    if (!n.is_read) {
      await markNotificationRead(n.id);
      setItems((prev) => prev.map((x) => (x.id === n.id ? { ...x, is_read: true } : x)));
    }
    if (n.shipment_id) router.push({ pathname: '/tracking/[id]', params: { id: n.shipment_id } });
  };

  const hasUnread = items.some((n) => !n.is_read);

  return (
    <ScrollView
      style={styles.screen}
      contentContainerStyle={{ paddingTop: insets.top + 8, paddingBottom: insets.bottom + 32, paddingHorizontal: 20 }}
      refreshControl={
        <RefreshControl
          refreshing={refreshing}
          tintColor={colors.orange}
          onRefresh={async () => {
            setRefreshing(true);
            await load();
            setRefreshing(false);
          }}
        />
      }
    >
      <ScreenHeader title={t('notifications.title')} />
      {hasUnread ? (
        <Pressable onPress={() => void markAll()} style={{ alignSelf: 'flex-end', marginVertical: 8 }}>
          <Text style={styles.markAll}>{t('notifications.markAll')}</Text>
        </Pressable>
      ) : null}
      {items.length ? (
        <View style={{ gap: 10, marginTop: 8 }}>
          {items.map((n) => (
            <Pressable key={n.id} onPress={() => void open(n)} style={[styles.item, !n.is_read && styles.unread]}>
              <View style={[styles.icon, !n.is_read && { backgroundColor: colors.orangeSoft }]}>
                <Ionicons name={n.is_read ? 'notifications-outline' : 'notifications'} size={20} color={colors.orange} />
              </View>
              <View style={{ flex: 1 }}>
                <Text style={styles.title}>{n.title}</Text>
                {n.body ? <Text style={styles.body}>{n.body}</Text> : null}
                <Text style={styles.date}>{formatDate(n.created_at, currentLanguage(), true)}</Text>
              </View>
              {!n.is_read ? <View style={styles.dot} /> : null}
            </Pressable>
          ))}
        </View>
      ) : (
        <EmptyState title={t('notifications.empty')} body={t('notifications.emptyBody')} />
      )}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: colors.background },
  markAll: { color: colors.orange, fontWeight: '600', fontSize: 13 },
  item: { flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: colors.card, borderRadius: radius.lg, padding: 14 },
  unread: { borderWidth: 1, borderColor: 'rgba(255,107,44,0.35)' },
  icon: { width: 42, height: 42, borderRadius: 21, backgroundColor: '#141416', alignItems: 'center', justifyContent: 'center' },
  title: { color: colors.text, fontWeight: '600', fontSize: 15 },
  body: { color: colors.textMuted, fontSize: 13, marginTop: 2 },
  date: { color: colors.textDim, fontSize: 11, marginTop: 4 },
  dot: { width: 8, height: 8, borderRadius: 4, backgroundColor: colors.orange },
});
