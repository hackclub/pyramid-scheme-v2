import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="poster-mini-map"
export default class extends Controller {
  static values = { 
    lat: Number, 
    lng: Number, 
    location: String 
  }

  connect() {
    this.initializeMap()
  }

  initializeMap() {
    // Create the map
    this.map = L.map(this.element, {
      zoomControl: false,
      dragging: false,
      touchZoom: false,
      doubleClickZoom: false,
      scrollWheelZoom: false,
      boxZoom: false,
      keyboard: false,
      tap: false,
      attributionControl: false
    }).setView([this.latValue, this.lngValue], 16)

    // Use CartoDB Positron for clean light theme (same as main map)
    L.tileLayer('https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png', {
      attribution: '',
      subdomains: 'abcd',
      maxZoom: 19,
      detectRetina: true
    }).addTo(this.map)

    // Add simple marker pin
    L.marker([this.latValue, this.lngValue]).addTo(this.map)

    // Fit map to show marker with some padding
    setTimeout(() => {
      this.map.invalidateSize()
    }, 100)
  }

  disconnect() {
    if (this.map) {
      this.map.remove()
    }
  }
}
