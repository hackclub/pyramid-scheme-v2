import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="copy-link"
export default class extends Controller {
  static targets = ["input", "button"]

  copy() {
    const input = this.inputTarget
    input.select()
    input.setSelectionRange(0, 99999) // For mobile devices

    navigator.clipboard.writeText(input.value).then(() => {
      // Show success feedback
      const originalText = this.buttonTarget.textContent
      this.buttonTarget.textContent = "Copied!"
      this.buttonTarget.classList.add("bg-green-600")
      this.buttonTarget.classList.remove("bg-blue-600")
      
      setTimeout(() => {
        this.buttonTarget.textContent = originalText
        this.buttonTarget.classList.remove("bg-green-600")
        this.buttonTarget.classList.add("bg-blue-600")
      }, 2000)
    }).catch(() => {
      // Fallback for older browsers
      document.execCommand("copy")
      const originalText = this.buttonTarget.textContent
      this.buttonTarget.textContent = "Copied!"
      
      setTimeout(() => {
        this.buttonTarget.textContent = originalText
      }, 2000)
    })
  }
}
