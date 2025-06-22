import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { 
    centerLat: Number,
    centerLng: Number,
    zoom: Number,
    posterId: String,
    nearbyPosters: Array,
    targetPoster: Object
  }

  connect() {
    this.initializeMap()
    this.displayPosters()
  }

  initializeMap() {
    const lat = this.centerLatValue || 39.8283
    const lng = this.centerLngValue || -98.5795
    const zoom = this.zoomValue || 15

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

  displayPosters() {
    const nearbyPosters = this.hasNearbyPostersValue ? this.nearbyPostersValue : []
    const targetPoster = this.hasTargetPosterValue ? this.targetPosterValue : null
    
    // Debug logging
    console.log('Nearby posters data:', nearbyPosters)
    console.log('Target poster data:', targetPoster)
    // Add the target poster (the one being viewed) with a special icon
    if (targetPoster) {
      const targetIcon = L.divIcon({
        html: '<div class="bg-purple-600 w-12 h-12 rounded-full border-4 border-white shadow-xl flex items-center justify-center"><div class="bg-white w-4 h-4 rounded-full"></div></div>',
        className: 'target-poster-marker',
        iconSize: [48, 48],
        iconAnchor: [24, 24]
      })
      
      const targetMarker = L.marker([this.centerLatValue, this.centerLngValue], { 
        icon: targetIcon,
        zIndexOffset: 1000
      }).addTo(this.map)
      
      const targetPopupContent = `
        <div class="min-w-48 p-3 bg-white rounded-lg shadow-lg">
          <h4 class="text-lg font-semibold text-purple-600 mb-2 flex items-center">
            📋 <span class="ml-1">@${targetPoster.username}'s Poster</span>
          </h4>
          <div class="space-y-1 text-sm text-gray-700">
            <p><strong>📊 Status:</strong> ${this.getStatusEmoji(targetPoster.status)} ${this.getStatusText(targetPoster.status)}</p>
            <p><strong>📍 Location:</strong> ${targetPoster.location}</p>
            <p><strong>🔗 Scans:</strong> ${targetPoster.scan_count}</p>
            <p><strong>📅 Posted:</strong> ${new Date(targetPoster.created_at).toLocaleDateString()}</p>
          </div>
        </div>
      `
      targetMarker.bindPopup(targetPopupContent)
    }

    // Add nearby posters with color-coded markers
    nearbyPosters.forEach(poster => {
      if (poster.latitude && poster.longitude) {
        const { markerColor, headerColor, statusText, statusEmoji } = this.getStatusStyling(poster.status)
        
        const nearbyIcon = L.divIcon({
          html: `<div class="${markerColor} w-6 h-6 rounded-full border-3 border-white shadow-lg flex items-center justify-center"><div class="bg-white w-2 h-2 rounded-full"></div></div>`,
          className: 'nearby-poster-marker',
          iconSize: [24, 24],
          iconAnchor: [12, 12]
        })
        
        const marker = L.marker([poster.latitude, poster.longitude], { icon: nearbyIcon }).addTo(this.map)
        
        const popupContent = `
          <div class="min-w-48 p-3 bg-white rounded-lg shadow-lg">
            <h4 class="text-lg font-semibold ${headerColor} mb-2 flex items-center">
              📋 <span class="ml-1">@${poster.username}'s Poster</span>
            </h4>
            <div class="space-y-1 text-sm text-gray-700">
              <p><strong>📊 Status:</strong> ${statusEmoji} ${statusText}</p>
              <p><strong>📍 Location:</strong> ${poster.location}</p>
              <p><strong>🔗 Scans:</strong> ${poster.scan_count}</p>
              <p><strong>📅 Posted:</strong> ${new Date(poster.created_at).toLocaleDateString()}</p>
            </div>
          </div>
        `
        marker.bindPopup(popupContent)
      }
    })
  }

  getStatusStyling(status) {
    switch(status) {
      case 'approved':
        return {
          markerColor: 'bg-green-600',
          headerColor: 'text-green-600',
          statusText: 'Approved',
          statusEmoji: '✅'
        }
      case 'pending':
        return {
          markerColor: 'bg-amber-500',
          headerColor: 'text-amber-600',
          statusText: 'Pending Review',
          statusEmoji: '⏳'
        }
      case 'rejected':
        return {
          markerColor: 'bg-red-600',
          headerColor: 'text-red-600',
          statusText: 'Rejected',
          statusEmoji: '❌'
        }
      default:
        return {
          markerColor: 'bg-gray-500',
          headerColor: 'text-gray-600',
          statusText: 'Unknown',
          statusEmoji: '❓'
        }
    }
  }

  getStatusText(status) {
    const styling = this.getStatusStyling(status)
    return styling.statusText
  }

  getStatusEmoji(status) {
    const styling = this.getStatusStyling(status)
    return styling.statusEmoji
  }

  addSingleMarker() {
    // Fallback to single marker if nearby posters fail to load
    const posterIcon = L.divIcon({
      html: '<div class="bg-purple-600 w-12 h-12 rounded-full border-4 border-white shadow-xl flex items-center justify-center"><div class="bg-white w-4 h-4 rounded-full"></div></div>',
      className: 'poster-marker',
      iconSize: [48, 48],
      iconAnchor: [24, 24]
    })
    
    L.marker([this.centerLatValue, this.centerLngValue], { 
      icon: posterIcon,
      zIndexOffset: 1000
    }).addTo(this.map)
  }

  disconnect() {
    if (this.map) {
      this.map.remove()
    }
  }
}
