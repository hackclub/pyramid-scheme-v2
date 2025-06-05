import { Controller } from "@hotwired/stimulus"

// Simple poster upload with required location
export default class extends Controller {
  static targets = ["latitude", "longitude", "fileInput", "preview", "submitButton", "offlineQueue"]
  static values = { offlineKey: String }

  connect() {
    this.hasLocation = false
    this.hasImage = false
    this.isOnline = navigator.onLine

    // Check if page is cached and show status
    this.checkCacheStatus()
    
    // Show offline status if offline
    this.updateConnectionStatus()

    // Get location immediately (required)
    this.getLocation()
    
    // Set up event listeners
    this.fileInputTarget.addEventListener('change', this.handleFileSelect.bind(this))
    this.setupCameraButton()
    this.setupOfflineHandling()
    this.updateStatus()
  }

  // Get user's current location (required for verification)
  getLocation() {
    if (!navigator.geolocation) {
      this.showLocationError('Location access required but not supported by browser')
      return
    }

    navigator.geolocation.getCurrentPosition(
      (position) => {
        this.latitudeTarget.value = position.coords.latitude
        this.longitudeTarget.value = position.coords.longitude
        this.hasLocation = true
        this.updateStatus()
      },
      (error) => {
        this.showLocationError(this.getLocationErrorMessage(error))
      },
      {
        enableHighAccuracy: true,
        timeout: 10000,
        maximumAge: 60000
      }
    )
  }

  showLocationError(message) {
    const locationStatus = document.getElementById('location-status')
    locationStatus.classList.remove('hidden')
    locationStatus.innerHTML = `
      <div class="bg-red-50 border border-red-200 rounded-lg p-4">
        <div class="flex items-center">
          <span class="text-red-600 mr-3">⚠️</span>
          <div>
            <span class="text-red-800 font-medium">Location required</span>
            <p class="text-red-700 text-sm mt-1">${message}</p>
            <button onclick="window.location.reload()" 
                    class="mt-2 text-sm bg-red-600 text-white px-3 py-1 rounded hover:bg-red-700">
              Try Again
            </button>
          </div>
        </div>
      </div>
    `
  }

  getLocationErrorMessage(error) {
    switch(error.code) {
      case error.PERMISSION_DENIED:
        return "Please allow location access and refresh the page"
      case error.POSITION_UNAVAILABLE:
        return "Location unavailable. Please try again"
      case error.TIMEOUT:
        return "Location request timed out. Please try again"
      default:
        return "Location error. Please try again"
    }
  }

  // Set up camera button
  setupCameraButton() {
    const cameraButton = document.getElementById('camera-button')
    cameraButton.addEventListener('click', () => {
      this.fileInputTarget.click()
    })
  }

  // Handle file selection
  handleFileSelect(event) {
    const file = event.target.files[0]
    if (!file) return

    // Validate file
    if (!file.type.startsWith('image/')) {
      alert('Please select an image file')
      return
    }

    if (file.size > 10 * 1024 * 1024) {
      alert('Image must be smaller than 10MB')
      return
    }

    this.hasImage = true
    this.showImagePreview(file)
    this.updateStatus()
  }

  // Show image preview
  showImagePreview(file) {
    const reader = new FileReader()
    reader.onload = (e) => {
      const previewImage = document.getElementById('preview-image')
      previewImage.src = e.target.result
      this.previewTarget.classList.remove('hidden')
    }
    reader.readAsDataURL(file)
  }

  // Update status and enable/disable submit
  updateStatus() {
    const statusText = document.getElementById('status-text')
    const isValid = this.hasLocation && this.hasImage

    this.submitButtonTarget.disabled = !isValid
    
    if (isValid) {
      statusText.textContent = "Ready to upload! 🎫"
      this.submitButtonTarget.classList.remove('opacity-50', 'cursor-not-allowed')
    } else if (this.hasLocation && !this.hasImage) {
      statusText.textContent = "📸 Please take or choose a photo"
    } else if (!this.hasLocation && this.hasImage) {
      statusText.textContent = "📍 Getting location..."
    } else {
      statusText.textContent = "📍 Getting location and 📸 waiting for photo..."
    }
  }

  // Set up offline handling
  setupOfflineHandling() {
    window.addEventListener('online', () => {
      this.isOnline = true
      this.updateConnectionStatus()
      this.processOfflineQueue()
    })

    window.addEventListener('offline', () => {
      this.isOnline = false
      this.updateConnectionStatus()
    })

    this.element.addEventListener('submit', this.handleSubmit.bind(this))
  }

