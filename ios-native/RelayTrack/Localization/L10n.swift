import Foundation

struct L10n {
    let lang: AppLanguage

    private func t(_ it: String, _ en: String) -> String {
        lang == .it ? it : en
    }

    // Tabs
    var tabHome: String { t("Home", "Home") }
    var tabTracking: String { t("Live", "Live") }
    var tabShipments: String { t("Spedizioni", "Shipments") }
    var tabProfile: String { t("Profilo", "Profile") }

    // Onboarding
    var onboardingTagline: String { t("Tracking nativo per iPhone", "Native iPhone Tracking") }
    var onboardingTitle1: String { t("Ogni pacco, in tempo reale", "Every parcel, in real time") }
    var onboardingBody1: String {
        t("Segui tutte le spedizioni Ship24 con mappe Apple native, aggiornamenti reali e zero login obbligatorio.",
          "Track all your Ship24 parcels with native Apple Maps, real updates, and no mandatory sign-in.")
    }
    var onboardingTitle2: String { t("Liquid Glass nativo iOS", "Native iOS Liquid Glass") }
    var onboardingBody2: String {
        t("Interfaccia 100% SwiftUI scura e arancione con barra fluttuante, mappa interattiva e tendina aggiornamenti scorrevole.",
          "100% SwiftUI dark & orange design with floating glass tab bar, interactive dark map, and collapsible updates drawer.")
    }
    var onboardingCTA: String { t("Inizia ora", "Get Started") }

    // Home
    var greetingHello: String { t("Ciao", "Hello") }
    var currentShipping: String { t("Spedizione attiva", "Current Shipping") }
    var recentShipments: String { t("Spedizioni recenti", "Recent Shipments") }
    var viewAll: String { t("Vedi tutte", "View All") }
    var searchPlaceholder: String { t("Cerca codice o nome pacco...", "Enter tracking code or name...") }
    var addShipment: String { t("Nuova spedizione", "Add Shipment") }
    var emptyHomeTitle: String { t("Nessuna spedizione salvata", "No shipments yet") }
    var emptyHomeSubtitle: String {
        t("Tocca + per tracciare un pacco reale tramite il tuo backend Ship24.",
          "Tap + to track a real parcel via your Ship24 backend.")
    }
    var trackFirstParcel: String { t("Aggiungi spedizione", "Track a Parcel") }
    var noMatchingShipments: String { t("Nessun risultato per questo filtro", "No shipments match this filter") }

    // Filters
    func filterLabel(_ filter: ShipmentFilter) -> String {
        switch filter {
        case .all: return t("Tutte", "All")
        case .pending: return t("In attesa", "Pending")
        case .onDelivery: return t("In consegna", "On Delivery")
        case .delivered: return t("Consegnate", "Delivered")
        }
    }

    func statusLabel(_ status: StatusCategory) -> String {
        switch status {
        case .pending: return t("In transito / Attesa", "Pending / In Transit")
        case .onDelivery: return t("In consegna", "Out for Delivery")
        case .delivered: return t("Consegnato", "Delivered")
        case .exception: return t("Eccezione", "Exception")
        }
    }

    func statusShort(_ status: StatusCategory) -> String {
        switch status {
        case .pending: return t("In attesa", "Pending")
        case .onDelivery: return t("In consegna", "On Delivery")
        case .delivered: return t("Consegnato", "Delivered")
        case .exception: return t("Avviso", "Exception")
        }
    }

    // Progress steps
    var stepCreated: String { t("Registrato", "Created") }
    var stepTransit: String { t("Transito", "Transit") }
    var stepDelivery: String { t("Consegna", "Delivery") }
    var stepDelivered: String { t("Arrivato", "Delivered") }

