import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["fileInput", "latitude", "longitude", "submitButton"]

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
      this.submitButtonTarget.disabled = true
      this.submitButtonTarget.value = 'Getting location...'
      
      navigator.geolocation.getCurrentPosition(
        (position) => {
          // Make sure we set numeric values
          this.latitudeTarget.value = parseFloat(position.coords.latitude).toString()
          this.longitudeTarget.value = parseFloat(position.coords.longitude).toString()
          this.locationCaptured = true
          
          this.submitButtonTarget.disabled = false
          this.submitButtonTarget.value = 'Upload Poster'
        },
        (error) => {
          alert('Location access is required to upload posters. Please allow location access and try again.')
          this.fileInputTarget.value = '' // Clear the selected file
          this.submitButtonTarget.disabled = false
          this.submitButtonTarget.value = 'Upload Poster'
        },
        { enableHighAccuracy: true, timeout: 15000, maximumAge: 60000 }
      )
    } else {
      alert('Geolocation is not supported by this browser.')
    }
  }

  submitForm(event) {
    if (!this.locationCaptured || !this.latitudeTarget.value || !this.longitudeTarget.value) {
      event.preventDefault()
      alert('Please select a photo first so we can capture your location.')
      return false
    }
  }
}
