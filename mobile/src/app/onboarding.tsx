import React, { useRef, useState } from 'react';
import { Animated, Dimensions, FlatList, Pressable, StyleSheet, Text, View, type NativeScrollEvent, type NativeSyntheticEvent } from 'react-native';
import { useRouter } from 'expo-router';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTranslation } from 'react-i18next';
import { Ionicons } from '@expo/vector-icons';
import { useApp } from '../context/AppProviders';
import { colors } from '../theme/colors';
import { PrimaryButton } from '../components/UI';
import { PackageIllustration, RelayLogo } from '../components/PackageIllustration';

const { width } = Dimensions.get('window');

export default function Onboarding() {
  const { t } = useTranslation();
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const { completeOnboarding } = useApp();
  const [index, setIndex] = useState(0);
  const listRef = useRef<FlatList>(null);

  const slides = [
    { title: t('onboarding.slide1Title'), body: t('onboarding.slide1Body'), icon: 'cube-outline' as const },
    { title: t('onboarding.slide2Title'), body: t('onboarding.slide2Body'), icon: 'locate-outline' as const },
    { title: t('onboarding.slide3Title'), body: t('onboarding.slide3Body'), icon: 'notifications-outline' as const },
  ];

  const finish = async () => {
    await completeOnboarding();
    router.replace('/(tabs)');
  };

  const next = () => {
    if (index < slides.length - 1) {
      listRef.current?.scrollToIndex({ index: index + 1, animated: true });
    } else {
      void finish();
    }
  };

  const onScroll = (e: NativeSyntheticEvent<NativeScrollEvent>) => {
    setIndex(Math.round(e.nativeEvent.contentOffset.x / width));
  };

  return (
    <View style={[styles.container, { paddingTop: insets.top + 8, paddingBottom: insets.bottom + 20 }]}>
      <View style={styles.top}>
        <View style={styles.brand}>
          <RelayLogo size={32} />
          <Text style={styles.brandText}>RelayTrack</Text>
        </View>
        <Pressable onPress={() => void finish()} hitSlop={10}>
          <Text style={styles.skip}>{t('onboarding.skip')}</Text>
        </Pressable>
      </View>
      <Animated.FlatList
        ref={listRef}
        data={slides}
        horizontal
        pagingEnabled
        showsHorizontalScrollIndicator={false}
        onMomentumScrollEnd={onScroll}
        keyExtractor={(item) => item.title}
        renderItem={({ item, index: i }) => (
          <View style={[styles.slide, { width }]}>
            <View style={styles.art}>
              {i === 0 ? (
                <PackageIllustration width={240} height={190} />
              ) : (
                <View style={styles.iconCircle}>
                  <Ionicons name={item.icon} size={72} color={colors.orange} />
                </View>
              )}
            </View>
            <Text style={styles.title}>{item.title}</Text>
            <Text style={styles.body}>{item.body}</Text>
          </View>
        )}
      />
      <View style={styles.dots}>
        {slides.map((s, i) => (
          <View key={s.title} style={[styles.dot, i === index && styles.dotActive]} />
        ))}
      </View>
      <View style={{ paddingHorizontal: 24 }}>
        <PrimaryButton label={index === slides.length - 1 ? t('onboarding.start') : t('onboarding.next')} onPress={next} />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.background },
  top: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', paddingHorizontal: 24 },
  brand: { flexDirection: 'row', alignItems: 'center', gap: 8 },
  brandText: { color: colors.white, fontSize: 18, fontWeight: '700' },
  skip: { color: colors.textMuted, fontSize: 15 },
  slide: { alignItems: 'center', justifyContent: 'center', paddingHorizontal: 32 },
  art: { height: 240, alignItems: 'center', justifyContent: 'center' },
  iconCircle: {
    width: 170,
    height: 170,
    borderRadius: 85,
    backgroundColor: colors.card,
    alignItems: 'center',
    justifyContent: 'center',
    borderWidth: 1,
    borderColor: colors.orangeSoft,
  },
  title: { color: colors.white, fontSize: 26, fontWeight: '700', textAlign: 'center', marginTop: 20 },
  body: { color: colors.textMuted, fontSize: 15, textAlign: 'center', marginTop: 12, lineHeight: 22 },
  dots: { flexDirection: 'row', justifyContent: 'center', gap: 8, marginBottom: 24 },
  dot: { width: 8, height: 8, borderRadius: 4, backgroundColor: colors.cardAlt },
  dotActive: { backgroundColor: colors.orange, width: 22 },
});
