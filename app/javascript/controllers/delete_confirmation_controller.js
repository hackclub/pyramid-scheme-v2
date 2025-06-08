import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="delete-confirmation"
export default class extends Controller {
  static values = { 
    message: String,
    templateName: String,
    posterCount: Number,
    url: String
  }

  connect() {
    console.log('Delete confirmation controller connected')
  }

  confirm(event) {
    event.preventDefault()
    
    // Build detailed confirmation message
    let message = `Are you sure you want to delete this template?

⚠️  This action CANNOT be undone!

Template: ${this.templateNameValue}
Posters using this template: ${this.posterCountValue}

This will permanently delete the template and remove the template reference from any existing posters.`

    // Show detailed confirmation dialog
    const confirmed = window.confirm(message)
    
    if (confirmed) {
      // Create a form to submit the DELETE request properly
      const form = document.createElement('form')
      form.method = 'POST'
      form.action = this.urlValue
      form.style.display = 'none'
      
      // Add method override for DELETE
      const methodInput = document.createElement('input')
      methodInput.type = 'hidden'
      methodInput.name = '_method'
      methodInput.value = 'delete'
      form.appendChild(methodInput)
      
      // Add CSRF token
      const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content
      if (csrfToken) {
        const csrfInput = document.createElement('input')
        csrfInput.type = 'hidden'
        csrfInput.name = 'authenticity_token'
        csrfInput.value = csrfToken
        form.appendChild(csrfInput)
      }
      
      // Submit the form
      document.body.appendChild(form)
      form.submit()
    }
  }
}
