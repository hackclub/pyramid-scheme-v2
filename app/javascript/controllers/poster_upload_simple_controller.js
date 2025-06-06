import { Controller } from "@hotwired/stimulus"

// Simple poster upload with required location
export default class extends Controller {
  static targets = ["latitude", "longitude", "fileInput", "preview", "submitButton"]

  connect() {
    this.hasLocation = false
    this.hasImage = false

    // Get location immediately (required)
    this.getLocation()
    
    // Set up event listeners
    this.fileInputTarget.addEventListener('change', this.handleFileSelect.bind(this))
    this.setupCameraButton()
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


}