  // Check if page is cached (works offline)
  async checkCacheStatus() {
    if ('caches' in window) {
      try {
        const cache = await caches.open('pyramid-scheme-v1')
        const cachedResponse = await cache.match(window.location.pathname)
        if (cachedResponse) {
          document.getElementById('cached-status').classList.remove('hidden')
          
          // Auto-hide after 3 seconds
          setTimeout(() => {
            document.getElementById('cached-status').classList.add('hidden')
          }, 3000)
        }
      } catch (error) {
        console.log('Cache check failed:', error)
      }
    }
  }

  // Update connection status display
  updateConnectionStatus() {
    const offlineStatus = document.getElementById('offline-status')
    
    if (this.isOnline) {
      offlineStatus.classList.add('hidden')
      if (this.hasOfflineQueueTarget) {
        this.offlineQueueTarget.classList.add('hidden')
      }
    } else {
      offlineStatus.classList.remove('hidden')
      if (this.hasOfflineQueueTarget) {
        this.offlineQueueTarget.classList.remove('hidden')
      }
    }
  }

  // Handle form submission
  async handleSubmit(event) {
    if (!this.isOnline) {
      event.preventDefault()
      await this.queueForOffline()
      return false
    }

    // Let normal submission proceed when online
    this.submitButtonTarget.textContent = "Uploading... 📤"
    this.submitButtonTarget.disabled = true
  }

  // Queue for offline upload
  async queueForOffline() {
    const formData = new FormData(this.element)
    
    const uploadData = {
      latitude: formData.get('poster[latitude]'),
      longitude: formData.get('poster[longitude]'),
      timestamp: Date.now()
    }

    // Store image as base64
    const file = this.fileInputTarget.files[0]
    if (file) {
      uploadData.image_data = await this.fileToBase64(file)
      uploadData.image_name = file.name
      uploadData.image_type = file.type
    }

    const queue = this.getOfflineQueue()
    queue.push(uploadData)
    localStorage.setItem(this.offlineKeyValue, JSON.stringify(queue))

    this.showSuccessMessage("Poster queued for upload! 📤")
  }

  // Process offline queue
  async processOfflineQueue() {
    const queue = this.getOfflineQueue()
    if (queue.length === 0) return

    for (const uploadData of queue) {
      try {
        await this.submitOfflineUpload(uploadData)
      } catch (error) {
        console.error('Failed to submit offline upload:', error)
        return
      }
    }

    localStorage.removeItem(this.offlineKeyValue)
    this.showSuccessMessage("Offline uploads synced! ✅")
  }

  // Submit offline upload
  async submitOfflineUpload(uploadData) {
    const formData = new FormData()
    formData.append('poster[latitude]', uploadData.latitude)
    formData.append('poster[longitude]', uploadData.longitude)

    if (uploadData.image_data) {
      const blob = this.base64ToBlob(uploadData.image_data, uploadData.image_type)
      formData.append('poster[image]', blob, uploadData.image_name)
    }

    const response = await fetch('/posters', {
      method: 'POST',
      body: formData,
      headers: {
        'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]').content
      }
    })

    if (!response.ok) {
      throw new Error('Upload failed')
    }
  }

  // Helper methods
  getOfflineQueue() {
    const stored = localStorage.getItem(this.offlineKeyValue)
    return stored ? JSON.parse(stored) : []
  }

  async fileToBase64(file) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader()
      reader.onload = () => resolve(reader.result)
      reader.onerror = reject
      reader.readAsDataURL(file)
    })
  }

  base64ToBlob(base64, contentType) {
    const byteCharacters = atob(base64.split(',')[1])
    const byteNumbers = new Array(byteCharacters.length)
    for (let i = 0; i < byteCharacters.length; i++) {
      byteNumbers[i] = byteCharacters.charCodeAt(i)
    }
    const byteArray = new Uint8Array(byteNumbers)
    return new Blob([byteArray], { type: contentType })
  }

  showSuccessMessage(message) {
    const div = document.createElement('div')
    div.className = 'fixed top-4 right-4 bg-green-600 text-white p-4 rounded-lg shadow-lg z-50'
    div.innerHTML = `
      <div class="flex items-center">
        <span class="mr-2">✓</span>
        <span>${message}</span>
      </div>
    `
    document.body.appendChild(div)

    setTimeout(() => div.remove(), 5000)
  }
}
