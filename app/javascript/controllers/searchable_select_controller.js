import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["select"]

  connect() {
    this.makeSearchable()
  }

  makeSearchable() {
    this.selectTargets.forEach(select => {
      // Add a search input above the select
      const wrapper = document.createElement('div')
      wrapper.className = 'relative'
      
      const searchInput = document.createElement('input')
      searchInput.type = 'text'
      searchInput.placeholder = 'Search fields...'
      searchInput.className = select.className.replace('mt-1', 'mt-1 mb-2')
      
      // Store original options
      const originalOptions = Array.from(select.options)
      
      // Add search functionality
      searchInput.addEventListener('input', (e) => {
        const searchTerm = e.target.value.toLowerCase()
        
        // Clear existing options except the first one
        select.innerHTML = ''
        select.appendChild(originalOptions[0].cloneNode(true))
        
        // Add matching options
        originalOptions.slice(1).forEach(option => {
          if (option.text.toLowerCase().includes(searchTerm)) {
            select.appendChild(option.cloneNode(true))
          }
        })
        
        // If there's an exact match, select it
        const exactMatch = Array.from(select.options).find(option => 
          option.text.toLowerCase() === searchTerm
        )
        if (exactMatch) {
          exactMatch.selected = true
        }
      })
      
      // Insert search input before select
      select.parentNode.insertBefore(searchInput, select)
      
      // When an option is selected, update the search input
      select.addEventListener('change', (e) => {
        if (e.target.value) {
          searchInput.value = e.target.options[e.target.selectedIndex].text
        } else {
          searchInput.value = ''
        }
      })
      
      // Initialize search input with current value
      if (select.value) {
        const selectedOption = select.options[select.selectedIndex]
        if (selectedOption && selectedOption.text !== 'Select a field...') {
          searchInput.value = selectedOption.text
        }
      }
    })
  }
}
