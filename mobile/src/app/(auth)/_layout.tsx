import { Redirect } from 'expo-router';

// Login rimosso: l'app funziona senza account. Eventuali link alle vecchie schermate tornano alla Home.
export default function AuthLayout() {
  return <Redirect href="/(tabs)" />;
}
