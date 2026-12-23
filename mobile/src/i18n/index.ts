import i18n from 'i18next';
import { initReactI18next } from 'react-i18next';
import { getLocales } from 'expo-localization';
import AsyncStorage from '@react-native-async-storage/async-storage';
import it from './it';
import en from './en';

export type Language = 'it' | 'en';
export const LANGUAGE_KEY = 'relaytrack.language';

function deviceLanguage(): Language {
  try {
    const code = getLocales()[0]?.languageCode;
    return code === 'en' ? 'en' : 'it';
  } catch {
    return 'it';
  }
}

void i18n.use(initReactI18next).init({
  resources: {
    it: { translation: it },
    en: { translation: en },
  },
  lng: deviceLanguage(),
  fallbackLng: 'it',
  interpolation: { escapeValue: false },
  returnNull: false,
});

export async function loadStoredLanguage(): Promise<Language | null> {
  const stored = await AsyncStorage.getItem(LANGUAGE_KEY);
  if (stored === 'it' || stored === 'en') {
    await i18n.changeLanguage(stored);
    return stored;
  }
  return null;
}

export async function setLanguage(lang: Language): Promise<void> {
  await i18n.changeLanguage(lang);
  await AsyncStorage.setItem(LANGUAGE_KEY, lang);
}

export function currentLanguage(): Language {
  return i18n.language?.startsWith('en') ? 'en' : 'it';
}

export default i18n;
