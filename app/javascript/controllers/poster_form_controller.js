import { Controller } from "@hotwired/stimulus"
import { openDB } from "idb"

// Database configuration
const DB_NAME = "posterUploader"
const DB_VERSION = 3
const QUEUE_STORE = "uploadQueue"

// Image processing configuration
const MAX_WIDTH = 1920 // Full HD max width - enough for QR code scanning
const MAX_HEIGHT = 1920 // Max height as well
const WEBP_QUALITY = 0.75 // More aggressive compression
const TARGET_SIZE_MB = 1 // Target max file size in MB
const WEBP_FORMAT = "image/webp"

/**
 * Modular logger for debugging and monitoring
 */
class Logger {
  constructor(component, level = 'info') {
    this.component = component
    this.level = level
    this.levels = { debug: 0, info: 1, warn: 2, error: 3 }
  }

  log(level, message, data = {}) {
    if (this.levels[level] >= this.levels[this.level]) {
      const timestamp = new Date().toISOString()
      const prefix = `[${timestamp}][${this.component}][${level.toUpperCase()}]`
      
      if (Object.keys(data).length > 0) {
        console[level](`${prefix} ${message}`, data)
      } else {
        console[level](`${prefix} ${message}`)
      }
    }
  }

  debug(message, data) { this.log('debug', message, data) }
  info(message, data) { this.log('info', message, data) }
  warn(message, data) { this.log('warn', message, data) }
  error(message, data) { this.log('error', message, data) }
}

/**
 * Image processing utilities
 */
class ImageProcessor {
  constructor(logger) {
    this.logger = logger
  }

  async compressToWebP(file) {
    this.logger.debug('Starting image compression', {
      originalSize: file.size,
      originalType: file.type
    })

    try {
      const bitmap = await createImageBitmap(file)
      
      // Calculate scale to fit within both max width and height
      const scaleWidth = Math.min(1, MAX_WIDTH / bitmap.width)
      const scaleHeight = Math.min(1, MAX_HEIGHT / bitmap.height)
      const scale = Math.min(scaleWidth, scaleHeight)
      
      const newWidth = Math.floor(bitmap.width * scale)
      const newHeight = Math.floor(bitmap.height * scale)
      
      const canvas = new OffscreenCanvas(newWidth, newHeight)
      const ctx = canvas.getContext("2d")
      ctx.drawImage(bitmap, 0, 0, newWidth, newHeight)
      
      // Start with target quality and reduce if file is still too large
      let quality = WEBP_QUALITY
      let compressedBlob
      const targetSizeBytes = TARGET_SIZE_MB * 1024 * 1024
      
      do {
        compressedBlob = await canvas.convertToBlob({
          type: WEBP_FORMAT,
          quality: quality
        })
        
        // If still too large and quality can be reduced, try again
        if (compressedBlob.size > targetSizeBytes && quality > 0.3) {
          quality -= 0.1
          this.logger.debug('Reducing quality for better compression', { 
            currentSize: compressedBlob.size, 
            targetSize: targetSizeBytes,
            newQuality: quality 
          })
        } else {
          break
        }
      } while (quality > 0.3)

      const compressionRatio = ((1 - compressedBlob.size / file.size) * 100).toFixed(1)
      
      this.logger.info('Image compression completed', {
        originalSize: file.size,
        compressedSize: compressedBlob.size,
        compressionRatio: compressionRatio + '%',
        finalDimensions: `${newWidth}x${newHeight}`,
        finalQuality: quality
      })

      return compressedBlob
    } catch (error) {
      this.logger.error('Image compression failed', { error: error.message })
      throw new Error(`Image compression failed: ${error.message}`)
    }
  }

  async blobToBase64(blob) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader()
      reader.onloadend = () => resolve(reader.result)
      reader.onerror = () => reject(new Error('Failed to convert blob to base64'))
      reader.readAsDataURL(blob)
    })
  }


}

/**
 * IndexedDB queue manager
 */
class QueueManager {
  constructor(logger) {
    this.logger = logger
    this.db = null
  }

  async initialize() {
    this.logger.debug('Initializing IndexedDB')
    
    this.db = await openDB(DB_NAME, DB_VERSION, {
      upgrade(db, oldVersion, newVersion, transaction) {
        // Create queue store if it doesn't exist
        if (!db.objectStoreNames.contains(QUEUE_STORE)) {
          const store = db.createObjectStore(QUEUE_STORE, { keyPath: "id" })
          store.createIndex("createdAt", "createdAt")
          store.createIndex("state", "state")
        }
      }
    })

    this.logger.info('IndexedDB initialized successfully')
  }

