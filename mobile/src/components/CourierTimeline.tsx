import React from 'react';
import { StyleSheet, Text, View } from 'react-native';
import { useTranslation } from 'react-i18next';
import { colors } from '../theme/colors';
import { formatDate } from '../lib/format';
import { currentLanguage } from '../i18n';
import type { ShipmentEvent } from '../lib/types';

interface Props {
  events: ShipmentEvent[]; // ordinati dal più recente
}

/** Timeline verticale "Courier Status": linea tratteggiata arancione, nodo attivo luminoso. */
export function CourierTimeline({ events }: Props) {
  const { t } = useTranslation();
  const lang = currentLanguage();
  return (
    <View>
      {events.map((event, index) => {
        const active = index === 0;
        const last = index === events.length - 1;
        const milestone = event.status_milestone;
        const label = milestone ? t(`status.${milestone}`, { defaultValue: milestone }) : '';
        return (
          <View key={event.id} style={styles.row}>
            <View style={styles.rail}>
              <View style={[styles.node, active && styles.nodeActive]}>
                {active ? <View style={styles.nodeCore} /> : null}
              </View>
              {!last ? <View style={styles.dashed} /> : null}
            </View>
            <View style={styles.content}>
              <Text style={[styles.title, active && styles.titleActive]} numberOfLines={2}>
                {label || event.status_description || '—'}
              </Text>
              {event.status_description && label ? (
                <Text style={styles.desc} numberOfLines={2}>
                  {event.status_description}
                </Text>
              ) : null}
              {event.location ? (
                <Text style={styles.location} numberOfLines={1}>
                  {event.location}
                </Text>
              ) : null}
            </View>
            <Text style={styles.date}>{formatDate(event.occurred_at, lang)}</Text>
          </View>
        );
      })}
    </View>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', minHeight: 64 },
  rail: { width: 28, alignItems: 'center' },
  node: {
    width: 14,
    height: 14,
    borderRadius: 7,
    borderWidth: 2,
    borderColor: colors.orange,
    backgroundColor: colors.card,
    marginTop: 3,
    alignItems: 'center',
    justifyContent: 'center',
  },
  nodeActive: {
    backgroundColor: colors.orangeSoft,
    shadowColor: colors.orange,
    shadowOpacity: 0.9,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: 0 },
  },
  nodeCore: { width: 6, height: 6, borderRadius: 3, backgroundColor: colors.orange },
  dashed: {
    flex: 1,
    width: 0,
    borderLeftWidth: 2,
    borderColor: colors.orange,
    borderStyle: 'dashed',
    marginVertical: 3,
    opacity: 0.8,
  },
  content: { flex: 1, paddingBottom: 18, paddingLeft: 6 },
  title: { color: colors.text, fontSize: 15, fontWeight: '600' },
  titleActive: { color: colors.white },
  desc: { color: colors.textMuted, fontSize: 12, marginTop: 2 },
  location: { color: colors.textMuted, fontSize: 12, marginTop: 2 },
  date: { color: colors.textMuted, fontSize: 12, marginLeft: 8, marginTop: 2 },
});
