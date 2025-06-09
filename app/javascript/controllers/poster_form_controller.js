import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["fileInput", "latitude", "longitude", "takePhotoButton"]

  connect() {
    this.locationCaptured = false
  }

  takePhoto() {
    this.fileInputTarget.click()
  }

  fileSelected() {
    if (this.fileInputTarget.files.length > 0) {
      this.captureLocation()
    }
  }

  captureLocation() {
    if (navigator.geolocation) {
      this.takePhotoButtonTarget.disabled = true
      this.takePhotoButtonTarget.innerHTML = '<span class="text-2xl mr-3">📍</span>Getting location...'
      
      navigator.geolocation.getCurrentPosition(
        (position) => {
          // Make sure we set numeric values
          this.latitudeTarget.value = parseFloat(position.coords.latitude).toString()
          this.longitudeTarget.value = parseFloat(position.coords.longitude).toString()
          this.locationCaptured = true
          
          // Update button to show uploading state
          this.takePhotoButtonTarget.innerHTML = '<span class="text-2xl mr-3">📤</span>Uploading...'
          
          // Auto-submit the form
          this.element.querySelector('form').submit()
        },
        (error) => {
          alert('Location access is required to upload posters. Please allow location access and try again.')
          this.fileInputTarget.value = '' // Clear the selected file
          this.takePhotoButtonTarget.disabled = false
          this.takePhotoButtonTarget.innerHTML = '<span class="text-2xl mr-3">📸</span>Take a Photo'
        },
        { enableHighAccuracy: true, timeout: 15000, maximumAge: 60000 }
      )
    } else {
      alert('Geolocation is not supported by this browser.')
    }
  }

  submitForm(event) {
    // This method is no longer needed since we auto-submit, but keeping it as a safety check
    if (!this.locationCaptured || !this.latitudeTarget.value || !this.longitudeTarget.value) {
      event.preventDefault()
      alert('Please select a photo first so we can capture your location.')
      return false
    }
  }
}