  async enqueue(item) {
    if (!this.db) throw new Error('Database not initialized')
    
    this.logger.debug('Enqueueing item', { itemId: item.id })
    
    const tx = this.db.transaction(QUEUE_STORE, 'readwrite')
    await tx.objectStore(QUEUE_STORE).put(item)
    await tx.done
    
    this.logger.info('Item enqueued successfully', { itemId: item.id })
  }

  async dequeue(id) {
    if (!this.db) throw new Error('Database not initialized')
    
    this.logger.debug('Dequeuing item', { itemId: id })
    
    const tx = this.db.transaction(QUEUE_STORE, 'readwrite')
    await tx.objectStore(QUEUE_STORE).delete(id)
    await tx.done
    
    this.logger.info('Item dequeued successfully', { itemId: id })
  }

  async updateItem(item) {
    if (!this.db) throw new Error('Database not initialized')
    
    const tx = this.db.transaction(QUEUE_STORE, 'readwrite')
    await tx.objectStore(QUEUE_STORE).put(item)
    await tx.done
  }

  async getItem(id) {
    if (!this.db) throw new Error('Database not initialized')
    
    const tx = this.db.transaction(QUEUE_STORE, 'readonly')
    return await tx.objectStore(QUEUE_STORE).get(id)
  }

  async getAllItems() {
    if (!this.db) throw new Error('Database not initialized')
    
    const tx = this.db.transaction(QUEUE_STORE, 'readonly')
    const items = await tx.objectStore(QUEUE_STORE).getAll()
    
    // Sort by creation time, newest first
    return items.sort((a, b) => b.createdAt - a.createdAt)
  }

  async getQueuedItems() {
    const allItems = await this.getAllItems()
    return allItems.filter(item => item.state === 'queued')
  }
}

/**
 * Network upload manager
 */
class UploadManager {
  constructor(logger, csrfToken) {
    this.logger = logger
    this.csrfToken = csrfToken
    this.isUploading = false
  }

  async uploadItem(item, onProgress) {
    this.logger.info('Starting upload', { itemId: item.id })

    // Create FormData with file upload
    const formData = new FormData()
    
    // Convert blob to File object
    const file = new File([item.compressedBlob], 'poster.webp', { 
      type: 'image/webp' 
    })
    
    formData.append('poster[image]', file)
    formData.append('poster[latitude]', item.latitude.toString())
    formData.append('poster[longitude]', item.longitude.toString())

    return new Promise((resolve) => {
      const xhr = new XMLHttpRequest()
      
      // Set a 30 second timeout
      xhr.timeout = 30000
      
      xhr.open('POST', '/posters')
      xhr.setRequestHeader('X-CSRF-Token', this.csrfToken)
      xhr.setRequestHeader('Accept', 'application/json')
      // Don't set Content-Type - let browser set it with boundary for multipart/form-data
      xhr.responseType = 'json'

      // Track upload progress
      xhr.upload.onprogress = (event) => {
        if (event.lengthComputable) {
          const progress = Math.round((event.loaded / event.total) * 100)
          this.logger.debug('Upload progress', { itemId: item.id, progress })
          onProgress?.(progress)
        }
      }

      xhr.onload = () => {
        const success = xhr.status >= 200 && xhr.status < 300
        
        this.logger.info('Upload completed', {
          itemId: item.id,
          status: xhr.status,
          success,
          response: xhr.response
        })

        resolve({
          success,
          status: xhr.status,
          response: xhr.response,
          isNetworkError: false
        })
      }

      xhr.onerror = () => {
        this.logger.warn('Upload network error', { itemId: item.id })
        
        resolve({
          success: false,
          status: 0,
          response: null,
          isNetworkError: true
        })
      }

      xhr.ontimeout = () => {
        this.logger.warn('Upload timeout', { itemId: item.id })
        
        resolve({
          success: false,
          status: 0,
          response: { error: 'Upload timeout' },
          isNetworkError: true
        })
      }

      xhr.send(formData)
    })
  }

  async blobToBase64(blob) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader()
      reader.onloadend = () => resolve(reader.result)
      reader.onerror = () => reject(new Error('Failed to convert blob to base64'))
      reader.readAsDataURL(blob)
    })
  }
}

/**
 * Main Stimulus controller
 */
export default class extends Controller {
  static targets = [
    "fileInput", "takePhotoButton", "queue", "queueContainer", "queueCount",
    "emptyState", "connectionStatus", "connectionIndicator", "connectionText",
    "latitude", "longitude", "loadingOverlay", "loadingText"
  ]

