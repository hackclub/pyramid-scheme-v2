import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { 
    scanDataUrl: String,
    centerLat: Number,
    centerLng: Number,
    zoom: Number
  }

  connect() {
    this.initializeMap()
    if (this.hasScanDataUrlValue) {
      this.loadScanData()
    } else {
      this.addStaticMarker()
    }
  }

  initializeMap() {
    const lat = this.centerLatValue || 39.8283
    const lng = this.centerLngValue || -98.5795
    const zoom = this.zoomValue || 4

    this.map = L.map(this.element, {
      attributionControl: false
    }).setView([lat, lng], zoom)
    
    // Use CartoDB Positron for clean light theme
    L.tileLayer('https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png', {
      attribution: '',
      subdomains: 'abcd',
      maxZoom: 19,
      detectRetina: true
    }).addTo(this.map)
  }

  addStaticMarker() {
    if (this.centerLatValue && this.centerLngValue) {
      // Create custom icon for poster location
      const posterIcon = L.divIcon({
        html: '<div class="bg-green-500 w-4 h-4 rounded-full border-2 border-white shadow-lg flex items-center justify-center"><span class="text-white text-xs">📋</span></div>',
        className: 'poster-marker',
        iconSize: [16, 16],
        iconAnchor: [8, 8]
      })
      
      const marker = L.marker([this.centerLatValue, this.centerLngValue], { icon: posterIcon }).addTo(this.map)
      
      const popupContent = `
        <div class="min-w-48 p-3 bg-white rounded-lg shadow-lg">
          <h4 class="text-lg font-semibold text-green-600 mb-2 flex items-center">
            📋 <span class="ml-1">Poster Location</span>
          </h4>
          <div class="space-y-1 text-sm text-gray-700">
            <p><strong>📍 Coordinates:</strong> ${this.centerLatValue.toFixed(4)}, ${this.centerLngValue.toFixed(4)}</p>
            <p><strong>📱 Type:</strong> Indoor poster photo</p>
          </div>
        </div>
      `
      marker.bindPopup(popupContent)
    }
  }

  loadScanData() {
    fetch(this.scanDataUrlValue)
      .then(response => response.json())
      .then(scans => {
        if (scans.length === 0) {
          this.showNoDataMessage()
        } else {
          this.displayScans(scans)
        }
      })
      .catch(error => {
        console.error('Error loading scan data:', error)
      })
  }

  showNoDataMessage() {
    const messageDiv = document.createElement('div')
    messageDiv.style.cssText = `
      position: absolute; 
      top: 50%; 
      left: 50%; 
      transform: translate(-50%, -50%);
      background: rgba(255,255,255,0.9);
      padding: 20px;
      border-radius: 8px;
      text-align: center;
      z-index: 1000;
      font-weight: bold;
      color: #666;
    `
    
    // Check if this is a user dashboard map or general map
    const isUserDashboard = this.element.id === 'user-scan-map'
    const message = isUserDashboard 
      ? 'No scans with location data yet.<br>Share your referral link to get started!'
      : 'No scans with location data yet.<br>Start sharing referral links!'
    
    messageDiv.innerHTML = message
    this.element.style.position = 'relative'
    this.element.appendChild(messageDiv)
  }

  displayScans(scans) {
    scans.forEach(scan => {
      if (scan.latitude && scan.longitude) {
        // Create custom icon for better visibility on dark map
        const customIcon = L.divIcon({
          html: '<div class="bg-purple-500 w-3 h-3 rounded-full border-2 border-white shadow-lg"></div>',
          className: 'custom-marker',
          iconSize: [12, 12],
          iconAnchor: [6, 6]
        })
        
        const marker = L.marker([scan.latitude, scan.longitude], { icon: customIcon }).addTo(this.map)
        
        // Check if this is a user dashboard map or general map
        const isUserDashboard = this.element.id === 'user-scan-map'
        const popupContent = isUserDashboard ? `
          <div class="min-w-48 p-3 bg-white rounded-lg shadow-lg">
            <h4 class="text-lg font-semibold text-purple-600 mb-2 flex items-center">
              🔗 <span class="ml-1">Someone clicked your link!</span>
            </h4>
            <div class="space-y-1 text-sm text-gray-700">
              <p><strong>Clicker location:</strong> ${scan.location}</p>
              <p><strong>Device:</strong> ${scan.device}</p>
              <p><strong>Time:</strong> ${scan.time_ago} ago</p>
            </div>
          </div>
        ` : `
          <div class="min-w-48 p-3 bg-white rounded-lg shadow-lg">
            <h4 class="text-lg font-semibold text-purple-600 mb-2 flex items-center">
              🔗 <span class="ml-1">Someone clicked ${scan.username}'s link!</span>
            </h4>
            <div class="space-y-1 text-sm text-gray-700">
              <p><strong>Clicker location:</strong> ${scan.location}</p>
              <p><strong>Device:</strong> ${scan.device}</p>
              <p><strong>Time:</strong> ${scan.time_ago} ago</p>
            </div>
          </div>
        `
        marker.bindPopup(popupContent)
      }
    })

    // Fit map to show all markers if there are any
    if (scans.some(scan => scan.latitude && scan.longitude)) {
      const group = new L.featureGroup(Object.values(this.map._layers))
      if (Object.keys(this.map._layers).length > 1) { // More than just the tile layer
        this.map.fitBounds(group.getBounds().pad(0.1))
      }
    }
  }

  disconnect() {
    if (this.map) {
      this.map.remove()
    }
  }
}
