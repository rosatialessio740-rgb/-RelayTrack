import React, { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { clearAllLocalData, getProfile, saveProfile, subscribeStorage } from '../lib/storage';
import type { LocalProfile } from '../lib/types';
import { loadStoredLanguage, setLanguage, type Language } from '../i18n';

const ONBOARDING_KEY = 'relaytrack.onboardingDone';

interface AppValue {
  profile: LocalProfile | null;
  ready: boolean;
  onboardingDone: boolean;
  completeOnboarding: () => Promise<void>;
  resetOnboarding: () => Promise<void>;
  updateProfile: (patch: Partial<LocalProfile>) => Promise<void>;
  changeLanguage: (lang: Language) => Promise<void>;
  clearLocalData: () => Promise<void>;
}

const AppContext = createContext<AppValue | null>(null);

export function AppProviders({ children }: { children: React.ReactNode }) {
  const [profile, setProfile] = useState<LocalProfile | null>(null);
  const [onboardingDone, setOnboardingDone] = useState(false);
  const [ready, setReady] = useState(false);

  const reloadProfile = useCallback(async () => {
    setProfile(await getProfile());
  }, []);

  useEffect(() => {
    let mounted = true;
    (async () => {
      const [, done, p] = await Promise.all([loadStoredLanguage(), AsyncStorage.getItem(ONBOARDING_KEY), getProfile()]);
      if (!mounted) return;
      setOnboardingDone(done === '1');
      setProfile(p);
      setReady(true);
    })();
    const unsub = subscribeStorage(() => {
      void reloadProfile();
    });
    return () => {
      mounted = false;
      unsub();
    };
  }, [reloadProfile]);

  const completeOnboarding = useCallback(async () => {
    await AsyncStorage.setItem(ONBOARDING_KEY, '1');
    setOnboardingDone(true);
  }, []);

  const resetOnboarding = useCallback(async () => {
    await AsyncStorage.removeItem(ONBOARDING_KEY);
    setOnboardingDone(false);
  }, []);

  const updateProfile = useCallback(async (patch: Partial<LocalProfile>) => {
    setProfile(await saveProfile(patch));
  }, []);

  const changeLanguage = useCallback(async (lang: Language) => {
    await setLanguage(lang);
    setProfile(await saveProfile({ language: lang }));
  }, []);

  const clearLocalData = useCallback(async () => {
    await clearAllLocalData();
  }, []);

  const value = useMemo<AppValue>(
    () => ({ profile, ready, onboardingDone, completeOnboarding, resetOnboarding, updateProfile, changeLanguage, clearLocalData }),
    [profile, ready, onboardingDone, completeOnboarding, resetOnboarding, updateProfile, changeLanguage, clearLocalData],
  );

  return <AppContext.Provider value={value}>{children}</AppContext.Provider>;
}

export function useApp(): AppValue {
  const ctx = useContext(AppContext);
  if (!ctx) throw new Error('useApp must be used within AppProviders');
  return ctx;
}
