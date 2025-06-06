import { Controller } from "@hotwired/stimulus"
import indexedDBManager from "utils/indexed_db_manager"
import imageCompressor from "utils/image_compressor"
import qrScanner from "utils/qr_scanner"

/**
 * Enhanced Poster Queue Controller with IndexedDB Storage
 * Replaces localStorage-based poster_queue_controller.js
 */
export default class extends Controller {
  static targets = ["captureButton", "queueContainer", "queueCount", "onboarding", "step", "nextButton", "prevButton"]
  static values = { currentStep: Number }

  async connect() {
    console.log('Enhanced poster queue controller connected')
    
    // Initialize utilities
    await this.initializeDatabase()
    await this.initializeQueue()
    
    this.setupNetworkListeners()
    this.detectMobile()
    this.checkFirstTimeUser()
    
    // Test QR scanners on load
    qrScanner.testScanners()
  }

  async disconnect() {
    // Cleanup old items when controller disconnects
    await indexedDBManager.cleanupOldItems(24)
  }

  /**
   * Initialize IndexedDB
   */
  async initializeDatabase() {
    try {
      await indexedDBManager.init()
      console.log('IndexedDB initialized successfully')
      
      // Log storage info
      const info = await indexedDBManager.getStorageInfo()
      console.log('Current storage:', info)
    } catch (error) {
      console.error('Failed to initialize IndexedDB:', error)
      // Could fall back to localStorage here if needed
    }
  }

  /**
   * Initialize queue from IndexedDB
   */
  async initializeQueue() {
    try {
      this.queue = await indexedDBManager.getAllQueueItems()
      console.log(`Loaded ${this.queue.length} items from IndexedDB`)
      this.renderQueue()
    } catch (error) {
      console.error('Failed to load queue from IndexedDB:', error)
      this.queue = []
    }
  }

  /**
   * Detect mobile device
   */
  detectMobile() {
    this.isMobile = /Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(navigator.userAgent) ||
      (navigator.maxTouchPoints && navigator.maxTouchPoints > 2 && /MacIntel/.test(navigator.platform))
    console.log('Mobile device detected:', this.isMobile)
  }

  /**
   * Check if first time user
   */
  checkFirstTimeUser() {
    const hasSeenOnboarding = localStorage.getItem('poster_onboarding_completed')
    console.log('Checking first time user:', hasSeenOnboarding)

    if (!hasSeenOnboarding) {
      console.log('Showing onboarding')
      this.showOnboarding()
    } else {
      console.log('Onboarding complete')
      if (this.isMobile) {
        this.setupGeolocation()
      } else {
        this.showDesktopMessage()
      }
    }
  }

  /**
   * Set up geolocation
   */
  setupGeolocation() {
    console.log('Setting up geolocation')
    this.hasLocation = false
    this.showLocationStatus()
    this.getLocation()
  }

  /**
   * Show location status
   */
  showLocationStatus() {
    const locationStatus = document.getElementById('location-status')
    if (locationStatus) {
      locationStatus.style.display = 'block'
    }
  }

  /**
   * Get current location
   */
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

  /**
   * Hide location status
   */
  hideLocationStatus() {
    const locationStatus = document.getElementById('location-status')
    if (locationStatus) {
      locationStatus.style.display = 'none'
    }
  }

  /**
   * Show location error
   */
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

