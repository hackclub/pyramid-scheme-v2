import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="template-preview"
export default class extends Controller {
  static targets = ["button", "fileInput", "qrX", "qrY", "qrWidth"]
  static values = { 
    previewUrl: String,
    hasExistingPdf: Boolean,
    templateId: String
  }

  connect() {
    console.log('Template preview controller connected')
    this.initializeButton()
    this.setupFileInputListener()
  }

  initializeButton() {
    // For create page: initially disable preview button
    if (!this.hasExistingPdfValue) {
      this.buttonTarget.disabled = true
      this.buttonTarget.innerHTML = '<span class="mr-2">👁️</span>Upload a file first'
    }
    // For edit page: enable if there's an existing PDF
    else {
      this.buttonTarget.disabled = false
      this.buttonTarget.innerHTML = '<span class="mr-2">👁️</span>Generate PDF Preview'
    }
  }

  setupFileInputListener() {
    if (this.hasFileInputTarget) {
      this.fileInputTarget.addEventListener('change', this.handleFileChange.bind(this))
    }
  }

  handleFileChange(event) {
    if (event.target.files && event.target.files[0]) {
      this.buttonTarget.disabled = false
      if (this.hasExistingPdfValue) {
        this.buttonTarget.innerHTML = '<span class="mr-2">👁️</span>Generate PDF Preview (New File)'
      } else {
        this.buttonTarget.innerHTML = '<span class="mr-2">👁️</span>Generate PDF Preview'
      }
    } else if (this.hasExistingPdfValue) {
      this.buttonTarget.disabled = false
      this.buttonTarget.innerHTML = '<span class="mr-2">👁️</span>Generate PDF Preview'
    } else {
      this.buttonTarget.disabled = true
      this.buttonTarget.innerHTML = '<span class="mr-2">👁️</span>Upload a file first'
    }
  }

  async generatePreview(event) {
    event.preventDefault()
    console.log('Preview button clicked!')

    const qrX = this.qrXTarget.value
    const qrY = this.qrYTarget.value
    const qrWidth = this.qrWidthTarget.value

    console.log('QR X:', qrX, 'QR Y:', qrY, 'QR Width:', qrWidth)

    if (!qrX || !qrY || !qrWidth) {
      alert('Please set QR code positioning (X, Y, and size).')
      return
    }

    this.buttonTarget.innerHTML = '<span class="mr-2">⏳</span>Generating...'
    this.buttonTarget.disabled = true

    try {
      // Create FormData
      const formData = new FormData()

      // Check if there's a new file uploaded
      const newFile = this.hasFileInputTarget && this.fileInputTarget.files[0]
      if (newFile) {
        console.log('Using new uploaded file:', newFile.name)
        formData.append('pdf', newFile)
      } else if (this.hasExistingPdfValue && this.templateIdValue) {
        console.log('Using existing template PDF')
        formData.append('template_id', this.templateIdValue)
      } else {
        alert('Please upload a file first.')
        return
      }

      formData.append('qr_x', qrX)
      formData.append('qr_y', qrY)
      formData.append('qr_width', qrWidth)
      formData.append('authenticity_token', document.querySelector('meta[name="csrf-token"]')?.content || '')

      // Use fetch to generate preview
      const response = await fetch(this.previewUrlValue, {
        method: 'POST',
        body: formData
      })

      console.log('Response received:', response.status, response.statusText)

      if (response.ok) {
        // Convert response to blob and open in new tab
        const blob = await response.blob()
        console.log('Blob received, size:', blob.size)
        const url = URL.createObjectURL(blob)
        window.open(url, '_blank')
        // Clean up the URL after a short delay
        setTimeout(() => URL.revokeObjectURL(url), 1000)
      } else {
        // Try to get error message from response
        const text = await response.text()
        console.error('Error response:', text)
        throw new Error(`Server error: ${response.status} ${response.statusText}`)
      }
    } catch (error) {
      console.error('Request failed:', error)
      alert('Failed to generate preview: ' + error.message)
    } finally {
      // Restore button state
      const newFile = this.hasFileInputTarget && this.fileInputTarget.files[0]
      if (newFile) {
        this.buttonTarget.innerHTML = '<span class="mr-2">👁️</span>Generate PDF Preview (New File)'
      } else {
        this.buttonTarget.innerHTML = '<span class="mr-2">👁️</span>Generate PDF Preview'
      }
      this.buttonTarget.disabled = false
    }
  }
}
