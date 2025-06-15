import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["form", "button"]

  connect() {
    console.log("Print poster controller connected")
  }

  async print(event) {
    event.preventDefault()
    
    const button = event.target
    const originalText = button.value
    
    // Immediately show feedback
    button.value = "Generating..."
    button.disabled = true
    
    const form = this.formTarget
    const formData = new FormData(form)
    const url = form.action + "?" + new URLSearchParams(formData).toString()
    
    // Function to restore button state
    const restoreButton = () => {
      button.value = originalText
      button.disabled = false
    }
    
    let iframe = null
    let blobUrl = null
    
    try {
      // Fetch PDF as blob to avoid cross-origin issues
      console.log('Fetching PDF...')
      const response = await fetch(url)
      
      if (!response.ok) {
        throw new Error(`HTTP ${response.status}: ${response.statusText}`)
      }
      
      const blob = await response.blob()
      
      // Verify it's actually a PDF
      if (!blob.type.includes('pdf')) {
        throw new Error('Response is not a PDF')
      }
      
      console.log('PDF fetched successfully, creating blob URL...')
      blobUrl = URL.createObjectURL(blob)
      
      // Create hidden iframe with blob URL (same origin, no restrictions)
      iframe = document.createElement('iframe')
      iframe.style.position = 'absolute'
      iframe.style.left = '-9999px'
      iframe.style.top = '-9999px'
      iframe.style.width = '1px'
      iframe.style.height = '1px'
      
      // Set up load handler before setting src
      iframe.onload = () => {
        console.log('PDF loaded in iframe, triggering print...')
        
        // Wait a moment for PDF to fully render
        setTimeout(() => {
          try {
            iframe.contentWindow.focus()
            iframe.contentWindow.print()
            
            console.log('Print dialog triggered')
            
            // Restore button state after print dialog appears
            setTimeout(() => {
              restoreButton()
            }, 500)
            
            // Clean up after reasonable time
            setTimeout(() => {
              if (iframe && document.body.contains(iframe)) {
                document.body.removeChild(iframe)
              }
              if (blobUrl) {
                URL.revokeObjectURL(blobUrl)
              }
            }, 30000) // 30 seconds for user to complete printing
            
          } catch (printError) {
            console.error('Print error:', printError)
            // Fallback: open blob URL in new window
            window.open(blobUrl, '_blank')
            restoreButton()
          }
        }, 500) // Give PDF time to render
      }
      
      iframe.onerror = () => {
        console.error('Failed to load PDF blob in iframe')
        // Fallback: open blob URL in new window
        window.open(blobUrl, '_blank')
        restoreButton()
      }
      
      // Add iframe to DOM and load blob URL
      document.body.appendChild(iframe)
      iframe.src = blobUrl
      
    } catch (error) {
      console.error('Failed to fetch PDF:', error)
      
      // Clean up any created resources
      if (iframe && document.body.contains(iframe)) {
        document.body.removeChild(iframe)
      }
      if (blobUrl) {
        URL.revokeObjectURL(blobUrl)
      }
      
      // Fallback: open original URL in new window
      window.open(url, '_blank')
      restoreButton()
      
      // Show user-friendly error
      button.value = "Print Failed - Opened in New Tab"
      setTimeout(() => {
        restoreButton()
      }, 3000)
    }
  }
}
