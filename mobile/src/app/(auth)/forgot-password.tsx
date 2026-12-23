import { Redirect } from 'expo-router';

// Login rimosso: reindirizza alla Home.
export default function RemovedAuthScreen() {
  return <Redirect href="/(tabs)" />;
}
