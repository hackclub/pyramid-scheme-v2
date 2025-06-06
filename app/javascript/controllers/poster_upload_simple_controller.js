import { Controller } from "@hotwired/stimulus"
import QrScanner from "qr-scanner"

// Enhanced poster upload with image processing and QR detection
export default class extends Controller {
  static targets = ["latitude", "longitude", "fileInput", "preview", "submitButton", "processingStatus", "qrWarning"]

  connect() {
    this.hasLocation = false
    this.hasImage = false
    this.hasQrCode = false
    this.isProcessing = false

    // Get location immediately (required)
    this.getLocation()
    
    // Set up event listeners
    this.fileInputTarget.addEventListener('change', this.handleFileSelect.bind(this))
    this.setupCameraButton()
    this.updateStatus()
    
    // Load QR code detection library
    this.loadQrScanner()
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

  // Handle file selection with processing
  async handleFileSelect(event) {
    const file = event.target.files[0]
    if (!file) return

    // Validate file
    if (!file.type.startsWith('image/')) {
      alert('Please select an image file')
      return
    }

    if (file.size > 50 * 1024 * 1024) {
      alert('Image must be smaller than 50MB')
      return
    }

    this.isProcessing = true
    this.updateStatus()

    try {
      // Process the image (resize, convert to JPEG)
      const processedFile = await this.processImage(file)
      
      // Create a new File object to replace the original
      const dt = new DataTransfer()
      dt.items.add(processedFile)
      this.fileInputTarget.files = dt.files

      this.hasImage = true
      this.showImagePreview(processedFile)
      
      // Check for QR codes
      await this.checkForQrCodes(processedFile)
      
    } catch (error) {
      console.error('Error processing image:', error)
      alert('Error processing image. Please try again.')
    } finally {
      this.isProcessing = false
      this.updateStatus()
    }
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
    const isValid = this.hasLocation && this.hasImage && !this.isProcessing

    this.submitButtonTarget.disabled = !isValid
    
    if (this.isProcessing) {
      statusText.textContent = "🔄 Processing image..."
    } else if (isValid) {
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

  // Load QR scanner library
  loadQrScanner() {
    // We'll use a simple QR detection approach with canvas analysis
    this.qrLoaded = true
  }

  // Process image: resize and convert to JPEG
  async processImage(file) {
    return new Promise((resolve, reject) => {
      const img = new Image()
      const canvas = document.createElement('canvas')
      const ctx = canvas.getContext('2d')

      img.onload = () => {
        // Calculate new dimensions (max width 1920px)
        const maxWidth = 1920
        let { width, height } = img
        
        if (width > maxWidth) {
          height = (height * maxWidth) / width
          width = maxWidth
        }

        // Set canvas dimensions
        canvas.width = width
        canvas.height = height

        // Draw and compress
        ctx.drawImage(img, 0, 0, width, height)

        // Convert to JPEG blob
        canvas.toBlob(
          (blob) => {
            if (blob) {
              const processedFile = new File([blob], `processed_${file.name.replace(/\.[^/.]+$/, '.jpg')}`, {
                type: 'image/jpeg',
                lastModified: Date.now()
              })
              resolve(processedFile)
            } else {
              reject(new Error('Failed to process image'))
            }
          },
          'image/jpeg',
          0.85 // Quality
        )
      }

      img.onerror = () => reject(new Error('Failed to load image'))
      img.src = URL.createObjectURL(file)
    })
  }

  // Check for QR codes in the image using proper QR scanner
  async checkForQrCodes(file) {
    try {
      const result = await QrScanner.scanImage(file, { 
        returnDetailedScanResult: true,
        highlightScanRegion: false,
        highlightCodeOutline: false 
      })
      
      // QR code found
      this.hasQrCode = true
      this.showQrStatus(true)
      console.log('QR code detected:', result.data)
      
    } catch (error) {
      // No QR code found (this is normal, not an error)
      this.hasQrCode = false
      this.showQrStatus(false)
      console.log('No QR code detected')
    }
  }



  // Show QR code status
  showQrStatus(hasQr) {
    const qrStatus = document.getElementById('qr-status')
    if (!qrStatus) return

    if (hasQr) {
      qrStatus.innerHTML = `
        <div class="bg-green-50 border border-green-200 rounded-lg p-3 mt-3">
          <div class="flex items-center">
            <span class="text-green-600 mr-2">✓</span>
            <span class="text-green-800 text-sm font-medium">QR code detected in image</span>
          </div>
        </div>
      `
    } else {
      qrStatus.innerHTML = `
        <div class="bg-red-50 border border-red-200 rounded-lg p-3 mt-3">
          <div class="flex items-start">
            <span class="text-red-600 mr-2 mt-0.5">⚠️</span>
            <div>
              <span class="text-red-800 text-sm font-medium">No QR code visible</span>
              <p class="text-red-700 text-xs mt-1">Make sure your poster is clearly visible and the QR code is readable. This may be rejected during review.</p>
            </div>
          </div>
        </div>
      `
    }
  }

}