  async connect() {
    // Initialize logger
    this.logger = new Logger('PosterForm', 'debug')
    this.logger.info('Controller connecting')

    try {
      // Verify required targets exist
      const requiredTargets = ['fileInput', 'takePhotoButton', 'queue', 'queueCount']
      const missingTargets = requiredTargets.filter(target => !this[`has${target.charAt(0).toUpperCase() + target.slice(1)}Target`])
      
      if (missingTargets.length > 0) {
        throw new Error(`Missing required targets: ${missingTargets.join(', ')}`)
      }

      // Initialize components
      this.imageProcessor = new ImageProcessor(this.logger)
      this.queueManager = new QueueManager(this.logger)
      this.blobUrlCache = new Map()
      
      // Get CSRF token
      this.csrfToken = document.querySelector("meta[name='csrf-token']")?.content
      if (!this.csrfToken) {
        throw new Error('CSRF token not found')
      }

      this.uploadManager = new UploadManager(this.logger, this.csrfToken)

      // Initialize database
      await this.queueManager.initialize()

      // Setup connection monitoring
      this.setupConnectionMonitoring()

      // Render existing queue and start processing
      try {
        await this.renderQueue()
        this.processQueue()
      } catch (renderError) {
        this.logger.warn('Initial render failed, clearing queue', { error: renderError.message })
        // Clear any corrupted queue data
        const tx = this.db.transaction(QUEUE_STORE, 'readwrite')
        await tx.objectStore(QUEUE_STORE).clear()
        await tx.done
        // Try rendering empty queue
        await this.renderQueue()
      }

      this.logger.info('Controller connected successfully')
    } catch (error) {
      this.logger.error('Controller connection failed', { error: error.message })
      this.showError('Failed to initialize uploader: ' + error.message)
    }
  }

  disconnect() {
    this.logger.info('Controller disconnecting')
    
    // Clean up blob URLs
    for (const url of this.blobUrlCache.values()) {
      URL.revokeObjectURL(url)
    }
    this.blobUrlCache.clear()
  }

  // Event handlers
  takePhoto() {
    this.logger.debug('Take photo button clicked')
    this.fileInputTarget.click()
  }

  async fileSelected(event) {
    const file = event.target.files[0]
    if (!file) return

    this.logger.info('File selected', {
      name: file.name,
      size: file.size,
      type: file.type
    })

    try {
      this.showLoading('Getting location...')
      
      // Get location first
      await this.getCurrentLocation()
      
      this.showLoading('Processing image...')
      
      // Process the image
      await this.processAndEnqueueImage(file)
      
      // Re-render queue and process
      await this.renderQueue()
      this.processQueue()

    } catch (error) {
      this.logger.error('File processing failed', { error: error.message })
      this.showError('Failed to process image: ' + error.message)
    } finally {
      this.hideLoading()
      // Reset file input
      event.target.value = ''
    }
  }

  async retry(event) {
    const itemId = event.target.dataset.id
    this.logger.info('Retry requested', { itemId })

    try {
      const item = await this.queueManager.getItem(itemId)
      if (!item || item.state !== 'failed') return

      // Reset item state
      item.state = 'queued'
      item.error = null
      item.progress = 0
      
      await this.queueManager.updateItem(item)
      await this.renderQueue()
      
      // Process the queue
      this.processQueue()
      
    } catch (error) {
      this.logger.error('Retry failed', { error: error.message, itemId })
    }
  }

  async deleteItem(event) {
    const itemId = event.target.dataset.id
    this.logger.info('Delete requested', { itemId })

    try {
      // Clean up blob URL
      const cachedUrl = this.blobUrlCache.get(itemId)
      if (cachedUrl) {
        URL.revokeObjectURL(cachedUrl)
        this.blobUrlCache.delete(itemId)
      }

      // Remove from database
      await this.queueManager.dequeue(itemId)
      await this.renderQueue()
      
    } catch (error) {
      this.logger.error('Delete failed', { error: error.message, itemId })
    }
  }

  // Core functionality
  async getCurrentLocation() {
    return new Promise((resolve, reject) => {
      if (!navigator.geolocation) {
        reject(new Error('Geolocation not supported'))
        return
      }

      const options = {
        enableHighAccuracy: true,
        timeout: 15000,
        maximumAge: 60000
      }

      navigator.geolocation.getCurrentPosition(
        (position) => {
          this.latitudeTarget.value = position.coords.latitude
          this.longitudeTarget.value = position.coords.longitude
          
          this.logger.info('Location obtained', {
            latitude: position.coords.latitude,
            longitude: position.coords.longitude,
            accuracy: position.coords.accuracy
          })
          
          resolve(position)
        },
        (error) => {
          this.logger.error('Location error', { error: error.message })
          reject(new Error('Location access denied or failed'))
        },
        options
      )
    })
  }

