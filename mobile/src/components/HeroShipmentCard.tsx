import React from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { LinearGradient } from 'expo-linear-gradient';
import { Ionicons } from '@expo/vector-icons';
import { colors, gradients } from '../theme/colors';
import { radius } from '../theme/spacing';
import { PackageIllustration } from './PackageIllustration';

interface Props {
  title: string;
  subtitle?: string;
  trackingNumber: string;
  onPress: () => void;
}

export function HeroShipmentCard({ title, subtitle, trackingNumber, onPress }: Props) {
  return (
    <Pressable onPress={onPress} style={({ pressed }) => [styles.wrap, pressed && { opacity: 0.92, transform: [{ scale: 0.99 }] }]}>
      <LinearGradient colors={gradients.hero} start={{ x: 0, y: 0 }} end={{ x: 1, y: 1 }} style={styles.card}>
        <View style={styles.textCol}>
          <Text style={styles.title} numberOfLines={1}>
            {title}
          </Text>
          {subtitle ? (
            <Text style={styles.subtitle} numberOfLines={1}>
              {subtitle}
            </Text>
          ) : null}
          <View style={styles.pill}>
            <Text style={styles.pillText} numberOfLines={1}>
              {trackingNumber}
            </Text>
          </View>
        </View>
        <View style={styles.chevron}>
          <Ionicons name="chevron-forward" size={18} color={colors.orange} />
        </View>
        <View style={styles.illustration} pointerEvents="none">
          <PackageIllustration width={150} height={118} />
        </View>
      </LinearGradient>
    </Pressable>
  );
}

export function CarouselDots({ count, index }: { count: number; index: number }) {
  if (count <= 1) return null;
  return (
    <View style={styles.dots}>
      {Array.from({ length: Math.min(count, 6) }).map((_, i) => (
        <View key={i} style={[styles.dot, i === index && styles.dotActive]} />
      ))}
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { borderRadius: radius.xl },
  card: {
    minHeight: 168,
    borderRadius: radius.xl,
    padding: 20,
    overflow: 'hidden',
    flexDirection: 'row',
  },
  textCol: { flex: 1, justifyContent: 'flex-start', paddingRight: 40 },
  title: { color: colors.white, fontSize: 25, fontWeight: '700', lineHeight: 30 },
  subtitle: { color: 'rgba(255,255,255,0.92)', fontSize: 24, fontWeight: '600', lineHeight: 29 },
  pill: {
    marginTop: 26,
    alignSelf: 'flex-start',
    backgroundColor: 'rgba(255,255,255,0.88)',
    paddingHorizontal: 12,
    paddingVertical: 6,
    borderRadius: radius.pill,
    maxWidth: '80%',
  },
  pillText: { color: colors.orange, fontSize: 12, fontWeight: '600', letterSpacing: 0.3 },
  chevron: {
    position: 'absolute',
    top: 18,
    right: 18,
    width: 34,
    height: 34,
    borderRadius: 17,
    backgroundColor: colors.white,
    alignItems: 'center',
    justifyContent: 'center',
  },
  illustration: { position: 'absolute', right: -6, bottom: -8 },
  dots: { flexDirection: 'row', justifyContent: 'center', gap: 6, marginTop: 12 },
  dot: { width: 6, height: 6, borderRadius: 3, backgroundColor: '#3A3A3E' },
  dotActive: { backgroundColor: colors.orange, width: 14 },
});
