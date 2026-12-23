import { useCallback, useEffect, useState } from 'react';
import { listNotifications, listShipments, subscribeStorage } from './storage';
import type { Shipment } from './types';

export function useShipments() {
  const [shipments, setShipments] = useState<Shipment[]>([]);
  const [loading, setLoading] = useState(true);

  const reload = useCallback(async () => {
    setShipments(await listShipments());
    setLoading(false);
  }, []);

  useEffect(() => {
    void reload();
    return subscribeStorage(() => {
      void reload();
    });
  }, [reload]);

  return { shipments, loading, reload };
}

export function useUnreadNotifications() {
  const [count, setCount] = useState(0);
  const reload = useCallback(async () => {
    const list = await listNotifications();
    setCount(list.filter((n) => !n.is_read).length);
  }, []);
  useEffect(() => {
    void reload();
    return subscribeStorage(() => {
      void reload();
    });
  }, [reload]);
  return { count, reload };
}