  async processAndEnqueueImage(file) {
    // Compress image
    const compressedBlob = await this.imageProcessor.compressToWebP(file)
    
    // Create queue item - backend will validate QR code
    const queueItem = {
      id: crypto.randomUUID(),
      originalFile: file,
      compressedBlob: compressedBlob,
      latitude: parseFloat(this.latitudeTarget.value),
      longitude: parseFloat(this.longitudeTarget.value),
      state: 'queued',
      error: null,
      progress: 0,
      createdAt: Date.now()
    }

    // Store in database
    await this.queueManager.enqueue(queueItem)
    
    this.logger.info('Image processed and enqueued', {
      itemId: queueItem.id,
      state: queueItem.state
    })
  }

  async processQueue() {
    if (this.uploadManager.isUploading) {
      this.logger.debug('Upload already in progress')
      return
    }

    this.uploadManager.isUploading = true
    
    try {
      const queuedItems = await this.queueManager.getQueuedItems()
      
      this.logger.info('Processing queue', { 
        queuedItems: queuedItems.length,
        online: navigator.onLine 
      })

      if (!navigator.onLine || queuedItems.length === 0) {
        return
      }

      for (const item of queuedItems) {
        await this.uploadItem(item)
      }
      
    } catch (error) {
      this.logger.error('Queue processing failed', { error: error.message })
    } finally {
      this.uploadManager.isUploading = false
    }
  }

  async uploadItem(item) {
    try {
      // Update state to uploading
      item.state = 'uploading'
      item.progress = 0
      await this.queueManager.updateItem(item)
      await this.renderQueue()

      // Perform upload
      const result = await this.uploadManager.uploadItem(item, async (progress) => {
        item.progress = progress
        await this.queueManager.updateItem(item)
        this.updateProgressDisplay(item.id, progress)
      })

      // Handle result
      if (result.success) {
        item.state = 'success'
        item.progress = 100
        this.logger.info('Upload successful', { itemId: item.id })
        
        // Clean up successful uploads after a delay
        setTimeout(() => {
          this.queueManager.dequeue(item.id).then(() => this.renderQueue())
        }, 3000)
        
      } else if (result.isNetworkError) {
        // Network error - requeue for retry
        item.state = 'queued'
        item.progress = 0
        this.logger.warn('Network error, requeued', { itemId: item.id })
        
      } else {
        // Server error - mark as failed
        item.state = 'failed'
        item.error = result.response?.error || `Server error (${result.status})`
        item.progress = 0
        this.logger.error('Upload failed', { 
          itemId: item.id, 
          error: item.error 
        })
      }

      await this.queueManager.updateItem(item)
      await this.renderQueue()

    } catch (error) {
      this.logger.error('Upload item failed', { 
        itemId: item.id, 
        error: error.message 
      })
      
      item.state = 'failed'
      item.error = 'Upload failed: ' + error.message
      await this.queueManager.updateItem(item)
      await this.renderQueue()
    }
  }

  // UI Methods
  async renderQueue() {
    const items = await this.queueManager.getAllItems()
    
    this.logger.debug('Rendering queue', { itemCount: items.length })

    // Update queue count
    this.queueCountTarget.textContent = `${items.length} item${items.length !== 1 ? 's' : ''}`

    if (items.length === 0) {
      if (this.hasEmptyStateTarget) {
        this.emptyStateTarget.classList.remove('hidden')
      }
      this.queueTarget.innerHTML = ''
      return
    }

    if (this.hasEmptyStateTarget) {
      this.emptyStateTarget.classList.add('hidden')
    }

    // Render items
    const html = items.map(item => this.renderQueueItem(item)).join('')
    this.queueTarget.innerHTML = html
  }

