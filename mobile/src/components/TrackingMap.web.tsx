import React from 'react';
import { StyleSheet, View } from 'react-native';
import { colors } from '../theme/colors';

export interface MapPoint {
  latitude: number;
  longitude: number;
  label: string | null;
}

/** Su web la mappa nativa non è disponibile: sfondo scuro in stile mappa. */
export function TrackingMap(_props: { points: MapPoint[]; delivered: boolean }) {
  return <View style={[StyleSheet.absoluteFill, { backgroundColor: colors.backgroundElevated }]} />;
}
