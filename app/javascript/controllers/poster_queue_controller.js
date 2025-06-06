import { Controller } from "@hotwired/stimulus"
import QrScanner from "qr-scanner"

// Queue-based poster upload with local storage
export default class extends Controller {
  static targets = ["captureButton", "queueContainer", "queueCount", "onboarding", "step", "nextButton", "prevButton"]
  static values = { currentStep: Number }

  connect() {
    this.initializeQueue()
    this.setupNetworkListeners()
    this.detectMobile()
    this.checkFirstTimeUser()
  }

  // Detect if user is on mobile device
  detectMobile() {
    this.isMobile = /Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent) ||
                    (navigator.maxTouchPoints && navigator.maxTouchPoints > 2 && /MacIntel/.test(navigator.platform))
    console.log('Mobile device detected:', this.isMobile)
  }

  // Initialize upload queue from local storage
  initializeQueue() {
    this.queue = JSON.parse(localStorage.getItem('poster_upload_queue') || '[]')
    this.renderQueue()
  }

  // Check if this is user's first time on this device
  checkFirstTimeUser() {
    const hasSeenOnboarding = localStorage.getItem('poster_onboarding_completed')
    console.log('Checking first time user:', hasSeenOnboarding)
    
    if (!hasSeenOnboarding) {
      console.log('Showing onboarding')
      this.showOnboarding()
    } else {
      console.log('Onboarding complete')
      // If onboarding is complete and on mobile, set up geolocation
      if (this.isMobile) {
        this.setupGeolocation()
      } else {
        this.showDesktopMessage()
      }
    }
  }

  // Set up geolocation (required for all uploads)
  setupGeolocation() {
    console.log('Setting up geolocation')
    this.hasLocation = false
    this.showLocationStatus()
    this.getLocation()
  }

  // Show location status
  showLocationStatus() {
    const locationStatus = document.getElementById('location-status')
    if (locationStatus) {
      locationStatus.style.display = 'block'
    }
  }

  // Get current location
  getLocation() {
    if (!navigator.geolocation) {
      this.showLocationError('Location access required but not supported')
      return
    }

    navigator.geolocation.getCurrentPosition(
      (position) => {
        console.log('Location acquired:', position.coords)
        this.currentLocation = {
          latitude: position.coords.latitude,
          longitude: position.coords.longitude
        }
        this.hasLocation = true
        this.updateCaptureButton()
        this.hideLocationStatus()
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

  // Hide location status when location is acquired
  hideLocationStatus() {
    const locationStatus = document.getElementById('location-status')
    if (locationStatus) {
      locationStatus.style.display = 'none'
    }
  }

  // Show location error
  showLocationError(message) {
    const locationStatus = document.getElementById('location-status')
    if (locationStatus) {
      locationStatus.innerHTML = `
        <div class="bg-red-50 border border-red-200 rounded-lg p-3">
          <div class="flex items-center">
            <span class="text-red-600 mr-2">⚠️</span>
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
  }

  // Get location error message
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

  // Capture photo button clicked
  async capturePhoto() {
    // Check if on mobile first
    if (!this.isMobile) {
      alert('Photo capture is only available on mobile devices. Please open this page on your phone.')
      return
    }

    if (!this.hasLocation) {
      alert('Please wait for location to be detected')
      return
    }

    // Create hidden file input
    const fileInput = document.createElement('input')
    fileInput.type = 'file'
    fileInput.accept = 'image/*'
    fileInput.capture = 'environment'
    fileInput.style.display = 'none'
    
    fileInput.addEventListener('change', async (event) => {
      const file = event.target.files[0]
      if (file) {
        await this.processPhoto(file)
      }
      document.body.removeChild(fileInput)
    })

    document.body.appendChild(fileInput)
    fileInput.click()
  }

  // Process captured photo
  async processPhoto(file) {
    const queueItem = {
      id: Date.now().toString(),
      originalFile: file,
      status: 'processing',
      timestamp: new Date().toISOString(),
      location: this.currentLocation,
      error: null
    }

    // Add to queue immediately
    this.queue.push(queueItem)
    this.saveQueue()
    this.renderQueue()

    try {
      // First generate a lightweight thumbnail for UI preview
      const thumbnailBlob = await this.createThumbnail(file)
      queueItem.previewUrl = URL.createObjectURL(thumbnailBlob)

      // Check for QR code on original image first (saves CPU if no QR)
      const hasQrCode = await this.checkForQrCode(file)
      
      if (hasQrCode) {
        // Only do heavy processing if QR code is present
        const processedFile = await this.processImage(file)
        queueItem.processedFile = processedFile
        queueItem.status = 'ready'
        queueItem.hasQrCode = true
        
        // Auto-upload if online
        if (navigator.onLine) {
          this.uploadQueueItem(queueItem)
        }
      } else {
        // No QR code - skip heavy processing, just show error with thumbnail
        queueItem.status = 'error'
        queueItem.error = 'No QR code detected in photo'
      }

    } catch (error) {
      queueItem.status = 'error'
      queueItem.error = 'Failed to process image'
      console.error('Photo processing error:', error)
    }

    this.saveQueue()
    this.renderQueue()
  }

  // Create lightweight thumbnail for UI preview (80x80px)
  async createThumbnail(file) {
    return new Promise((resolve, reject) => {
      const img = new Image()
      const canvas = document.createElement('canvas')
      const ctx = canvas.getContext('2d')

      img.onload = () => {
        // Create small square thumbnail
        const size = 80
        canvas.width = size
        canvas.height = size

        // Calculate crop dimensions to maintain aspect ratio
        const { width, height } = img
        const minDimension = Math.min(width, height)
        const startX = (width - minDimension) / 2
        const startY = (height - minDimension) / 2

        // Draw cropped and resized image
        ctx.drawImage(img, startX, startY, minDimension, minDimension, 0, 0, size, size)

        canvas.toBlob(
          (blob) => {
            if (blob) {
              resolve(blob)
            } else {
              reject(new Error('Failed to create thumbnail'))
            }
          },
          'image/jpeg',
          0.7 // Lower quality for thumbnails
        )
      }

      img.onerror = () => reject(new Error('Failed to load image'))
      img.src = URL.createObjectURL(file)
    })
  }

  // Process image: resize and convert to JPEG (full quality for upload)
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

        canvas.width = width
        canvas.height = height
        ctx.drawImage(img, 0, 0, width, height)

        canvas.toBlob(
          (blob) => {
            if (blob) {
              const processedFile = new File([blob], `poster_${Date.now()}.jpg`, {
                type: 'image/jpeg',
                lastModified: Date.now()
              })
              resolve(processedFile)
            } else {
              reject(new Error('Failed to process image'))
            }
          },
          'image/jpeg',
          0.85
        )
      }

      img.onerror = () => reject(new Error('Failed to load image'))
      img.src = URL.createObjectURL(file)
    })
  }

  // Check for QR code using QR scanner
  async checkForQrCode(file) {
    try {
      await QrScanner.scanImage(file, { 
        returnDetailedScanResult: true,
        highlightScanRegion: false,
        highlightCodeOutline: false 
      })
      return true
    } catch (error) {
      return false
    }
  }

  // Upload queue item
  async uploadQueueItem(queueItem) {
    queueItem.status = 'uploading'
    this.saveQueue()
    this.renderQueue()

    try {
      const formData = new FormData()
      formData.append('poster[image]', queueItem.processedFile)
      formData.append('poster[latitude]', queueItem.location.latitude)
      formData.append('poster[longitude]', queueItem.location.longitude)

      const response = await fetch('/posters', {
        method: 'POST',
        body: formData,
        headers: {
          'X-CSRF-Token': document.querySelector('[name="csrf-token"]').content
        }
      })

      if (response.ok) {
        queueItem.status = 'uploaded'
        queueItem.uploadedAt = new Date().toISOString()
        // Remove from queue after 5 seconds
        setTimeout(() => {
          this.removeFromQueueById(queueItem.id)
        }, 5000)
      } else {
        queueItem.status = 'upload_failed'
        queueItem.error = 'Upload failed - will retry automatically'
      }

    } catch (error) {
      queueItem.status = 'upload_failed'
      queueItem.error = 'Network error - will retry when online'
      console.error('Upload error:', error)
    }

    this.saveQueue()
    this.renderQueue()
  }

  // Retry failed upload (Stimulus action)
  retryUpload(event) {
    const itemId = event.currentTarget.dataset.itemId
    const queueItem = this.queue.find(item => item.id === itemId)
    if (queueItem && queueItem.status === 'upload_failed') {
      this.uploadQueueItem(queueItem)
    }
  }

  // Remove item from queue and clean up all associated data (Stimulus action)
  removeFromQueue(event) {
    const itemId = event.currentTarget.dataset.itemId
    console.log('Removing item from queue:', itemId)
    
    const itemToRemove = this.queue.find(item => item.id === itemId)
    if (itemToRemove) {
      // Clean up blob URL to prevent memory leaks
      if (itemToRemove.previewUrl) {
        URL.revokeObjectURL(itemToRemove.previewUrl)
        console.log('Cleaned up preview URL for item:', itemId)
      }
      
      // Clean up any other file references
      if (itemToRemove.processedFile) {
        // File objects don't need explicit cleanup, but good to remove reference
        delete itemToRemove.processedFile
      }
      if (itemToRemove.originalFile) {
        delete itemToRemove.originalFile
      }
    }
    
    // Remove from queue array
    const initialLength = this.queue.length
    this.queue = this.queue.filter(item => item.id !== itemId)
    
    console.log(`Removed item ${itemId}. Queue length: ${initialLength} → ${this.queue.length}`)
    
    // Update localStorage (this removes the item's data from storage)
    this.saveQueue()
    
    // Update UI
    this.renderQueue()
  }

  // Helper method to remove by ID (for internal use)
  removeFromQueueById(itemId) {
    const itemToRemove = this.queue.find(item => item.id === itemId)
    if (itemToRemove) {
      if (itemToRemove.previewUrl) {
        URL.revokeObjectURL(itemToRemove.previewUrl)
      }
    }
    
    this.queue = this.queue.filter(item => item.id !== itemId)
    this.saveQueue()
    this.renderQueue()
  }

  // Save queue to local storage
  saveQueue() {
    // Don't store file objects or blob URLs in localStorage (too large/temporary)
    const queueForStorage = this.queue.map(item => ({
      id: item.id,
      status: item.status,
      timestamp: item.timestamp,
      location: item.location,
      error: item.error,
      hasQrCode: item.hasQrCode,
      uploadedAt: item.uploadedAt
    }))
    localStorage.setItem('poster_upload_queue', JSON.stringify(queueForStorage))
  }

  // Render queue in UI
  renderQueue() {
    this.updateQueueCount()
    this.renderQueueItems()
  }

  // Update queue count
  updateQueueCount() {
    const activeItems = this.queue.filter(item => 
      !['uploaded'].includes(item.status)
    ).length
    
    if (this.hasQueueCountTarget) {
      this.queueCountTarget.textContent = activeItems
      this.queueCountTarget.style.display = activeItems > 0 ? 'inline' : 'none'
    }
  }

  // Render queue items
  renderQueueItems() {
    if (!this.hasQueueContainerTarget) return

    const html = this.queue.map(item => this.renderQueueItem(item)).join('')
    this.queueContainerTarget.innerHTML = html
  }

  // Render individual queue item
  renderQueueItem(item) {
    const statusIcons = {
      processing: '🔄',
      ready: '⏳',
      uploading: '📤',
      uploaded: '✅',
      error: '❌',
      upload_failed: '🔄'
    }

    const statusColors = {
      processing: 'border-blue-300 bg-blue-50',
      ready: 'border-yellow-300 bg-yellow-50',
      uploading: 'border-blue-300 bg-blue-50',
      uploaded: 'border-green-300 bg-green-50',
      error: 'border-red-300 bg-red-50',
      upload_failed: 'border-orange-300 bg-orange-50'
    }

    const retryButton = item.status === 'upload_failed' ? 
      `<button data-action="click->poster-queue#retryUpload" 
               data-item-id="${item.id}"
               class="text-xs bg-orange-600 text-white px-2 py-1 rounded mt-1">Retry</button>` : ''

    const thumbnail = item.previewUrl ? 
      `<img src="${item.previewUrl}" alt="Poster preview" class="w-12 h-12 object-cover rounded border mr-3">` : 
      `<div class="w-12 h-12 bg-gray-200 rounded border mr-3 flex items-center justify-center">
        <span class="text-gray-400 text-xs">📷</span>
      </div>`

    return `
      <div class="border-2 ${statusColors[item.status]} rounded-lg p-3 mb-2">
        <div class="flex items-center justify-between">
          <div class="flex items-center">
            ${thumbnail}
            <div class="flex items-center">
              <span class="text-xl mr-2">${statusIcons[item.status]}</span>
              <div>
                <div class="text-sm font-medium">${this.getStatusText(item.status)}</div>
                <div class="text-xs text-gray-500">${new Date(item.timestamp).toLocaleTimeString()}</div>
              </div>
            </div>
          </div>
          ${item.status === 'uploaded' ? '' : 
            `<button data-action="click->poster-queue#removeFromQueue" 
                     data-item-id="${item.id}"
                     class="text-red-600 hover:text-red-800 hover:bg-red-50 rounded-full w-6 h-6 flex items-center justify-center text-lg font-bold transition-colors"
                     title="Remove from queue">×</button>`}
        </div>
        ${item.error ? `<div class="text-xs text-red-600 mt-2">${item.error}</div>` : ''}
        ${retryButton}
      </div>
    `
  }

  // Get human-readable status text
  getStatusText(status) {
    const statusTexts = {
      processing: 'Processing photo...',
      ready: 'Ready to upload',
      uploading: 'Uploading...',
      uploaded: 'Uploaded successfully!',
      error: 'Photo rejected',
      upload_failed: 'Upload failed'
    }
    return statusTexts[status] || status
  }

  // Clear all items from queue (cleanup helper)
  clearAllQueue() {
    console.log('Clearing all queue items')
    
    // Clean up all blob URLs
    this.queue.forEach(item => {
      if (item.previewUrl) {
        URL.revokeObjectURL(item.previewUrl)
      }
    })
    
    // Clear the queue
    this.queue = []
    this.saveQueue()
    this.renderQueue()
    
    console.log('Queue cleared')
  }

  // Show desktop message instead of photo capture
  showDesktopMessage() {
    const locationStatus = document.getElementById('location-status')
    if (locationStatus) {
      locationStatus.innerHTML = `
        <div class="bg-blue-50 border border-blue-200 rounded-lg p-4">
          <div class="flex items-start">
            <span class="text-blue-600 text-2xl mr-3">📱</span>
            <div>
              <h3 class="text-blue-800 font-semibold mb-2">Mobile Device Required</h3>
              <p class="text-blue-700 text-sm mb-2">
                To take poster photos, you need to use your mobile phone. This ensures:
              </p>
              <ul class="text-blue-700 text-xs space-y-1 mb-3">
                <li>• Accurate location capture at poster placement</li>
                <li>• Real-time photo taking (no uploading old photos)</li>
                <li>• Proper verification of poster placement</li>
              </ul>
              <p class="text-blue-800 font-medium text-sm">
                📲 Open this page on your phone to start capturing!
              </p>
            </div>
          </div>
        </div>
      `
      locationStatus.style.display = 'block'
    }
    
    // Update capture button for desktop
    this.updateCaptureButtonForDesktop()
  }

  // Update capture button for desktop users
  updateCaptureButtonForDesktop() {
    if (this.hasCaptureButtonTarget) {
      this.captureButtonTarget.disabled = true
      this.captureButtonTarget.classList.add('opacity-50', 'cursor-not-allowed')
      this.captureButtonTarget.innerHTML = `
        <div class="flex items-center justify-center">
          <span class="text-3xl mr-3">📱</span>
          <div>
            <div>Use Your Phone</div>
            <div class="text-sm font-normal opacity-90">Mobile device required</div>
          </div>
        </div>
      `
    }
  }

  // Update capture button state
  updateCaptureButton() {
    if (this.hasCaptureButtonTarget) {
      if (!this.isMobile) {
        this.updateCaptureButtonForDesktop()
        return
      }
      
      this.captureButtonTarget.disabled = !this.hasLocation
      if (this.hasLocation) {
        this.captureButtonTarget.classList.remove('opacity-50', 'cursor-not-allowed')
      }
    }
  }

  // Show onboarding
  showOnboarding() {
    console.log('showOnboarding called, hasOnboardingTarget:', this.hasOnboardingTarget)
    if (this.hasOnboardingTarget) {
      console.log('Showing onboarding modal')
      this.currentStepValue = 0
      this.onboardingTarget.style.display = 'block'
      this.initializeOnboarding()
    } else {
      console.error('No onboarding target found')
    }
  }

  // Initialize onboarding flow
  initializeOnboarding() {
    this.totalSteps = this.stepTargets.length
    this.showStep(0)
  }

  // Show specific step
  showStep(stepIndex) {
    this.stepTargets.forEach((step, index) => {
      step.style.display = index === stepIndex ? 'block' : 'none'
    })
    
    this.currentStepValue = stepIndex
    this.updateOnboardingButtons()
    this.updateStepCounter()
    
    // Disable next button on quiz step until completed
    if (this.stepTargets[stepIndex] && this.stepTargets[stepIndex].hasAttribute('data-quiz-step')) {
      this.nextButtonTarget.disabled = true
      this.nextButtonTarget.classList.add('opacity-50', 'cursor-not-allowed')
    }
  }

  // Go to next step
  nextStep() {
    if (this.currentStepValue < this.totalSteps - 1) {
      this.currentStepValue++
      this.showStep(this.currentStepValue)
    } else {
      this.completeOnboarding()
    }
  }

  // Go to previous step
  prevStep() {
    if (this.currentStepValue > 0) {
      this.currentStepValue--
      this.showStep(this.currentStepValue)
    }
  }

  // Update onboarding button states
  updateOnboardingButtons() {
    if (this.hasPrevButtonTarget) {
      this.prevButtonTarget.style.display = this.currentStepValue === 0 ? 'none' : 'inline-block'
    }
    
    if (this.hasNextButtonTarget) {
      this.nextButtonTarget.textContent = 
        this.currentStepValue === this.totalSteps - 1 ? 'Get Started!' : 'Next'
      this.nextButtonTarget.disabled = false
      this.nextButtonTarget.classList.remove('opacity-50', 'cursor-not-allowed')
    }
  }

  // Update step counter
  updateStepCounter() {
    const stepCounter = this.onboardingTarget.querySelector('[data-step-counter]')
    if (stepCounter) {
      stepCounter.textContent = this.currentStepValue + 1
    }
  }

  // Complete onboarding
  completeOnboarding() {
    localStorage.setItem('poster_onboarding_completed', 'true')
    
    // Hide modal
    if (this.hasOnboardingTarget) {
      this.onboardingTarget.style.display = 'none'
    }

    // Set up geolocation or show desktop message
    if (this.isMobile) {
      this.setupGeolocation()
    } else {
      this.showDesktopMessage()
    }
  }

  // Request location permission during onboarding
  async requestLocationPermission() {
    try {
      const position = await new Promise((resolve, reject) => {
        navigator.geolocation.getCurrentPosition(resolve, reject, {
          enableHighAccuracy: true,
          timeout: 10000,
          maximumAge: 60000
        })
      })

      // Store location permission granted
      localStorage.setItem('location_permission_granted', 'true')
      
      // Update UI to show success
      const locationStep = this.onboardingTarget.querySelector('#location-permission-step')
      if (locationStep) {
        locationStep.innerHTML = `
          <div class="text-center">
            <div class="text-6xl mb-4">✅</div>
            <h3 class="text-xl font-bold mb-2">Location Access Granted!</h3>
            <p class="text-gray-600 mb-4">Perfect! Now we can accurately tag your poster locations.</p>
          </div>
        `
      }

      // Enable next button
      if (this.hasNextButtonTarget) {
        this.nextButtonTarget.disabled = false
        this.nextButtonTarget.classList.remove('opacity-50', 'cursor-not-allowed')
      }

    } catch (error) {
      // Handle location denied
      const locationStep = this.onboardingTarget.querySelector('#location-permission-step')
      if (locationStep) {
        locationStep.innerHTML = `
          <div class="text-center">
            <div class="text-6xl mb-4">❌</div>
            <h3 class="text-xl font-bold mb-2">Location Access Required</h3>
            <p class="text-gray-600 mb-4">We need location access to verify poster placements. Please allow location access and try again.</p>
            <button onclick="this.requestLocationPermission()" 
                    class="bg-blue-600 text-white px-4 py-2 rounded-lg font-semibold">
              Try Again
            </button>
          </div>
        `
      }
    }
  }

  // Quiz answer handlers (called via Stimulus action)
  selectAnswer(event) {
    const button = event.currentTarget
    const isCorrect = button.dataset.isCorrect === 'true'
    
    // Reset all buttons in this question
    const questionDiv = button.closest('.question')
    const allButtons = questionDiv.querySelectorAll('button[data-answer]')
    allButtons.forEach(btn => {
      btn.classList.remove('ring-2', 'ring-green-500', 'ring-red-500', 'bg-green-50', 'bg-red-50')
      btn.innerHTML = btn.innerHTML.replace(' ✅', '').replace(' ❌', '')
    })

    // Style the selected button
    if (isCorrect) {
      button.classList.add('ring-2', 'ring-green-500', 'bg-green-50')
      button.innerHTML += ' ✅'
    } else {
      button.classList.add('ring-2', 'ring-red-500', 'bg-red-50')
      button.innerHTML += ' ❌'
    }

    // Check if all questions are answered correctly
    setTimeout(() => {
      this.checkQuizCompletion()
    }, 500)
  }

  // Check if quiz is complete
  checkQuizCompletion() {
    const questions = this.onboardingTarget.querySelectorAll('.question')
    let allCorrect = true

    questions.forEach(question => {
      const correctButton = question.querySelector('button[data-correct="true"].ring-green-500')
      if (!correctButton) {
        allCorrect = false
      }
    })

    if (allCorrect && this.hasNextButtonTarget) {
      this.nextButtonTarget.disabled = false
      this.nextButtonTarget.classList.remove('opacity-50', 'cursor-not-allowed')
    }
  }

  // Set up network event listeners
  setupNetworkListeners() {
    // Retry failed uploads when coming back online
    window.addEventListener('online', () => {
      this.queue
        .filter(item => item.status === 'upload_failed')
        .forEach(item => this.uploadQueueItem(item))
    })

    // Auto-upload ready items when online
    if (navigator.onLine) {
      this.queue
        .filter(item => item.status === 'ready')
        .forEach(item => this.uploadQueueItem(item))
    }
  }
}
