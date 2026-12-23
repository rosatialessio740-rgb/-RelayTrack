import React, { useEffect, useMemo, useState } from 'react';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useRouter } from 'expo-router';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTranslation } from 'react-i18next';
import { Ionicons } from '@expo/vector-icons';
import { useApp } from '../../context/AppProviders';
import { colors } from '../../theme/colors';
import { radius } from '../../theme/spacing';
import { useShipments } from '../../lib/useShipments';
import { initials } from '../../lib/format';
import { Field, Message, PrimaryButton } from '../../components/UI';

export default function Profile() {
  const { t } = useTranslation();
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const { profile, updateProfile } = useApp();
  const { shipments } = useShipments();
  const [name, setName] = useState(profile?.full_name ?? '');
  const [location, setLocation] = useState(profile?.location_label ?? '');
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    setName(profile?.full_name ?? '');
    setLocation(profile?.location_label ?? '');
  }, [profile?.full_name, profile?.location_label]);

  const stats = useMemo(
    () => ({
      total: shipments.length,
      active: shipments.filter((s) => s.status_category !== 'delivered').length,
      delivered: shipments.filter((s) => s.status_category === 'delivered').length,
    }),
    [shipments],
  );

  const save = async () => {
    setSaving(true);
    setError('');
    setMessage('');
    try {
      await updateProfile({ full_name: name.trim() || null, location_label: location.trim() || null });
      setMessage(t('profile.saved'));
    } catch (err) {
      setError(err instanceof Error ? err.message : t('common.error'));
    }
    setSaving(false);
  };

  return (
    <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScrollView
        style={styles.screen}
        contentContainerStyle={{ paddingTop: insets.top + 16, paddingBottom: insets.bottom + 110, paddingHorizontal: 20 }}
        keyboardShouldPersistTaps="handled"
      >
        <View style={styles.headerRow}>
          <Text style={styles.title}>{t('profile.title')}</Text>
          <Pressable onPress={() => router.push('/settings')} style={styles.iconBtn} accessibilityLabel={t('profile.settings')}>
            <Ionicons name="settings-outline" size={20} color={colors.text} />
          </Pressable>
        </View>

        <View style={styles.card}>
          <View style={styles.avatar}>
            <Text style={styles.avatarText}>{initials(profile?.full_name)}</Text>
          </View>
          <Text style={styles.name}>{profile?.full_name || t('profile.guest')}</Text>
          {profile?.location_label ? <Text style={styles.email}>{profile.location_label}</Text> : null}
        </View>

        <Text style={styles.section}>{t('profile.stats')}</Text>
        <View style={styles.stats}>
          {[
            [stats.total, t('profile.total')],
            [stats.active, t('profile.active')],
            [stats.delivered, t('profile.delivered')],
          ].map(([value, label]) => (
            <View key={String(label)} style={styles.stat}>
              <Text style={styles.statValue}>{value}</Text>
              <Text style={styles.statLabel}>{label}</Text>
            </View>
          ))}
        </View>

        <View style={{ gap: 14, marginTop: 20 }}>
          <Field label={t('profile.name')} value={name} onChangeText={setName} autoCapitalize="words" icon="person-outline" />
          <Field label={t('profile.location')} value={location} onChangeText={setLocation} autoCapitalize="words" icon="location-outline" />
          <Message text={error} />
          <Message text={message} tone="success" />
          <PrimaryButton label={t('common.save')} onPress={() => void save()} loading={saving} />
        </View>

        <Pressable
          style={styles.row}
          onPress={() => router.push('/settings')}
        >
          <Ionicons name="options-outline" size={20} color={colors.orange} />
          <Text style={styles.rowText}>{t('profile.settings')}</Text>
          <Ionicons name="chevron-forward" size={18} color={colors.textMuted} />
        </Pressable>

      </ScrollView>
    </KeyboardAvoidingView>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: colors.background },
  headerRow: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', marginBottom: 18 },
  title: { color: colors.white, fontSize: 26, fontWeight: '700' },
  iconBtn: { width: 42, height: 42, borderRadius: 21, backgroundColor: colors.card, alignItems: 'center', justifyContent: 'center' },
  card: { backgroundColor: colors.card, borderRadius: radius.xl, alignItems: 'center', padding: 22 },
  avatar: {
    width: 84,
    height: 84,
    borderRadius: 42,
    backgroundColor: colors.orangeSoft,
    alignItems: 'center',
    justifyContent: 'center',
    overflow: 'hidden',
    borderWidth: 2,
    borderColor: colors.orange,
  },
  avatarText: { color: colors.orange, fontSize: 28, fontWeight: '700' },
  name: { color: colors.white, fontSize: 19, fontWeight: '600', marginTop: 12 },
  email: { color: colors.textMuted, fontSize: 13, marginTop: 2 },
  section: { color: colors.text, fontSize: 17, fontWeight: '600', marginTop: 22, marginBottom: 12 },
  stats: { flexDirection: 'row', gap: 10 },
  stat: { flex: 1, backgroundColor: colors.card, borderRadius: radius.lg, alignItems: 'center', paddingVertical: 16 },
  statValue: { color: colors.orange, fontSize: 24, fontWeight: '700' },
  statLabel: { color: colors.textMuted, fontSize: 12, marginTop: 4 },
  row: {
    marginTop: 20,
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    backgroundColor: colors.card,
    borderRadius: radius.lg,
    padding: 16,
  },
  rowText: { flex: 1, color: colors.text, fontSize: 15, fontWeight: '500' },
});
