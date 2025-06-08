import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["form", "button"]

  connect() {
    console.log("Print poster controller connected")
  }

  print(event) {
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
    
    // Create a hidden iframe to load the PDF
    const iframe = document.createElement('iframe')
    iframe.style.position = 'absolute'
    iframe.style.left = '-9999px'
    iframe.style.top = '-9999px'
    iframe.style.width = '1px'
    iframe.style.height = '1px'
    iframe.src = url
    
    iframe.onload = () => {
      // Wait for the PDF to fully load
      setTimeout(() => {
        try {
          iframe.contentWindow.focus()
          iframe.contentWindow.print()
          
          // Wait a moment for print dialog to appear before restoring button
          setTimeout(() => {
            restoreButton()
          }, 500)
          
          // Listen for when the print dialog closes
          const checkPrintDialog = () => {
            // Remove iframe after a longer delay to ensure print dialog stays open
            setTimeout(() => {
              if (document.body.contains(iframe)) {
                document.body.removeChild(iframe)
              }
            }, 30000) // 30 seconds should be plenty of time for user to print
          }
          
          // For Chrome, we need to wait longer before cleanup
          setTimeout(checkPrintDialog, 1000)
          
        } catch (error) {
          console.error('Print error:', error)
          // Fallback: open in new window if iframe print fails
          window.open(url, '_blank')
          restoreButton()
          if (document.body.contains(iframe)) {
            document.body.removeChild(iframe)
          }
        }
      }, 1000) // Increased wait time for PDF loading
    }
    
    iframe.onerror = () => {
      console.error('Failed to load PDF in iframe')
      // Fallback: open in new window
      window.open(url, '_blank')
      restoreButton()
      if (document.body.contains(iframe)) {
        document.body.removeChild(iframe)
      }
    }
    
    document.body.appendChild(iframe)
  }
}
