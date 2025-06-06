import { Controller } from "@hotwired/stimulus"
import QrScanner from "qr-scanner"

// Connects to data-controller="poster-upload-simple"
export default class extends Controller {
  static targets = ["latitude", "longitude", "fileInput", "preview", "submitButton"]

  connect() {
    console.log('poster-upload-simple controller connected')
    this.hasLocation = false
    this.hasImage = false
    this.hasValidQR = false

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
    locationStatus.classList.remove('hidden')
    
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
  async handleFileSelect(event) {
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
    await this.showImagePreview(file)
    await this.scanForQRCode(file)
    this.checkFormValidity()
  }

  // Show image preview
  async showImagePreview(file) {
    return new Promise((resolve) => {
      const reader = new FileReader()
      reader.onload = (e) => {
        const previewImage = document.getElementById('preview-image')
        previewImage.src = e.target.result
        this.previewTarget.classList.remove('hidden')
        resolve()
      }
      reader.readAsDataURL(file)
    })
  }

  // Scan for QR code in the image
  async scanForQRCode(file) {
    const qrStatus = document.getElementById('qr-status')
    
    // Show scanning status
    qrStatus.innerHTML = `
      <div class="mt-4 p-4 bg-blue-50 border border-blue-200 rounded-lg">
        <div class="flex items-center">
          <div class="animate-spin rounded-full h-5 w-5 border-b-2 border-blue-600 mr-3"></div>
          <span class="text-blue-800">Scanning for QR code...</span>
        </div>
      </div>
    `

    try {
      // Convert file to image element for QR scanning
      const img = document.createElement('img')
      const url = URL.createObjectURL(file)
      
      await new Promise((resolve, reject) => {
        img.onload = resolve
        img.onerror = reject
        img.src = url
      })

      // Scan for QR code
      const result = await QrScanner.scanImage(img)
      
      // Clean up
      URL.revokeObjectURL(url)
      
      if (result) {
        this.hasValidQR = true
        qrStatus.innerHTML = `
          <div class="mt-4 p-4 bg-green-50 border border-green-200 rounded-lg">
            <div class="flex items-center">
              <span class="text-green-600 mr-3">✓</span>
              <span class="text-green-800 font-medium">QR code detected successfully!</span>
            </div>
            <p class="text-green-700 text-sm mt-1">QR code data: ${result.substring(0, 50)}${result.length > 50 ? '...' : ''}</p>
          </div>
        `
      } else {
        this.handleNoQRCode()
      }
    } catch (error) {
      console.error('QR scanning error:', error)
      this.handleNoQRCode()
    }
  }

  // Handle case when no QR code is found
  handleNoQRCode() {
    this.hasValidQR = false
    const qrStatus = document.getElementById('qr-status')
    
    qrStatus.innerHTML = `
      <div class="mt-4 p-4 bg-red-50 border border-red-200 rounded-lg">
        <div class="flex items-center">
          <span class="text-red-600 mr-3">❌</span>
          <div>
            <span class="text-red-800 font-medium">No QR code detected!</span>
            <p class="text-red-700 text-sm mt-1">Please take a new photo with the QR code clearly visible.</p>
            <button onclick="document.getElementById('camera-button').click()" 
                    class="mt-2 text-sm bg-red-600 text-white px-3 py-1 rounded hover:bg-red-700">
              Try Again
            </button>
          </div>
        </div>
      </div>
    `
  }

  // Check if form is valid and enable/disable submit
  checkFormValidity() {
    const isValid = this.hasLocation && this.hasImage && this.hasValidQR
    this.submitButtonTarget.disabled = !isValid
    
    const statusText = document.getElementById('status-text')
    
    if (isValid) {
      this.submitButtonTarget.textContent = "Upload Poster & Earn Ticket! 🎫"
      this.submitButtonTarget.classList.remove('opacity-50', 'cursor-not-allowed')
      statusText.textContent = "✓ Ready to upload!"
      statusText.className = "text-sm text-green-600 mt-3 font-medium"
    } else {
      let missingItems = []
      if (!this.hasLocation) missingItems.push("📍 location")
      if (!this.hasImage) missingItems.push("📸 photo")
      if (!this.hasValidQR) missingItems.push("📱 QR code")
      
      statusText.textContent = `Waiting for: ${missingItems.join(', ')}...`
      statusText.className = "text-sm text-gray-500 mt-3"
    }
  }

  isMobileDevice() {
    return /Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent)
  }
}
