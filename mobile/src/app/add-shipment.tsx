import React, { useEffect, useState } from 'react';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useLocalSearchParams, useRouter } from 'expo-router';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTranslation } from 'react-i18next';
import { Ionicons } from '@expo/vector-icons';
import { colors } from '../theme/colors';
import { radius } from '../theme/spacing';
import { ApiError, listCouriers, trackShipment } from '../lib/api';
import { createShipment, findByTrackingNumber } from '../lib/storage';
import type { Courier } from '../lib/types';
import { Field, Message, PrimaryButton, ScreenHeader } from '../components/UI';

const TRACKING_RE = /^[A-Za-z0-9][A-Za-z0-9\-]{2,62}[A-Za-z0-9]$/;

export default function AddShipment() {
  const { t } = useTranslation();
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const params = useLocalSearchParams<{ scanned?: string }>();
  const [tracking, setTracking] = useState('');
  const [title, setTitle] = useState('');
  const [country, setCountry] = useState('');
  const [postcode, setPostcode] = useState('');
  const [courierCode, setCourierCode] = useState<string | null>(null);
  const [couriers, setCouriers] = useState<Courier[]>([]);
  const [showCouriers, setShowCouriers] = useState(false);
  const [courierQuery, setCourierQuery] = useState('');
  const [error, setError] = useState('');
  const [existingId, setExistingId] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (typeof params.scanned === 'string' && params.scanned) setTracking(params.scanned);
  }, [params.scanned]);

  useEffect(() => {
    listCouriers()
      .then((r) => setCouriers(r.couriers ?? []))
      .catch(() => setCouriers([]));
  }, []);

  const submit = async () => {
    setError('');
    setExistingId(null);
    const code = tracking.trim().replace(/\s+/g, '');
    if (!TRACKING_RE.test(code)) return setError(t('add.invalid'));
    const existing = await findByTrackingNumber(code);
    if (existing) {
      setError(t('add.alreadyExists'));
      setExistingId(existing.id);
      return;
    }
    setLoading(true);
    try {
      const result = await trackShipment({
        trackingNumber: code,
        courierCode: courierCode ?? undefined,
        destinationCountryCode: country.trim() ? country.trim().toUpperCase() : undefined,
        destinationPostCode: postcode.trim() || undefined,
      });
      const saved = await createShipment(code, title.trim() || null, result);
      router.replace({ pathname: '/tracking/[id]', params: { id: saved.id } });
    } catch (err) {
      if (err instanceof ApiError) {
        if (err.code === 'quota_limit_reached') setError(t('add.quota'));
        else if (err.code === 'rate_limited') setError(t('add.rateLimited'));
        else if (err.status === 502 || err.code.startsWith('auth_')) setError(t('add.ship24Auth'));
        else if (err.code === 'backend_unreachable' || err.code === 'network_error') setError(t('common.backendUnreachable', { url: err.message }));
        else setError(err.message);
      } else {
        setError(t('common.error'));
      }
    }
    setLoading(false);
  };

  const selectedCourier = couriers.find((c) => c.courierCode === courierCode);
  const filteredCouriers = couriers
    .filter((c) => !courierQuery || c.courierName.toLowerCase().includes(courierQuery.toLowerCase()) || c.courierCode.includes(courierQuery.toLowerCase()))
    .slice(0, 30);

  return (
    <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScrollView
        style={styles.screen}
        contentContainerStyle={{ paddingTop: insets.top + 8, paddingBottom: insets.bottom + 32, paddingHorizontal: 20 }}
        keyboardShouldPersistTaps="handled"
      >
        <ScreenHeader title={t('add.title')} />
        <Text style={styles.subtitle}>{t('add.subtitle')}</Text>

        <View style={{ gap: 16 }}>
          <View style={styles.scanRow}>
            <View style={{ flex: 1 }}>
              <Field
                label={t('add.trackingNumber')}
                value={tracking}
                onChangeText={setTracking}
                autoCapitalize="characters"
                icon="barcode-outline"
              />
            </View>
            <Pressable
              style={styles.scanBtn}
              onPress={() => router.push({ pathname: '/scanner', params: { target: 'add' } })}
              accessibilityLabel={t('add.scan')}
            >
              <Ionicons name="scan-outline" size={24} color={colors.white} />
            </Pressable>
          </View>

          <Field label={t('add.itemTitle')} value={title} onChangeText={setTitle} autoCapitalize="sentences" icon="pricetag-outline" />

          <View style={{ gap: 8 }}>
            <Text style={styles.label}>{t('add.courier')}</Text>
            <Pressable style={styles.select} onPress={() => setShowCouriers((v) => !v)}>
              <Ionicons name="car-outline" size={18} color={colors.textMuted} />
              <Text style={[styles.selectText, !selectedCourier && { color: colors.textMuted }]}>
                {selectedCourier ? selectedCourier.courierName : t('add.courierAuto')}
              </Text>
              <Ionicons name={showCouriers ? 'chevron-up' : 'chevron-down'} size={18} color={colors.textMuted} />
            </Pressable>
            {showCouriers ? (
              <View style={styles.dropdown}>
                <Field value={courierQuery} onChangeText={setCourierQuery} placeholder={t('add.courier')} icon="search" />
                <Pressable
                  style={styles.option}
                  onPress={() => {
                    setCourierCode(null);
                    setShowCouriers(false);
                  }}
                >
                  <Text style={styles.optionText}>{t('add.courierAuto')}</Text>
                </Pressable>
                {filteredCouriers.map((c) => (
                  <Pressable
                    key={c.courierCode}
                    style={styles.option}
                    onPress={() => {
                      setCourierCode(c.courierCode);
                      setShowCouriers(false);
                    }}
                  >
                    <Text style={styles.optionText}>{c.courierName}</Text>
                    {c.countryCode ? <Text style={styles.optionMeta}>{c.countryCode}</Text> : null}
                  </Pressable>
                ))}
              </View>
            ) : null}
          </View>

          <Field label={t('add.destinationCountry')} value={country} onChangeText={setCountry} autoCapitalize="characters" icon="flag-outline" />
          <Field label={t('add.destinationPostCode')} value={postcode} onChangeText={setPostcode} icon="mail-outline" />

          <Message text={error} />
          {existingId ? (
            <Pressable onPress={() => router.replace({ pathname: '/tracking/[id]', params: { id: existingId } })}>
              <Text style={styles.link}>{t('add.openExisting')}</Text>
            </Pressable>
          ) : null}

          <PrimaryButton label={t('add.submit')} onPress={() => void submit()} loading={loading} />
        </View>
      </ScrollView>
    </KeyboardAvoidingView>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: colors.background },
  subtitle: { color: colors.textMuted, fontSize: 14, marginTop: 12, marginBottom: 22, lineHeight: 20 },
  scanRow: { flexDirection: 'row', alignItems: 'flex-end', gap: 10 },
  scanBtn: { width: 54, height: 54, borderRadius: radius.md, backgroundColor: colors.orange, alignItems: 'center', justifyContent: 'center' },
  label: { color: colors.textMuted, fontSize: 13, fontWeight: '500' },
  select: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    backgroundColor: colors.card,
    borderRadius: radius.md,
    paddingHorizontal: 16,
    height: 54,
    borderWidth: StyleSheet.hairlineWidth,
    borderColor: colors.border,
  },
  selectText: { flex: 1, color: colors.text, fontSize: 15 },
  dropdown: { backgroundColor: colors.cardAlt, borderRadius: radius.md, padding: 10, gap: 4 },
  option: { flexDirection: 'row', justifyContent: 'space-between', paddingVertical: 12, paddingHorizontal: 8 },
  optionText: { color: colors.text, fontSize: 14 },
  optionMeta: { color: colors.textMuted, fontSize: 12 },
  link: { color: colors.orange, fontWeight: '600' },
});
