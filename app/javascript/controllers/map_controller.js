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
    this.loadScanData()
  }

  initializeMap() {
    const lat = this.centerLatValue || 39.8283
    const lng = this.centerLngValue || -98.5795
    const zoom = this.zoomValue || 4

    this.map = L.map(this.element).setView([lat, lng], zoom)
    
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '© OpenStreetMap contributors',
      maxZoom: 18
    }).addTo(this.map)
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
        const marker = L.marker([scan.latitude, scan.longitude]).addTo(this.map)
        
        // Check if this is a user dashboard map or general map
        const isUserDashboard = this.element.id === 'user-scan-map'
        const popupContent = isUserDashboard ? `
          <div style="min-width: 200px;">
            <h4 style="margin: 0 0 10px 0; color: #9C27B0;">🔗 Referral Visit</h4>
            <p style="margin: 5px 0;"><strong>📍 Location:</strong> ${scan.location}</p>
            <p style="margin: 5px 0;"><strong>📱 Device:</strong> ${scan.device}</p>
            <p style="margin: 5px 0;"><strong>🕒 Time:</strong> ${scan.time_ago} ago</p>
          </div>
        ` : `
          <div style="min-width: 200px;">
            <h4 style="margin: 0 0 10px 0; color: #9C27B0;">👤 ${scan.username}</h4>
            <p style="margin: 5px 0;"><strong>📍 Location:</strong> ${scan.location}</p>
            <p style="margin: 5px 0;"><strong>📱 Device:</strong> ${scan.device}</p>
            <p style="margin: 5px 0;"><strong>🕒 Time:</strong> ${scan.time_ago} ago</p>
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