  /**
   * Get location error message
   */
  getLocationErrorMessage(error) {
    switch (error.code) {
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

  /**
   * Capture photo button clicked
   */
  async capturePhoto() {
    if (!this.isMobile) {
      alert('Photo capture is only available on mobile devices. Please open this page on your phone.')
      return
    }

    if (!this.hasLocation) {
      alert('Please wait for location to be detected')
      return
    }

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

  /**
   * Process captured photo with enhanced workflow
   */
  async processPhoto(file) {
    const queueItem = {
      id: Date.now().toString(),
      status: 'processing',
      timestamp: new Date().toISOString(),
      location: this.currentLocation,
      error: null,
      qrCodeFound: false,
      originalFilename: file.name,
      originalSize: file.size
    }

    // Add to queue and update UI immediately
    this.queue.push(queueItem)
    await indexedDBManager.addQueueItem(queueItem)
    this.renderQueue()

    try {
      // Step 1: Validate image
      const validation = imageCompressor.validateImage(file)
      if (!validation.valid) {
        throw new Error(validation.errors.join(', '))
      }

      // Step 2: Scan for QR code first (on original image)
      queueItem.status = 'scanning_qr'
      await this.updateQueueItem(queueItem)

      try {
        const qrResult = await qrScanner.scanImageWithPreprocessing(file)
        queueItem.qrCodeFound = true
        queueItem.qrCodeData = qrResult.substring(0, 100)
        console.log('QR code detected:', qrResult)
      } catch (qrError) {
        queueItem.status = 'qr_failed'
        queueItem.error = 'No QR code detected in photo'
        await this.updateQueueItem(queueItem)
        return
      }

      // Step 3: Compress and store images
      queueItem.status = 'compressing'
      await this.updateQueueItem(queueItem)

      const { thumbnailBlob, uploadBlob, originalSize, compressionRatio } = 
        await imageCompressor.processImage(file)

      // Store compressed images in IndexedDB
      await indexedDBManager.storeImageData(
        queueItem.id, 
        thumbnailBlob, 
        uploadBlob, 
        originalSize
      )

      queueItem.compressionRatio = compressionRatio
      queueItem.thumbnailSize = thumbnailBlob.size
      queueItem.uploadSize = uploadBlob.size
      queueItem.status = 'ready'

      // Auto-upload if online
      if (navigator.onLine) {
        await this.uploadQueueItem(queueItem)
      }

    } catch (error) {
      queueItem.status = 'error'
      queueItem.error = error.message
      console.error('Photo processing error:', error)
    }

    await this.updateQueueItem(queueItem)
  }

  /**
   * Update queue item in both memory and IndexedDB
   */
  async updateQueueItem(item) {
    // Update in memory
    const index = this.queue.findIndex(q => q.id === item.id)
    if (index !== -1) {
      this.queue[index] = item
    }

    // Update in IndexedDB
    await indexedDBManager.updateQueueItem(item)
    this.renderQueue()
  }

  /**
   * Upload queue item
   */
  async uploadQueueItem(queueItem) {
    queueItem.status = 'uploading'
    await this.updateQueueItem(queueItem)

    try {
      // Get upload blob from IndexedDB
      const uploadBlob = await indexedDBManager.getUploadBlob(queueItem.id)
      if (!uploadBlob) {
        throw new Error('Upload image not found in storage')
      }

      // Convert to File for upload
      const file = new File([uploadBlob], `poster_${queueItem.id}.jpg`, { type: 'image/jpeg' })
      
      const formData = new FormData()
      formData.append('poster[image]', file)
      formData.append('poster[latitude]', queueItem.location.latitude)
      formData.append('poster[longitude]', queueItem.location.longitude)

      const csrfToken = document.querySelector('meta[name="csrf-token"]')?.getAttribute('content')
      const headers = {}
      if (csrfToken) {
        headers['X-CSRF-Token'] = csrfToken
      }

      const response = await fetch('/posters', {
        method: 'POST',
        body: formData,
        headers: headers
      })

      if (response.ok) {
        queueItem.status = 'uploaded'
        queueItem.uploadedAt = new Date().toISOString()
        await this.updateQueueItem(queueItem)
        
        // Remove from queue after 5 seconds
        setTimeout(() => {
          this.removeFromQueueById(queueItem.id)
        }, 5000)
      } else {
        throw new Error(`Upload failed with status ${response.status}`)
      }

    } catch (error) {
      queueItem.status = 'upload_failed'
      queueItem.error = 'Upload failed - will retry automatically'
      console.error('Upload error:', error)
      await this.updateQueueItem(queueItem)
    }
  }

  /**
   * Retry failed upload
   */
  async retryUpload(event) {
    const itemId = event.currentTarget.dataset.itemId
    const queueItem = this.queue.find(item => item.id === itemId)
    if (queueItem && queueItem.status === 'upload_failed') {
      await this.uploadQueueItem(queueItem)
    }
  }

  /**
   * Retake photo for QR failure
   */
  async retakePhoto(event) {
    const itemId = event.currentTarget.dataset.itemId
    await this.removeFromQueueById(itemId)
    this.capturePhoto()
  }

  /**
   * Remove item from queue
   */
  async removeFromQueue(event) {
    const itemId = event.currentTarget.dataset.itemId
    await this.removeFromQueueById(itemId)
  }

  /**
   * Remove item by ID
   */
  async removeFromQueueById(itemId) {
    console.log('Removing item from queue:', itemId)
    
    // Remove from memory
    this.queue = this.queue.filter(item => item.id !== itemId)
    
    // Remove from IndexedDB (includes image data)
    await indexedDBManager.deleteQueueItem(itemId)
    
    this.renderQueue()
  }

  /**
   * Render queue in UI
   */
  renderQueue() {
    this.updateQueueCount()
    this.renderQueueItems()
  }

  /**
   * Update queue count
   */
  updateQueueCount() {
    const activeItems = this.queue.filter(item =>
      !['uploaded', 'qr_failed'].includes(item.status)
    ).length

    if (this.hasQueueCountTarget) {
      this.queueCountTarget.textContent = activeItems
      this.queueCountTarget.style.display = activeItems > 0 ? 'inline' : 'none'
    }
  }

  /**
   * Render queue items
   */
  async renderQueueItems() {
    if (!this.hasQueueContainerTarget) return

    const htmlPromises = this.queue.map(item => this.renderQueueItem(item))
    const htmlArray = await Promise.all(htmlPromises)
    this.queueContainerTarget.innerHTML = htmlArray.join('')
  }

  /**
   * Render individual queue item
   */
  async renderQueueItem(item) {
    const statusIcons = {
      processing: '🔄',
      scanning_qr: '📱',
      compressing: '🗜️',
      qr_failed: '❌',
      ready: '⏳',
      uploading: '📤',
      uploaded: '✅',
      error: '❌',
      upload_failed: '🔄'
    }

    const statusColors = {
      processing: 'border-blue-300 bg-blue-50',
      scanning_qr: 'border-purple-300 bg-purple-50',
      compressing: 'border-indigo-300 bg-indigo-50',
      qr_failed: 'border-red-300 bg-red-50',
      ready: 'border-yellow-300 bg-yellow-50',
      uploading: 'border-blue-300 bg-blue-50',
      uploaded: 'border-green-300 bg-green-50',
      error: 'border-red-300 bg-red-50',
      upload_failed: 'border-orange-300 bg-orange-50'
    }

    const retryButton = item.status === 'upload_failed' ?
      `<button data-action="click->poster-queue#retryUpload" 
               data-item-id="${item.id}"
               class="text-xs bg-orange-600 text-white px-2 py-1 rounded mt-1">Retry Upload</button>` :
      item.status === 'qr_failed' ?
        `<button data-action="click->poster-queue#retakePhoto" 
                 data-item-id="${item.id}"
                 class="text-xs bg-red-600 text-white px-2 py-1 rounded mt-1">Retake Photo</button>` : ''

    // Get thumbnail for display
    let thumbnail = `<div class="w-12 h-12 bg-gray-200 rounded border mr-3 flex items-center justify-center">
                      <span class="text-gray-400 text-xs">📷</span>
                     </div>`

    if (item.status !== 'processing' && item.status !== 'scanning_qr') {
      try {
        const thumbnailBlob = await indexedDBManager.getThumbnailBlob(item.id)
        if (thumbnailBlob) {
          const thumbnailUrl = URL.createObjectURL(thumbnailBlob)
          thumbnail = `<img src="${thumbnailUrl}" alt="Poster preview" 
                          class="w-12 h-12 object-cover rounded border mr-3">`
        }
      } catch (error) {
        console.error('Failed to load thumbnail:', error)
      }
    }

    // Additional info for compressed items
    const compressionInfo = item.compressionRatio ? 
      `<div class="text-xs text-blue-600 mt-1">📦 Compressed ${item.compressionRatio}% 
       (${Math.round(item.uploadSize / 1024)}KB)</div>` : ''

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
        ${item.qrCodeFound && item.qrCodeData ? 
          `<div class="text-xs text-green-600 mt-2">✓ QR code: ${item.qrCodeData.substring(0, 40)}${item.qrCodeData.length > 40 ? '...' : ''}</div>` : ''}
        ${compressionInfo}
        ${retryButton}
      </div>
    `
  }

  /**
   * Get human-readable status text
   */
  getStatusText(status) {
    const statusTexts = {
      processing: 'Processing photo...',
      scanning_qr: 'Scanning for QR code...',
      compressing: 'Compressing image...',
      qr_failed: 'No QR code found',
      ready: 'Ready to upload',
      uploading: 'Uploading...',
      uploaded: 'Uploaded successfully!',
      error: 'Photo rejected',
      upload_failed: 'Upload failed'
    }
    return statusTexts[status] || status
  }

  /**
   * Clear all items from queue
   */
  async clearAllQueue() {
    console.log('Clearing all queue items')
    this.queue = []
    await indexedDBManager.clearAll()
    this.renderQueue()
    console.log('Queue cleared')
  }

  /**
   * Show desktop message
   */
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
    this.updateCaptureButtonForDesktop()
  }

  /**
   * Update capture button for desktop
   */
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

  /**
   * Update capture button state
   */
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

  // Onboarding methods (same as original controller)
  showOnboarding() {
    console.log('showOnboarding called, hasOnboardingTarget:', this.hasOnboardingTarget)
    if (this.hasOnboardingTarget) {
      console.log('Showing onboarding modal')
      this.currentStepValue = 0
      this.onboardingTarget.style.display = 'block'
      this.initializeOnboarding()
    }
  }

  initializeOnboarding() {
    this.totalSteps = this.stepTargets.length
    this.showStep(0)
  }

  showStep(stepIndex) {
    this.stepTargets.forEach((step, index) => {
      step.style.display = index === stepIndex ? 'block' : 'none'
    })

    this.currentStepValue = stepIndex
    this.updateOnboardingButtons()
    this.updateStepCounter()

    if (this.stepTargets[stepIndex] && this.stepTargets[stepIndex].hasAttribute('data-quiz-step')) {
      this.nextButtonTarget.disabled = true
      this.nextButtonTarget.classList.add('opacity-50', 'cursor-not-allowed')
    }
  }

  nextStep() {
    if (this.currentStepValue < this.totalSteps - 1) {
      this.currentStepValue++
      this.showStep(this.currentStepValue)
    } else {
      this.completeOnboarding()
    }
  }

  prevStep() {
    if (this.currentStepValue > 0) {
      this.currentStepValue--
      this.showStep(this.currentStepValue)
    }
  }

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

  updateStepCounter() {
    const stepCounter = this.onboardingTarget.querySelector('[data-step-counter]')
    if (stepCounter) {
      stepCounter.textContent = this.currentStepValue + 1
    }
  }

  completeOnboarding() {
    localStorage.setItem('poster_onboarding_completed', 'true')

    if (this.hasOnboardingTarget) {
      this.onboardingTarget.style.display = 'none'
    }

    if (this.isMobile) {
      this.setupGeolocation()
    } else {
      this.showDesktopMessage()
    }
  }

  async requestLocationPermission() {
    try {
      const position = await new Promise((resolve, reject) => {
        navigator.geolocation.getCurrentPosition(resolve, reject, {
          enableHighAccuracy: true,
          timeout: 10000,
          maximumAge: 60000
        })
      })

      localStorage.setItem('location_permission_granted', 'true')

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

      if (this.hasNextButtonTarget) {
        this.nextButtonTarget.disabled = false
        this.nextButtonTarget.classList.remove('opacity-50', 'cursor-not-allowed')
      }

    } catch (error) {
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

  selectAnswer(event) {
    const button = event.currentTarget
    const isCorrect = button.dataset.isCorrect === 'true'

    const questionDiv = button.closest('.question')
    const allButtons = questionDiv.querySelectorAll('button[data-answer]')
    allButtons.forEach(btn => {
      btn.classList.remove('ring-2', 'ring-green-500', 'ring-red-500', 'bg-green-50', 'bg-red-50')
      btn.innerHTML = btn.innerHTML.replace(' ✅', '').replace(' ❌', '')
    })

    if (isCorrect) {
      button.classList.add('ring-2', 'ring-green-500', 'bg-green-50')
      button.innerHTML += ' ✅'
    } else {
      button.classList.add('ring-2', 'ring-red-500', 'bg-red-50')
      button.innerHTML += ' ❌'
    }

    setTimeout(() => {
      this.checkQuizCompletion()
    }, 500)
  }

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

  /**
   * Set up network event listeners
   */
  setupNetworkListeners() {
    window.addEventListener('online', async () => {
      const failedItems = this.queue.filter(item => item.status === 'upload_failed')
      for (const item of failedItems) {
        await this.uploadQueueItem(item)
      }

      const readyItems = this.queue.filter(item => item.status === 'ready')
      for (const item of readyItems) {
        await this.uploadQueueItem(item)
      }
    })
  }
}