  renderQueueItem(item) {
    // Get or create blob URL
    let imageUrl = this.blobUrlCache.get(item.id)
    if (!imageUrl && item.compressedBlob) {
      imageUrl = URL.createObjectURL(item.compressedBlob)
      this.blobUrlCache.set(item.id, imageUrl)
    }

    const stateConfig = {
      queued: { badge: 'Queued', badgeClass: 'bg-blue-100 text-blue-800' },
      uploading: { badge: `${item.progress}%`, badgeClass: 'bg-yellow-100 text-yellow-800' },
      success: { badge: '✅ Uploaded', badgeClass: 'bg-green-100 text-green-800' },
      failed: { badge: '❌ Failed', badgeClass: 'bg-red-100 text-red-800' },
      invalid: { badge: '⚠️ Invalid', badgeClass: 'bg-orange-100 text-orange-800' }
    }

    const config = stateConfig[item.state] || stateConfig.queued
    
    const progressBar = item.state === 'uploading' ? 
      `<div class="h-1 bg-gray-200 rounded-full mt-2">
         <div class="h-1 bg-blue-500 rounded-full transition-all duration-300" 
              style="width: ${item.progress}%"
              data-progress-bar="${item.id}"></div>
       </div>` : ''

    const retryButton = item.state === 'failed' ?
      `<button class="text-blue-600 hover:text-blue-800 text-sm mr-2"
               data-id="${item.id}"
               data-action="click->poster-form#retry">
         Retry
       </button>` : ''

    const errorMessage = item.error ?
      `<p class="text-xs text-red-600 mt-1">${item.error}</p>` : ''

    return `
      <div class="flex items-center space-x-3 p-3 bg-gray-50 rounded-lg border"
           data-queue-item="${item.id}">
        <img src="${imageUrl || 'data:image/svg+xml;base64,PHN2ZyB3aWR0aD0iNjQiIGhlaWdodD0iNjQiIHZpZXdCb3g9IjAgMCA2NCA2NCIgZmlsbD0ibm9uZSIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj4KPHJlY3Qgd2lkdGg9IjY0IiBoZWlnaHQ9IjY0IiBmaWxsPSIjRjNGNEY2Ii8+CjxwYXRoIGQ9Ik0zMiAyMEM0NC40MiAyMCA1NCAyNS41OCA1NCAzMkM1NCAzOC40MiA0OC40MiA0NCAzMiA0NEMxOS41OCA0NCAxNCAzOC40MiAxNCAzMkMxNCAyNS41OCAxOS41OCAyMCAzMiAyMFoiIGZpbGw9IiNEMUQ1REIiLz4KPC9zdmc+'}"
             class="w-16 h-16 object-cover rounded border"
             alt="Poster preview" />
        
        <div class="flex-1 min-w-0">
          <div class="flex items-center space-x-2 mb-1">
            <span class="inline-block px-2 py-1 text-xs font-medium rounded-full ${config.badgeClass}"
                  data-badge="${item.id}">
              ${config.badge}
            </span>
            <span class="text-xs text-gray-500">
              ${new Date(item.createdAt).toLocaleTimeString()}
            </span>
          </div>
          ${errorMessage}
          ${progressBar}
        </div>
        
        <div class="flex items-center space-x-1">
          ${retryButton}
          <button class="text-gray-400 hover:text-red-600 text-lg"
                  data-id="${item.id}"
                  data-action="click->poster-form#deleteItem">
            ×
          </button>
        </div>
      </div>
    `
  }

  updateProgressDisplay(itemId, progress) {
    const progressBar = this.queueTarget.querySelector(`[data-progress-bar="${itemId}"]`)
    const badge = this.queueTarget.querySelector(`[data-badge="${itemId}"]`)
    
    if (progressBar) {
      progressBar.style.width = `${progress}%`
    }
    
    if (badge) {
      badge.textContent = `${progress}%`
    }
  }

  setupConnectionMonitoring() {
    const updateConnectionStatus = () => {
      const isOnline = navigator.onLine
      
      this.connectionIndicatorTarget.className = isOnline
        ? 'w-2 h-2 bg-green-500 rounded-full'
        : 'w-2 h-2 bg-red-500 rounded-full'
      
      this.connectionTextTarget.textContent = isOnline ? 'Online' : 'Offline'
      
      this.logger.info('Connection status changed', { online: isOnline })
    }

    // Initial status
    updateConnectionStatus()

    // Listen for changes
    window.addEventListener('online', () => {
      updateConnectionStatus()
      this.processQueue() // Process queue when coming back online
    })
    
    window.addEventListener('offline', updateConnectionStatus)
  }

  showLoading(text) {
    this.loadingTextTarget.textContent = text
    this.loadingOverlayTarget.classList.remove('hidden')
  }

  hideLoading() {
    this.loadingOverlayTarget.classList.add('hidden')
  }

  showError(message) {
    // Create a temporary error message
    const errorDiv = document.createElement('div')
    errorDiv.className = 'fixed top-4 left-1/2 transform -translate-x-1/2 bg-red-500 text-white px-4 py-2 rounded-lg shadow-lg z-50'
    errorDiv.textContent = message
    
    document.body.appendChild(errorDiv)
    
    setTimeout(() => {
      errorDiv.remove()
    }, 5000)
  }
}
