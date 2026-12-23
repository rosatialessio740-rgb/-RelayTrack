import React, { useEffect, useRef } from 'react';
import { Animated, Easing, StyleSheet, Text, View } from 'react-native';
import { Redirect } from 'expo-router';
import * as SplashScreen from 'expo-splash-screen';
import { useApp } from '../context/AppProviders';
import { colors } from '../theme/colors';
import { RelayLogo } from '../components/PackageIllustration';

/** Splash screen animata: mostra il logo mentre viene ripristinata la sessione. */
export default function SplashRoute() {
  const { ready, onboardingDone } = useApp();
  const scale = useRef(new Animated.Value(0.8)).current;
  const opacity = useRef(new Animated.Value(0)).current;
  const [minTimePassed, setMinTimePassed] = React.useState(false);

  useEffect(() => {
    void SplashScreen.hideAsync();
    Animated.parallel([
      Animated.spring(scale, { toValue: 1, useNativeDriver: true, friction: 6 }),
      Animated.timing(opacity, { toValue: 1, duration: 600, easing: Easing.out(Easing.cubic), useNativeDriver: true }),
    ]).start();
    const timer = setTimeout(() => setMinTimePassed(true), 1200);
    return () => clearTimeout(timer);
  }, [scale, opacity]);

  if (ready && minTimePassed) {
    if (!onboardingDone) return <Redirect href="/onboarding" />;
    return <Redirect href="/(tabs)" />;
  }

  return (
    <View style={styles.container}>
      <Animated.View style={{ transform: [{ scale }], opacity, alignItems: 'center' }}>
        <View style={styles.glow}>
          <RelayLogo size={120} />
        </View>
        <Text style={styles.title}>RelayTrack</Text>
        <Text style={styles.subtitle}>TRACK · FOLLOW · DELIVER</Text>
      </Animated.View>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.background, alignItems: 'center', justifyContent: 'center' },
  glow: {
    shadowColor: colors.orange,
    shadowOpacity: 0.6,
    shadowRadius: 30,
    shadowOffset: { width: 0, height: 0 },
  },
  title: { color: colors.white, fontSize: 34, fontWeight: '700', marginTop: 12, letterSpacing: 0.5 },
  subtitle: { color: colors.orange, fontSize: 12, fontWeight: '600', letterSpacing: 3, marginTop: 8 },
});
