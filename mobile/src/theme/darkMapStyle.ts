// Stile mappa scuro (usato da Google Maps su Android; su iOS Apple Maps usa userInterfaceStyle="dark").
export const darkMapStyle = [
  { elementType: 'geometry', stylers: [{ color: '#1b1b1d' }] },
  { elementType: 'labels.text.fill', stylers: [{ color: '#8a8a8f' }] },
  { elementType: 'labels.text.stroke', stylers: [{ color: '#1b1b1d' }] },
  { featureType: 'administrative', elementType: 'geometry', stylers: [{ color: '#3a3a3f' }] },
  { featureType: 'poi', elementType: 'geometry', stylers: [{ color: '#222225' }] },
  { featureType: 'poi', elementType: 'labels.text.fill', stylers: [{ color: '#6f6f74' }] },
  { featureType: 'poi.park', elementType: 'geometry', stylers: [{ color: '#1f2420' }] },
  { featureType: 'road', elementType: 'geometry', stylers: [{ color: '#2c2c30' }] },
  { featureType: 'road', elementType: 'geometry.stroke', stylers: [{ color: '#232326' }] },
  { featureType: 'road', elementType: 'labels.text.fill', stylers: [{ color: '#9a9a9f' }] },
  { featureType: 'road.highway', elementType: 'geometry', stylers: [{ color: '#3a3a3f' }] },
  { featureType: 'transit', elementType: 'geometry', stylers: [{ color: '#242428' }] },
  { featureType: 'water', elementType: 'geometry', stylers: [{ color: '#0e0e10' }] },
  { featureType: 'water', elementType: 'labels.text.fill', stylers: [{ color: '#4a4a4f' }] },
];
