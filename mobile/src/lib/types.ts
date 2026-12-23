export type StatusCategory = 'pending' | 'on_delivery' | 'delivered' | 'exception';

export interface LocalProfile {
  full_name: string | null;
  location_label: string | null;
  language: 'it' | 'en';
  notifications_enabled: boolean;
}

export interface Shipment {
  id: string;
  tracking_number: string;
  title: string | null;
  ship24_tracker_id: string | null;
  courier_code: string | null;
  courier_name: string | null;
  status_milestone: string | null;
  status_category: StatusCategory;
  origin_location: string | null;
  destination_location: string | null;
  latest_location: string | null;
  last_event_at: string | null;
  last_synced_at: string | null;
  created_at: string;
  updated_at: string;
}

export interface ShipmentEvent {
  id: string;
  shipment_id: string;
  ship24_event_id: string | null;
  status_milestone: string | null;
  status_description: string | null;
  location: string | null;
  occurred_at: string | null;
  courier_code: string | null;
  latitude: number | null;
  longitude: number | null;
}

export interface AppNotification {
  id: string;
  shipment_id: string | null;
  title: string;
  body: string | null;
  is_read: boolean;
  created_at: string;
}

export interface Courier {
  courierCode: string;
  courierName: string;
  countryCode?: string | null;
  requiredFields?: string[] | null;
}

/** Risposta normalizzata del backend locale. */
export interface TrackResult {
  trackerId: string | null;
  trackingNumber: string | null;
  courierCode: string | null;
  courierName: string | null;
  statusMilestone: string | null;
  statusCategory: StatusCategory;
  originLocation: string | null;
  destinationLocation: string | null;
  latestLocation: string | null;
  lastEventAt: string | null;
  events: {
    ship24_event_id: string | null;
    status_milestone: string | null;
    status_description: string | null;
    location: string | null;
    occurred_at: string | null;
    courier_code: string | null;
    latitude: number | null;
    longitude: number | null;
  }[];
  syncedAt: string;
}
