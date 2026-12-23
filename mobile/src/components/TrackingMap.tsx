import React, { useEffect, useRef } from 'react';
import { StyleSheet, View } from 'react-native';
import MapView, { Marker, Polyline, PROVIDER_DEFAULT } from 'react-native-maps';
import { Ionicons } from '@expo/vector-icons';
import { colors } from '../theme/colors';
import { darkMapStyle } from '../theme/darkMapStyle';
import { BoxIcon } from './PackageIllustration';

export interface MapPoint {
  latitude: number;
  longitude: number;
  label: string | null;
}

interface Props {
  points: MapPoint[]; // in ordine cronologico (dal più vecchio)
  delivered: boolean;
}

/**
 * Mappa scura con percorso. I punti arrivano SOLO da coordinate geocodificate
 * a partire da località reali restituite da Ship24. Nessuna coordinata inventata.
 */
export function TrackingMap({ points, delivered }: Props) {
  const ref = useRef<MapView>(null);

  useEffect(() => {
    if (!points.length) return;
    const timer = setTimeout(() => {
      if (points.length === 1) {
        ref.current?.animateToRegion(
          { latitude: points[0].latitude, longitude: points[0].longitude, latitudeDelta: 0.6, longitudeDelta: 0.6 },
          400,
        );
      } else {
        ref.current?.fitToCoordinates(points, {
          edgePadding: { top: 230, right: 60, bottom: 380, left: 60 },
          animated: true,
        });
      }
    }, 350);
    return () => clearTimeout(timer);
  }, [points]);

  const initial = points.length
    ? { latitude: points[points.length - 1].latitude, longitude: points[points.length - 1].longitude, latitudeDelta: 4, longitudeDelta: 4 }
    : { latitude: 45, longitude: 10, latitudeDelta: 40, longitudeDelta: 40 };

  return (
    <MapView
      ref={ref}
      provider={PROVIDER_DEFAULT}
      style={StyleSheet.absoluteFill}
      initialRegion={initial}
      customMapStyle={darkMapStyle}
      userInterfaceStyle="dark"
      showsCompass={false}
      showsPointsOfInterests={false}
      toolbarEnabled={false}
    >
      {points.length > 1 ? (
        <Polyline coordinates={points} strokeColor={colors.orange} strokeWidth={4} lineCap="round" lineJoin="round" />
      ) : null}
      {points.map((p, i) => {
        const isFirst = i === 0;
        const isLast = i === points.length - 1;
        if (isLast) {
          return (
            <Marker key={`${p.latitude}-${p.longitude}-${i}`} coordinate={p} title={p.label ?? undefined} anchor={{ x: 0.5, y: 0.5 }}>
              <View style={styles.current}>
                {delivered ? <Ionicons name="checkmark" size={18} color={colors.white} /> : <BoxIcon size={18} color={colors.white} />}
              </View>
            </Marker>
          );
        }
        if (isFirst) {
          return (
            <Marker key={`${p.latitude}-${p.longitude}-${i}`} coordinate={p} title={p.label ?? undefined} anchor={{ x: 0.5, y: 1 }}>
              <Ionicons name="location" size={34} color={colors.orange} />
            </Marker>
          );
        }
        return (
          <Marker key={`${p.latitude}-${p.longitude}-${i}`} coordinate={p} title={p.label ?? undefined} anchor={{ x: 0.5, y: 0.5 }}>
            <View style={styles.mid}>
              <View style={styles.midCore} />
            </View>
          </Marker>
        );
      })}
    </MapView>
  );
}

const styles = StyleSheet.create({
  current: {
    width: 38,
    height: 38,
    borderRadius: 19,
    backgroundColor: colors.orange,
    borderWidth: 4,
    borderColor: 'rgba(255,255,255,0.9)',
    alignItems: 'center',
    justifyContent: 'center',
    shadowColor: colors.orange,
    shadowOpacity: 0.8,
    shadowRadius: 10,
    shadowOffset: { width: 0, height: 0 },
  },
  mid: {
    width: 22,
    height: 22,
    borderRadius: 11,
    backgroundColor: colors.white,
    alignItems: 'center',
    justifyContent: 'center',
  },
  midCore: { width: 10, height: 10, borderRadius: 5, backgroundColor: colors.orange },
});