    // Live Tracking
    var liveTrackingTitle: String { t("Live Tracking", "Live Tracking") }
    var courierUpdates: String { t("Aggiornamenti corriere", "Courier Status") }
    var noCoordinatesYet: String {
        t("Il corriere non ha ancora pubblicato coordinate geografiche reali",
          "The courier hasn't published real location coordinates yet")
    }
    var noShipmentSelectedTitle: String { t("Nessuna spedizione selezionata", "No Shipment Selected") }
    var noShipmentSelectedBody: String {
        t("Aggiungi una spedizione dalla Home o qui sotto per vedere mappa e stato in tempo reale.",
          "Add a shipment from Home or below to see its live map and status timeline.")
    }
    var noEventsYet: String {
        t("In attesa dei primi eventi dal corriere.", "Waiting for the first carrier events.")
    }
    var switchShipment: String { t("Cambia spedizione", "Switch Shipment") }
    var refreshing: String { t("Aggiornamento...", "Refreshing...") }
    var lastSync: String { t("Ultimo sync", "Last sync") }
    var collapseDrawer: String { t("Riduci", "Collapse") }
    var expandDrawer: String { t("Espandi", "Expand") }
    var originLabel: String { t("Origine", "Origin") }
    var latestLabel: String { t("Ultima posizione", "Latest Location") }

    // Add Shipment Sheet
    var trackingCodeLabel: String { t("Codice di tracking", "Tracking Number") }
    var trackingCodePlaceholder: String { t("Es. MR123456", "e.g. MR123456") }
    var nicknameLabel: String { t("Nome pacco (opzionale)", "Package Name (optional)") }
    var nicknamePlaceholder: String { t("Es. AirPods Pro, Ordine Amazon", "e.g. MacBook Pro, Amazon Order") }
    var courierCodeLabel: String { t("Corriere (opzionale)", "Courier (optional)") }
    var courierCodePlaceholder: String { t("Auto-rilevamento Ship24", "Auto-detect via Ship24") }
    var courierAutoDetect: String { t("Auto-rilevamento", "Auto-detect") }
    var courierCodeManualPlaceholder: String { t("Oppure inserisci il codice corriere", "Or enter a courier code") }
    var allCouriersAction: String { t("Tutti i corrieri", "All couriers") }
    var allCouriersTitle: String { t("Tutti i corrieri", "All couriers") }
    var searchCouriersPlaceholder: String { t("Cerca nome o codice", "Search name or code") }
    var couriersLoading: String { t("Caricamento corrieri...", "Loading couriers...") }
    var couriersLoadError: String { t("Impossibile caricare l'elenco corrieri. Riprova.", "Could not load the courier list. Try again.") }
    var retryAction: String { t("Riprova", "Retry") }
    var noCouriersMatch: String { t("Nessun corriere corrisponde alla ricerca", "No couriers match this search") }
    var selectedCourierLabel: String { t("Corriere selezionato", "Selected courier") }
    var refreshErrorTitle: String { t("Aggiornamento non riuscito", "Refresh failed") }
    var destinationPostCodeLabel: String { t("CAP di destinazione", "Destination Postal Code") }
    var destinationPostCodePlaceholder: String { t("Es. 00100", "e.g. 00100") }
    var destinationCountryLabel: String { t("Paese di destinazione", "Destination Country") }
    func requiredByCourier(_ courierName: String) -> String {
        t("Richiesto da \(courierName) per mostrare gli eventi di tracking.",
          "Required by \(courierName) to retrieve tracking events.")
    }
    var missingPostCodeError: String { t("Inserisci il CAP di destinazione richiesto dal corriere.", "Enter the destination postal code required by the courier.") }
    var missingCountryError: String { t("Seleziona il paese di destinazione richiesto dal corriere.", "Select the destination country required by the courier.") }
    var cancel: String { t("Annulla", "Cancel") }
    var trackNow: String { t("Traccia pacco", "Track package") }
    var trackingInProgress: String { t("Ricerca su Ship24...", "Querying Ship24...") }
    var invalidCodeError: String { t("Inserisci un codice di tracking valido (almeno 4 caratteri).", "Enter a valid tracking number (at least 4 characters).") }
    var capNeededBadge: String { t("Serve CAP", "CAP needed") }
    var updateAction: String { t("Aggiorna", "Update") }
    var updatingAction: String { t("Aggiornamento...", "Updating...") }
    func missingFieldsBanner(courier: String, needsPostCode: Bool, needsCountry: Bool) -> String {
        if needsPostCode && needsCountry {
            return t("\(courier) richiede CAP e paese di destinazione per sbloccare gli eventi di tracking.",
                     "\(courier) needs the destination postal code and country to unlock tracking events.")
        }
        if needsCountry {
            return t("\(courier) richiede il paese di destinazione per sbloccare gli eventi di tracking.",
                     "\(courier) needs the destination country to unlock tracking events.")
        }
        return t("\(courier) richiede il CAP di destinazione per sbloccare gli eventi di tracking.",
                 "\(courier) needs the destination postal code to unlock tracking events.")
    }
    var translateAction: String { t("Traduci", "Translate") }
    var originalAction: String { t("Originale", "Original") }
    var translatingAction: String { t("Traduzione...", "Translating...") }
    var timelineMode: String { t("Timeline", "Timeline") }
    var mapMode: String { t("Mappa", "Map") }
    var courierInfoLabel: String { t("Corriere", "Courier") }

