import React, { useRef, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { CameraView, useCameraPermissions, type BarcodeScanningResult } from 'expo-camera';
import { useLocalSearchParams, useRouter } from 'expo-router';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTranslation } from 'react-i18next';
import { Ionicons } from '@expo/vector-icons';
import { colors } from '../theme/colors';
import { radius } from '../theme/spacing';
import { PrimaryButton } from '../components/UI';

export default function Scanner() {
  const { t } = useTranslation();
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const { target } = useLocalSearchParams<{ target?: string }>();
  const [permission, requestPermission] = useCameraPermissions();
  const scanned = useRef(false);
  const [torch, setTorch] = useState(false);

  const onScanned = (result: BarcodeScanningResult) => {
    if (scanned.current) return;
    const value = (result.data ?? '').trim();
    if (!value) return;
    scanned.current = true;
    if (target === 'home') {
      router.dismissTo({ pathname: '/(tabs)', params: { scanned: value } });
    } else {
      router.dismissTo({ pathname: '/add-shipment', params: { scanned: value } });
    }
  };

  const close = () => (router.canGoBack() ? router.back() : router.replace('/'));

  if (!permission) return <View style={styles.screen} />;

  if (!permission.granted) {
    return (
      <View style={[styles.screen, styles.center, { paddingTop: insets.top }]}>
        <Ionicons name="camera-outline" size={56} color={colors.orange} />
        <Text style={styles.permTitle}>{t('add.permissionTitle')}</Text>
        <Text style={styles.permBody}>{t('add.permissionBody')}</Text>
        <PrimaryButton label={t('add.grantPermission')} onPress={() => void requestPermission()} style={{ alignSelf: 'stretch', marginTop: 20 }} />
        <Pressable onPress={close} style={{ marginTop: 16 }}>
          <Text style={{ color: colors.textMuted }}>{t('common.cancel')}</Text>
        </Pressable>
      </View>
    );
  }

  return (
    <View style={styles.screen}>
      <CameraView
        style={StyleSheet.absoluteFill}
        facing="back"
        enableTorch={torch}
        barcodeScannerSettings={{
          barcodeTypes: ['qr', 'code128', 'code39', 'code93', 'ean13', 'ean8', 'upc_a', 'upc_e', 'itf14', 'codabar', 'datamatrix', 'pdf417'],
        }}
        onBarcodeScanned={onScanned}
      />
      <View style={[styles.top, { top: insets.top + 8 }]}>
        <Pressable style={styles.circle} onPress={close}>
          <Ionicons name="close" size={22} color={colors.white} />
        </Pressable>
        <Pressable style={styles.circle} onPress={() => setTorch((v) => !v)}>
          <Ionicons name={torch ? 'flash' : 'flash-outline'} size={22} color={colors.white} />
        </Pressable>
      </View>
      <View style={styles.frame} pointerEvents="none">
        <View style={styles.frameBox} />
        <Text style={styles.hint}>{t('add.scannerTitle')}</Text>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: colors.background },
  center: { alignItems: 'center', justifyContent: 'center', paddingHorizontal: 32 },
  permTitle: { color: colors.white, fontSize: 20, fontWeight: '700', marginTop: 16 },
  permBody: { color: colors.textMuted, textAlign: 'center', marginTop: 8, lineHeight: 20 },
  top: { position: 'absolute', left: 20, right: 20, flexDirection: 'row', justifyContent: 'space-between' },
  circle: { width: 44, height: 44, borderRadius: 22, backgroundColor: 'rgba(0,0,0,0.55)', alignItems: 'center', justifyContent: 'center' },
  frame: { ...StyleSheet.absoluteFill, alignItems: 'center', justifyContent: 'center' },
  frameBox: { width: 270, height: 190, borderRadius: radius.lg, borderWidth: 3, borderColor: colors.orange },
  hint: { color: colors.white, marginTop: 18, fontSize: 15, fontWeight: '500' },
});
