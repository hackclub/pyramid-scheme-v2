import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="sortable"
export default class extends Controller {
  static values = { 
    url: String 
  }

  connect() {
    console.log('Sortable controller connected')
    this.loadSortableJS().then(() => {
      this.initializeSortable()
    }).catch(error => {
      console.error('Failed to initialize sortable:', error)
    })
  }

  disconnect() {
    if (this.sortable) {
      this.sortable.destroy()
    }
  }

  async loadSortableJS() {
    if (window.Sortable) {
      return Promise.resolve()
    }

    return new Promise((resolve, reject) => {
      const script = document.createElement('script')
      script.src = 'https://cdn.jsdelivr.net/npm/sortablejs@latest/Sortable.min.js'
      script.onload = () => resolve()
      script.onerror = () => reject(new Error('Failed to load SortableJS'))
      document.head.appendChild(script)
    })
  }

  initializeSortable() {
    if (!window.Sortable) {
      console.error('SortableJS not loaded')
      return
    }

    console.log('Initializing sortable with URL:', this.urlValue)
    this.sortable = new window.Sortable(this.element, {
      animation: 150,
      ghostClass: 'bg-blue-50',
      chosenClass: 'bg-blue-100',
      dragClass: 'opacity-50',
      handle: '.drag-handle',
      onEnd: (evt) => {
        this.handleSortEnd(evt)
      }
    })
  }

  handleSortEnd(evt) {
    const campaignIds = Array.from(this.element.children).map(item => 
      item.getAttribute('data-campaign-id')
    )
    
    this.updateOrder(campaignIds)
  }

  async updateOrder(campaignIds) {
    try {
      const response = await fetch(this.urlValue, {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          'X-CSRF-Token': this.getCSRFToken()
        },
        body: JSON.stringify({
          campaign_ids: campaignIds
        })
      })

      const data = await response.json()
      
      if (data.success) {
        console.log('Campaign order updated successfully')
        this.showSuccessFeedback()
      } else {
        console.error('Failed to update campaign order:', data.error)
        this.showErrorFeedback()
      }
    } catch (error) {
      console.error('Error updating campaign order:', error)
      this.showErrorFeedback()
    }
  }

  getCSRFToken() {
    const tokenElement = document.querySelector('[name="csrf-token"]')
    return tokenElement ? tokenElement.content : ''
  }

  showSuccessFeedback() {
    // Optional: Add visual feedback for successful reorder
    this.element.style.transition = 'all 0.3s ease'
    this.element.style.backgroundColor = '#f0fdf4' // green-50
    
    setTimeout(() => {
      this.element.style.backgroundColor = ''
      this.element.style.transition = ''
    }, 1000)
  }

  showErrorFeedback() {
    // Optional: Add visual feedback for errors
    this.element.style.transition = 'all 0.3s ease'
    this.element.style.backgroundColor = '#fef2f2' // red-50
    
    setTimeout(() => {
      this.element.style.backgroundColor = ''
      this.element.style.transition = ''
    }, 2000)
  }
}