    // Shipments Archive
    var allShipmentsTitle: String { t("Tutte le spedizioni", "All Shipments") }
    var deleteAction: String { t("Elimina", "Delete") }
    var deleteShipmentAction: String { t("Elimina spedizione", "Delete shipment") }
    var deleteShipmentTitle: String { t("Eliminare questa spedizione?", "Delete this shipment?") }
    func deleteShipmentMessage(_ title: String) -> String {
        t("Verrà rimossa solo \"\(title)\" da questo iPhone. Le altre spedizioni restano salvate.",
          "Only \"\(title)\" will be removed from this iPhone. Your other shipments stay saved.")
    }
    var openLiveAction: String { t("Apri Live", "Open Live") }
    var pullToRefreshHint: String { t("Trascina giù per aggiornare", "Pull down to refresh") }
    var eventsCountSuffix: String { t("eventi", "events") }

    // Notifications
    var notificationsTitle: String { t("Notifiche", "Notifications") }
    var noNotifications: String { t("Nessuna notifica ancora", "No notifications yet") }
    var noNotificationsBody: String {
        t("Qui compaiono solo aggiornamenti reali dopo un refresh: nuovo stato, nuovo evento, consegna o CAP mancante.",
          "Only real updates appear here after a refresh: a new status, a new event, a delivery, or a missing postal code.")
    }
    var markAllRead: String { t("Segna tutte come lette", "Mark all as read") }
    var clearNotifications: String { t("Svuota notifiche", "Clear notifications") }
    var unreadBadgeAccessibility: String { t("Notifiche non lette", "Unread notifications") }
    var done: String { t("Chiudi", "Done") }
    var notificationsSection: String { t("Notifiche", "Notifications") }
    var notificationsToggle: String { t("Notifiche aggiornamenti", "Update Notifications") }
    var sendTestNotification: String { t("Invia notifica di test", "Send test notification") }
    var sendingTestNotification: String { t("Invio notifica...", "Sending notification...") }
    var testNotificationSent: String { t("Notifica di test inviata. Controlla il banner iOS.", "Test notification sent. Check the iOS banner.") }
    var testNotificationFailed: String { t("Impossibile inviare la notifica. Controlla i permessi iOS.", "Could not send the notification. Check iOS permission.") }
    var testNotificationTitle: String { t("RelayTrack — notifica di test", "RelayTrack — test notification") }
    var testNotificationBody: String {
        t("Le notifiche locali funzionano su questo iPhone. Gli aggiornamenti reali arrivano dopo un refresh.",
          "Local notifications work on this iPhone. Real updates arrive after a refresh.")
    }
    var notificationsLocalNote: String {
        t("Gli aggiornamenti generano notifiche iOS locali quando l'app aggiorna le spedizioni (apertura, pull-to-refresh o refresh in background se iOS lo consente). Non serve un account Apple Developer a pagamento né un server APNs.",
          "Updates create local iOS notifications when the app refreshes shipments (on open, pull-to-refresh, or background refresh if iOS allows it). No paid Apple Developer account or APNs push server is required.")
    }
    var notificationsDeniedNote: String {
        t("Le notifiche sono disattivate in Impostazioni iOS. Apri Impostazioni per consentire banner e suoni.",
          "Notifications are turned off in iOS Settings. Open Settings to allow banners and sounds.")
    }
    var openIOSSettings: String { t("Apri Impostazioni iOS", "Open iOS Settings") }
    var notificationPermissionNeeded: String { t("Consenti le notifiche per ricevere banner e suoni.", "Allow notifications to receive banners and sounds.") }
    func notificationStatusTitle(_ shipment: String) -> String {
        t("Aggiornamento: \(shipment)", "Update: \(shipment)")
    }
    func notificationDeliveredTitle(_ shipment: String) -> String {
        t("Consegnato: \(shipment)", "Delivered: \(shipment)")
    }
    func notificationEventTitle(_ shipment: String) -> String {
        t("Nuovo evento: \(shipment)", "New event: \(shipment)")
    }
    func notificationMissingFieldsTitle(_ shipment: String) -> String {
        t("Serve CAP: \(shipment)", "Postal code needed: \(shipment)")
    }
    func notificationStatusBody(status: String, milestone: String?) -> String {
        if let milestone, !milestone.isEmpty {
            return t("Nuovo stato: \(status) · \(milestone)", "New status: \(status) · \(milestone)")
        }
        return t("Nuovo stato: \(status)", "New status: \(status)")
    }
    var notificationEventFallbackBody: String { t("Il corriere ha pubblicato un nuovo evento di tracking.", "The courier published a new tracking event.") }
    var notificationMissingFieldsBody: String {
        t("Il corriere richiede CAP o paese di destinazione per mostrare gli eventi.",
          "The courier needs the destination postal code or country to show tracking events.")
    }

