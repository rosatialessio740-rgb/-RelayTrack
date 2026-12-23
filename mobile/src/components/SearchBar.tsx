import React from 'react';
import { Pressable, StyleSheet, TextInput, View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { colors } from '../theme/colors';
import { radius } from '../theme/spacing';

interface Props {
  value: string;
  onChangeText: (text: string) => void;
  onScan: () => void;
}

export function SearchBar({ value, onChangeText, onScan }: Props) {
  const { t } = useTranslation();
  return (
    <View style={styles.bar}>
      <Ionicons name="search" size={20} color={colors.textMuted} />
      <TextInput
        value={value}
        onChangeText={onChangeText}
        placeholder={t('home.searchPlaceholder')}
        placeholderTextColor={colors.textDim}
        style={styles.input}
        autoCapitalize="characters"
        autoCorrect={false}
        returnKeyType="search"
        clearButtonMode="while-editing"
      />
      <Pressable onPress={onScan} hitSlop={10} accessibilityLabel={t('add.scan')}>
        <Ionicons name="scan-outline" size={22} color={colors.text} />
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  bar: {
    flexDirection: 'row',
    alignItems: 'center',
    backgroundColor: colors.card,
    borderRadius: radius.pill,
    paddingHorizontal: 16,
    height: 52,
    gap: 10,
  },
  input: { flex: 1, color: colors.text, fontSize: 14, paddingVertical: 0 },
});
