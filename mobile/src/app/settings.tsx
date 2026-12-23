import React, { useEffect, useState } from 'react';
import { Alert, Pressable, ScrollView, StyleSheet, Switch, Text, View } from 'react-native';
import { useRouter } from 'expo-router';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTranslation } from 'react-i18next';
import { Ionicons } from '@expo/vector-icons';
import Constants from 'expo-constants';
import { useApp } from '../context/AppProviders';
import { colors } from '../theme/colors';
import { radius } from '../theme/spacing';
import { currentLanguage, type Language } from '../i18n';
import { checkHealth, discoverBackendUrl, getBackendUrl, needsManualBackendUrl } from '../lib/api';
import { getApiUrlOverride, setApiUrlOverride } from '../lib/storage';
import { Field, Message, ScreenHeader } from '../components/UI';

type Conn = 'idle' | 'checking' | 'ok' | 'noKey' | 'ko';

export default function Settings() {
  const { t, i18n } = useTranslation();
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const { profile, updateProfile, changeLanguage, resetOnboarding, clearLocalData } = useApp();
  const [backendState, setBackendState] = useState<Conn>('idle');
  const [backendUrl, setBackendUrl] = useState('');
  const [urlInput, setUrlInput] = useState('');
  const [urlMessage, setUrlMessage] = useState('');
  const [standaloneHint, setStandaloneHint] = useState(false);
  const lang: Language = i18n.language?.startsWith('en') ? 'en' : currentLanguage();

  const check = async () => {
    setBackendState('checking');
    setBackendUrl(await getBackendUrl());
    setStandaloneHint(await needsManualBackendUrl());
    try {
      const h = await checkHealth();
      setBackendState(h.ok ? (h.ship24Configured ? 'ok' : 'noKey') : 'ko');
    } catch {
      setBackendState('ko');
    }
  };

  useEffect(() => {
    void getApiUrlOverride().then((v) => setUrlInput(v ?? ''));
    void check();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const saveUrl = async () => {
    const v = urlInput.trim();
    if (v && !/^https?:\/\/.+/.test(v)) {
      setUrlMessage(t('settings.invalidUrl'));
      return;
    }
    await setApiUrlOverride(v || null);
    setUrlMessage(t('settings.urlSaved'));
    await check();
  };

  const confirmClear = () => {
    Alert.alert(t('settings.clearData'), t('settings.clearDataConfirm'), [
      { text: t('common.cancel'), style: 'cancel' },
      { text: t('settings.clearData'), style: 'destructive', onPress: () => void clearLocalData() },
    ]);
  };

  const connLabel =
    backendState === 'checking'
      ? t('settings.checking')
      : backendState === 'ok'
        ? t('settings.connected')
        : backendState === 'noKey'
          ? t('settings.connectedNoKey')
          : backendState === 'ko'
            ? t('settings.notConnected')
            : '—';
  const connColor = backendState === 'ok' ? colors.success : backendState === 'ko' ? colors.danger : backendState === 'noKey' ? colors.warning : colors.textMuted;

  return (
    <ScrollView
      style={styles.screen}
      contentContainerStyle={{ paddingTop: insets.top + 8, paddingBottom: insets.bottom + 32, paddingHorizontal: 20 }}
      keyboardShouldPersistTaps="handled"
    >
      <ScreenHeader title={t('settings.title')} />

      <Text style={styles.section}>{t('settings.notifications')}</Text>
      <View style={styles.card}>
        <View style={styles.row}>
          <Ionicons name="notifications-outline" size={20} color={colors.orange} />
          <Text style={styles.rowText}>{t('settings.pushEnabled')}</Text>
          <Switch
            value={profile?.notifications_enabled ?? true}
            onValueChange={(v) => void updateProfile({ notifications_enabled: v }).catch(() => undefined)}
            trackColor={{ true: colors.orange, false: colors.cardSoft }}
            thumbColor={colors.white}
          />
        </View>
      </View>

      <Text style={styles.section}>{t('settings.language')}</Text>
      <View style={styles.card}>
        {(['it', 'en'] as Language[]).map((code) => (
          <Pressable key={code} style={styles.row} onPress={() => void changeLanguage(code)}>
            <Text style={styles.flag}>{code === 'it' ? '🇮🇹' : '🇬🇧'}</Text>
            <Text style={styles.rowText}>{code === 'it' ? t('settings.italian') : t('settings.english')}</Text>
            {lang === code ? <Ionicons name="checkmark-circle" size={22} color={colors.orange} /> : <View style={styles.radio} />}
          </Pressable>
        ))}
      </View>

      <Text style={styles.section}>{t('settings.connections')}</Text>
      <View style={styles.card}>
        <View style={styles.row}>
          <Ionicons name="git-network-outline" size={20} color={colors.orange} />
          <Text style={styles.rowText}>{t('settings.backend')}</Text>
          <Text style={{ color: connColor, fontWeight: '600' }}>{connLabel}</Text>
        </View>
        <Text style={styles.url}>{backendUrl}</Text>
        {standaloneHint ? (
          <View style={styles.standaloneHint}>
            <Ionicons name="information-circle-outline" size={18} color={colors.warning} />
            <Text style={styles.standaloneHintText}>{t('settings.standaloneHint')}</Text>
          </View>
        ) : null}
        <View style={{ padding: 12, gap: 8 }}>
          <Field
            label={t('settings.backendUrl')}
            value={urlInput}
            onChangeText={setUrlInput}
            placeholder={discoverBackendUrl() ?? 'http://192.168.1.10:8787'}
            keyboardType="url"
            icon="link-outline"
          />
          <Message text={urlMessage} tone="info" />
          <Pressable style={styles.checkBtn} onPress={() => void saveUrl()}>
            <Text style={styles.checkText}>{t('settings.saveUrl')}</Text>
          </Pressable>
        </View>
        <Pressable style={styles.checkBtn} onPress={() => void check()}>
          <Text style={styles.checkText}>{t('settings.check')}</Text>
        </Pressable>
      </View>

      <Text style={styles.section}>{t('settings.security')}</Text>
      <View style={[styles.card, { padding: 16 }]}>
        <Text style={styles.body}>{t('settings.securityBody')}</Text>
      </View>

      <Pressable
        style={[styles.card, styles.row, { marginTop: 20, paddingHorizontal: 16 }]}
        onPress={async () => {
          await resetOnboarding();
          router.push('/onboarding');
        }}
      >
        <Ionicons name="play-circle-outline" size={20} color={colors.orange} />
        <Text style={styles.rowText}>{t('settings.replayOnboarding')}</Text>
        <Ionicons name="chevron-forward" size={18} color={colors.textMuted} />
      </Pressable>

      <Pressable style={[styles.card, styles.row, { marginTop: 10, paddingHorizontal: 16 }]} onPress={confirmClear}>
        <Ionicons name="trash-outline" size={20} color={colors.danger} />
        <Text style={[styles.rowText, { color: colors.danger }]}>{t('settings.clearData')}</Text>
      </Pressable>

      <Text style={styles.version}>
        {t('settings.version')} {Constants.expoConfig?.version ?? '1.0.0'}
      </Text>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: colors.background },
  section: { color: colors.textMuted, fontSize: 13, fontWeight: '600', marginTop: 22, marginBottom: 10, textTransform: 'uppercase', letterSpacing: 0.6 },
  card: { backgroundColor: colors.card, borderRadius: radius.lg, overflow: 'hidden' },
  row: { flexDirection: 'row', alignItems: 'center', gap: 12, paddingHorizontal: 16, paddingVertical: 14 },
  rowText: { flex: 1, color: colors.text, fontSize: 15 },
  flag: { fontSize: 20 },
  radio: { width: 20, height: 20, borderRadius: 10, borderWidth: 1.5, borderColor: colors.textDim },
  checkBtn: { marginHorizontal: 12, marginBottom: 12, backgroundColor: colors.orangeSoft, borderRadius: radius.pill, paddingVertical: 10, alignItems: 'center' },
  checkText: { color: colors.orange, fontWeight: '600' },
  body: { color: colors.textMuted, fontSize: 13, lineHeight: 19 },
  standaloneHint: { flexDirection: 'row', gap: 8, marginHorizontal: 16, marginTop: 10, padding: 10, borderRadius: 12, backgroundColor: 'rgba(255,255,255,0.05)' },
  standaloneHintText: { flex: 1, color: colors.textMuted, fontSize: 12, lineHeight: 17 },
  url: { color: colors.textDim, fontSize: 12, paddingHorizontal: 16, marginTop: -6 },
  version: { color: colors.textDim, textAlign: 'center', marginTop: 24, fontSize: 12 },
});
