import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="poster-upload"
export default class extends Controller {
  static targets = ["latitude", "longitude", "fileInput", "preview", "submitButton"]

  connect() {
    this.hasLocation = false
    this.hasImage = false

    // Get location immediately
    this.getLocation()
    
    // Set up event listeners
    this.fileInputTarget.addEventListener('change', this.handleFileSelect.bind(this))
    this.setupCameraButton()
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

  isMobileDevice() {
    return /Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent)
  }
}
