import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="poster-upload"
export default class extends Controller {
  static targets = ["latitude", "longitude", "fileInput", "preview", "submitButton", "offlineQueue"]
  static values = { offlineKey: String }

  connect() {
    this.hasLocation = false
    this.hasImage = false
    this.isOnline = navigator.onLine

    // Get location immediately
    this.getLocation()
    
    // Set up event listeners
    this.fileInputTarget.addEventListener('change', this.handleFileSelect.bind(this))
    this.setupCameraButton()
    this.setupOfflineHandling()
    this.checkFormValidity()
  }

  // Get user's current location (required)
  getLocation() {
    const locationStatus = document.getElementById('location-status')
    
    if (!navigator.geolocation) {
      this.showLocationError('Geolocation is not supported by this browser.')
      return
    }

    navigator.geolocation.getCurrentPosition(
      (position) => {
        this.latitudeTarget.value = position.coords.latitude
        this.longitudeTarget.value = position.coords.longitude
        this.hasLocation = true
        
        locationStatus.innerHTML = `
          <div class="bg-green-50 border border-green-200 rounded-lg p-4">
            <div class="flex items-center">
              <span class="text-green-600 mr-3">✓</span>
              <span class="text-green-800">Location captured successfully!</span>
            </div>
          </div>
        `
        
        this.checkFormValidity()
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
    locationStatus.innerHTML = `
      <div class="bg-red-50 border border-red-200 rounded-lg p-4">
        <div class="flex items-center">
          <span class="text-red-600 mr-3">⚠️</span>
          <div>
            <span class="text-red-800 font-medium">Location access required</span>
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
        return "You denied the request for location access. Please enable location access and refresh the page."
      case error.POSITION_UNAVAILABLE:
        return "Location information is unavailable. Please try again."
      case error.TIMEOUT:
        return "The request to get user location timed out. Please try again."
      default:
        return "An unknown error occurred while retrieving location."
    }
  }

  // Set up camera functionality
  setupCameraButton() {
    const cameraButton = document.getElementById('camera-button')
    
    // Hide camera button on desktop
    if (!this.isMobileDevice()) {
      cameraButton.style.display = 'none'
      return
    }

    cameraButton.addEventListener('click', () => {
      // On mobile, this will trigger the camera
      this.fileInputTarget.click()
    })
  }

  // Handle file selection (from camera or file picker)
  handleFileSelect(event) {
    const file = event.target.files[0]
    if (!file) return

    // Validate file type
    if (!file.type.startsWith('image/')) {
      alert('Please select an image file')
      return
    }

    // Validate file size (10MB limit)
    if (file.size > 10 * 1024 * 1024) {
      alert('Image must be smaller than 10MB')
      return
    }

    this.hasImage = true
    this.showImagePreview(file)
    this.checkFormValidity()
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

  // Check if form is valid and enable/disable submit
  checkFormValidity() {
    const isValid = this.hasLocation && this.hasImage
    this.submitButtonTarget.disabled = !isValid
    
    if (isValid) {
      this.submitButtonTarget.textContent = "Upload Poster & Earn Ticket! 🎫"
      this.submitButtonTarget.classList.remove('opacity-50', 'cursor-not-allowed')
    }
  }

  // Set up offline handling
  setupOfflineHandling() {
    window.addEventListener('online', () => {
      this.isOnline = true
      this.offlineQueueTarget.classList.add('hidden')
      this.processOfflineQueue()
    })

    window.addEventListener('offline', () => {
      this.isOnline = false
      this.offlineQueueTarget.classList.remove('hidden')
    })

    // Override form submission for offline handling
    this.element.addEventListener('submit', this.handleSubmit.bind(this))
  }

  // Handle form submission (online/offline)
  async handleSubmit(event) {
    if (!this.isOnline) {
      event.preventDefault()
      await this.queueForOffline()
      return false
    }

    // Let normal form submission proceed when online
    this.submitButtonTarget.textContent = "Uploading... 📤"
    this.submitButtonTarget.disabled = true
  }

  // Queue upload for when back online
  async queueForOffline() {
    const formData = new FormData(this.element)
    
    // Convert to storable format
    const uploadData = {
      latitude: formData.get('poster[latitude]'),
      longitude: formData.get('poster[longitude]'),
      location_description: formData.get('poster[location_description]'),
      description: formData.get('poster[description]'),
      timestamp: Date.now()
    }

    // Convert file to base64 for storage
    const file = this.fileInputTarget.files[0]
    if (file) {
      uploadData.image_data = await this.fileToBase64(file)
      uploadData.image_name = file.name
      uploadData.image_type = file.type
    }

    // Store in localStorage
    const queue = this.getOfflineQueue()
    queue.push(uploadData)
    localStorage.setItem(this.offlineKeyValue, JSON.stringify(queue))

    // Show success message
    this.showOfflineSuccess()
  }

  // Process queued uploads when back online
  async processOfflineQueue() {
    const queue = this.getOfflineQueue()
    if (queue.length === 0) return

    for (const uploadData of queue) {
      try {
        await this.submitOfflineUpload(uploadData)
      } catch (error) {
        console.error('Failed to submit offline upload:', error)
        // Keep in queue for next time
        return
      }
    }

    // Clear queue on success
    localStorage.removeItem(this.offlineKeyValue)
  }

  // Submit an offline upload
  async submitOfflineUpload(uploadData) {
    const formData = new FormData()
    formData.append('poster[latitude]', uploadData.latitude)
    formData.append('poster[longitude]', uploadData.longitude)
    formData.append('poster[location_description]', uploadData.location_description)
    formData.append('poster[description]', uploadData.description)

    // Convert base64 back to file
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

  isMobileDevice() {
    return /Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent)
  }

  showOfflineSuccess() {
    const successDiv = document.createElement('div')
    successDiv.className = 'fixed top-4 right-4 bg-green-600 text-white p-4 rounded-lg shadow-lg z-50'
    successDiv.innerHTML = `
      <div class="flex items-center">
        <span class="mr-2">✓</span>
        <span>Poster queued for upload when online!</span>
      </div>
    `
    document.body.appendChild(successDiv)

    setTimeout(() => {
      successDiv.remove()
    }, 5000)
  }
}
