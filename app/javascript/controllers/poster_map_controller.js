import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { 
    mapDataUrl: String,
    centerLat: Number,
    centerLng: Number,
    zoom: Number
  }

  connect() {
    this.initializeMap()
    this.loadPosterData()
  }

  initializeMap() {
    const lat = this.centerLatValue || 39.8283
    const lng = this.centerLngValue || -98.5795
    const zoom = this.zoomValue || 2

    this.map = L.map(this.element, {
      attributionControl: false,
      zoomControl: true
    }).setView([lat, lng], zoom)
    
    // Use CartoDB Positron for clean light theme (same as existing maps)
    L.tileLayer('https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png', {
      attribution: '',
      subdomains: 'abcd',
      maxZoom: 19,
      detectRetina: true
    }).addTo(this.map)

    // Store markers for clustering later
    this.markers = []
  }

  loadPosterData() {
    if (!this.hasMapDataUrlValue) {
      this.showNoDataMessage()
      return
    }

    this.showLoadingIndicator()

    fetch(this.mapDataUrlValue)
      .then(response => response.json())
      .then(posters => {
        this.hideLoadingIndicator()
        if (posters.length === 0) {
          this.showNoDataMessage()
        } else {
          this.displayPosters(posters)
        }
      })
      .catch(error => {
        console.error('Error loading poster data:', error)
        this.hideLoadingIndicator()
        this.showErrorMessage()
      })
  }

  displayPosters(posters) {
    const markers = []
    
    posters.forEach(poster => {
      if (poster.latitude && poster.longitude) {
        const marker = this.createPosterMarker(poster)
        marker.addTo(this.map)
        markers.push(marker)
        this.markers.push(marker)
      }
    })

    // Fit map to show all markers if there are any
    if (markers.length > 0) {
      const group = new L.featureGroup(markers)
      this.map.fitBounds(group.getBounds().pad(0.05))
    }

    // Update stats counter
    this.updateStatsCounter(posters.length)
  }

  createPosterMarker(poster) {
    // Create poster thumbnail marker
    const markerHtml = `
      <div class="poster-marker relative group cursor-pointer">
        <div class="w-12 h-12 rounded-full border-3 border-white shadow-lg overflow-hidden bg-gray-200 hover:scale-110 transition-transform duration-200">
          ${poster.thumbnail_url ? 
            `<img src="${poster.thumbnail_url}" alt="Poster" class="w-full h-full object-cover">` :
            `<div class="w-full h-full flex items-center justify-center text-xl">📋</div>`
          }
        </div>
        ${poster.scan_count > 0 ? 
          `<div class="absolute -top-1 -right-1 bg-green-500 text-white text-xs rounded-full w-5 h-5 flex items-center justify-center font-bold">${poster.scan_count}</div>` :
          ''
        }
      </div>
    `
    
    const posterIcon = L.divIcon({
      html: markerHtml,
      className: 'poster-map-marker',
      iconSize: [48, 48],
      iconAnchor: [24, 24]
    })
    
    const marker = L.marker([poster.latitude, poster.longitude], { icon: posterIcon })
    
    // Create detailed popup
    const popupContent = this.createPopupContent(poster)
    marker.bindPopup(popupContent, {
      maxWidth: 300,
      className: 'poster-popup'
    })

    return marker
  }

  createPopupContent(poster) {
    return `
      <div class="poster-popup-content p-4 bg-white rounded-lg">
        <div class="flex items-start space-x-3 mb-3">
          <div class="w-16 h-16 rounded-lg overflow-hidden bg-gray-200 flex-shrink-0">
            ${poster.thumbnail_url ? 
              `<img src="${poster.thumbnail_url}" alt="Poster" class="w-full h-full object-cover">` :
              `<div class="w-full h-full flex items-center justify-center text-2xl">📋</div>`
            }
          </div>
          <div class="flex-1 min-w-0">
            <h4 class="font-semibold text-gray-900 mb-1">📍 Poster Location</h4>
            <p class="text-sm text-gray-600 mb-1">${poster.location}</p>
            <p class="text-xs text-gray-500">${poster.time_ago} ago</p>
          </div>
        </div>
        
        ${poster.scan_count > 0 ? 
          `<div class="flex items-center justify-between p-2 bg-green-50 rounded-lg mb-3">
            <span class="text-sm text-green-700">🔥 This poster is getting scanned!</span>
            <span class="font-bold text-green-600">${poster.scan_count} scan${poster.scan_count === 1 ? '' : 's'}</span>
          </div>` :
          `<div class="p-2 bg-blue-50 rounded-lg mb-3">
            <span class="text-sm text-blue-700">📊 New poster - be the first to scan!</span>
          </div>`
        }
        
        <div class="flex justify-center">
          <button onclick="window.open('${poster.full_image_url}', '_blank')" 
                  class="bg-blue-600 hover:bg-blue-700 text-white text-sm font-medium px-4 py-2 rounded-lg transition-colors">
            🖼️ View Full Image
          </button>
        </div>
      </div>
    `
  }

  updateStatsCounter(count) {
    const counter = document.querySelector('[data-poster-count]')
    if (counter) {
      counter.textContent = count
    }
  }

  showLoadingIndicator() {
    const overlay = document.createElement('div')
    overlay.className = 'map-loading-overlay'
    overlay.innerHTML = `
      <div class="absolute inset-0 bg-white bg-opacity-90 flex items-center justify-center z-50">
        <div class="text-center">
          <div class="animate-spin w-8 h-8 border-4 border-blue-500 border-t-transparent rounded-full mx-auto mb-3"></div>
          <p class="text-gray-600">Loading posters from around the world...</p>
        </div>
      </div>
    `
    this.element.style.position = 'relative'
    this.element.appendChild(overlay)
  }

  hideLoadingIndicator() {
    const overlay = this.element.querySelector('.map-loading-overlay')
    if (overlay) {
      overlay.remove()
    }
  }

  showNoDataMessage() {
    const messageDiv = document.createElement('div')
    messageDiv.className = 'map-no-data-message'
    messageDiv.innerHTML = `
      <div class="absolute inset-0 flex items-center justify-center z-50">
        <div class="text-center p-8 bg-white bg-opacity-95 rounded-lg shadow-lg">
          <div class="text-6xl mb-4">🌍</div>
          <h3 class="text-xl font-semibold text-gray-900 mb-2">No posters yet!</h3>
          <p class="text-gray-600 mb-4">Be the first to put up a poster and add a pin to the map!</p>
          <button onclick="window.open('/posters/new', '_blank')" 
                  class="bg-green-600 hover:bg-green-700 text-white font-medium px-6 py-2 rounded-lg transition-colors">
            📸 Upload First Poster
          </button>
        </div>
      </div>
    `
    this.element.style.position = 'relative'
    this.element.appendChild(messageDiv)
  }

  showErrorMessage() {
    const messageDiv = document.createElement('div')
    messageDiv.className = 'map-error-message'
    messageDiv.innerHTML = `
      <div class="absolute inset-0 flex items-center justify-center z-50">
        <div class="text-center p-8 bg-white bg-opacity-95 rounded-lg shadow-lg">
          <div class="text-4xl mb-4">⚠️</div>
          <h3 class="text-lg font-semibold text-gray-900 mb-2">Unable to load poster data</h3>
          <p class="text-gray-600 mb-4">Please refresh the page to try again.</p>
          <button onclick="window.location.reload()" 
                  class="bg-blue-600 hover:bg-blue-700 text-white font-medium px-4 py-2 rounded-lg transition-colors">
            🔄 Refresh
          </button>
        </div>
      </div>
    `
    this.element.style.position = 'relative'
    this.element.appendChild(messageDiv)
  }

  disconnect() {
    if (this.map) {
      this.map.remove()
    }
  }
}