    // Profile & Settings
    var profileTitle: String { t("Profilo e Impostazioni", "Profile & Settings") }
    var localProfileSection: String { t("Profilo locale", "Local Profile") }
    var nameLabel: String { t("Nome", "Name") }
    var locationLabel: String { t("Città / Paese", "City / Country") }
    var preferencesSection: String { t("Preferenze", "Preferences") }
    var languageLabel: String { t("Lingua app", "App Language") }
    var backendSection: String { t("Connessione Backend", "Backend Connection") }
    var backendURLLabel: String { t("URL backend", "Backend URL") }
    var backendHint: String {
        t("Backend cloud RelayTrack su Cloudflare Workers: funziona ovunque in 4G/5G senza PC.",
          "RelayTrack cloud backend on Cloudflare Workers: works anywhere on 4G/5G without a PC.")
    }
    var testConnection: String { t("Test Connessione", "Test Connection") }
    var testingConnection: String { t("Verifica in corso...", "Testing...") }
    var resetDefaultURL: String { t("Ripristina URL predefinito", "Reset Default URL") }
    var ship24Ready: String { t("Ship24 attivo", "Ship24 Ready") }
    var ship24Missing: String { t("Chiave Ship24 mancante", "Ship24 Key Missing") }
    var appSection: String { t("Applicazione", "Application") }
    var resetOnboarding: String { t("Rivedi schermata iniziale", "Replay Onboarding") }
    var clearAllShipments: String { t("Svuota elenco locale", "Clear Local Shipments") }
    var clearConfirmTitle: String { t("Eliminare tutte le spedizioni?", "Delete all local shipments?") }
    var clearConfirmMessage: String { t("Questa azione rimuove solo i dati salvati sul telefono.", "This only removes locally stored shipments on this iPhone.") }
    var versionLabel: String { t("Versione", "Version") }
    var nativeBadge: String { t("100% SwiftUI Nativo • Liquid Glass", "100% Native SwiftUI • Liquid Glass") }
}
