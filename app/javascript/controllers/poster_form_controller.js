import { Controller } from "@hotwired/stimulus"
import { openDB } from "idb"

// Database configuration
const DB_NAME = "posterUploader"
const DB_VERSION = 3
const QUEUE_STORE = "uploadQueue"

/**
 * Simple logger for debugging
 */
class Logger {
  constructor(component) {
    this.component = component
  }

  log(level, message, data = {}) {
    const timestamp = new Date().toISOString()
    const prefix = `[${timestamp}][${this.component}][${level.toUpperCase()}]`
    
    if (Object.keys(data).length > 0) {
      console[level](`${prefix} ${message}`, data)
    } else {
      console[level](`${prefix} ${message}`)
    }
  }

  debug(message, data) { this.log('debug', message, data) }
  info(message, data) { this.log('info', message, data) }
  warn(message, data) { this.log('warn', message, data) }
  error(message, data) { this.log('error', message, data) }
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
    this.db = await openDB(DB_NAME, DB_VERSION, {
      upgrade(db) {
        if (!db.objectStoreNames.contains(QUEUE_STORE)) {
          const store = db.createObjectStore(QUEUE_STORE, { keyPath: "id" })
          store.createIndex("createdAt", "createdAt")
          store.createIndex("state", "state")
        }
      }
    })
  }

  async enqueue(item) {
    const tx = this.db.transaction(QUEUE_STORE, 'readwrite')
    await tx.objectStore(QUEUE_STORE).put(item)
    await tx.done
  }

  async dequeue(id) {
    const tx = this.db.transaction(QUEUE_STORE, 'readwrite')
    await tx.objectStore(QUEUE_STORE).delete(id)
    await tx.done
  }

  async updateItem(item) {
    const tx = this.db.transaction(QUEUE_STORE, 'readwrite')
    await tx.objectStore(QUEUE_STORE).put(item)
    await tx.done
  }

  async getItem(id) {
    const tx = this.db.transaction(QUEUE_STORE, 'readonly')
    return await tx.objectStore(QUEUE_STORE).get(id)
  }

  async getAllItems() {
    const tx = this.db.transaction(QUEUE_STORE, 'readonly')
    const items = await tx.objectStore(QUEUE_STORE).getAll()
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
    const formData = new FormData()
    formData.append('poster[image]', item.file)
    formData.append('poster[latitude]', item.latitude.toString())
    formData.append('poster[longitude]', item.longitude.toString())

    return new Promise((resolve) => {
      const xhr = new XMLHttpRequest()
      xhr.timeout = 30000
      xhr.open('POST', '/posters')
      xhr.setRequestHeader('X-CSRF-Token', this.csrfToken)
      xhr.setRequestHeader('Accept', 'application/json')
      xhr.responseType = 'json'

      xhr.upload.onprogress = (event) => {
        if (event.lengthComputable) {
          const progress = Math.round((event.loaded / event.total) * 100)
          onProgress?.(progress)
        }
      }

      xhr.onload = () => {
        const success = xhr.status >= 200 && xhr.status < 300
        resolve({
          success,
          status: xhr.status,
          response: xhr.response,
          isNetworkError: false
        })
      }

      xhr.onerror = () => {
        resolve({
          success: false,
          status: 0,
          response: null,
          isNetworkError: true
        })
      }

      xhr.ontimeout = () => {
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
}

/**
 * Main Stimulus controller
 */
export default class extends Controller {
  static targets = [
    "fileInput", "takePhotoButton", "queue", "queueCount",
    "emptyState", "connectionIndicator", "connectionText",
    "latitude", "longitude", "loadingOverlay", "loadingText"
  ]

  async connect() {
    this.logger = new Logger('PosterForm')
    this.logger.info('Controller connecting')

    try {
      // Verify required targets exist
      const requiredTargets = ['fileInput', 'takePhotoButton', 'queue', 'queueCount']
      const missingTargets = requiredTargets.filter(target => 
        !this[`has${target.charAt(0).toUpperCase() + target.slice(1)}Target`]
      )
      
      if (missingTargets.length > 0) {
        throw new Error(`Missing required targets: ${missingTargets.join(', ')}`)
      }

      // Initialize components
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
      await this.renderQueue()
      this.processQueue()

      this.logger.info('Controller connected successfully')
    } catch (error) {
      this.logger.error('Controller connection failed', { error: error.message })
      this.showError('Failed to initialize uploader: ' + error.message)
    }
  }

  disconnect() {
    // Clean up blob URLs
    for (const url of this.blobUrlCache.values()) {
      URL.revokeObjectURL(url)
    }
    this.blobUrlCache.clear()
  }

  // Event handlers
  takePhoto() {
    this.fileInputTarget.click()
  }

  async fileSelected(event) {
    const file = event.target.files[0]
    if (!file) return

    try {
      this.showLoading('Getting location...')
      await this.getCurrentLocation()
      
      this.showLoading('Preparing upload...')
      await this.enqueueFile(file)
      
      await this.renderQueue()
      this.processQueue()

    } catch (error) {
      this.logger.error('File processing failed', { error: error.message })
      this.showError('Failed to prepare upload: ' + error.message)
    } finally {
      this.hideLoading()
      event.target.value = ''
    }
  }

  async retry(event) {
    const itemId = event.target.dataset.id
    const item = await this.queueManager.getItem(itemId)
    
    if (item && item.state === 'failed') {
      item.state = 'queued'
      item.error = null
      item.progress = 0
      
      await this.queueManager.updateItem(item)
      await this.renderQueue()
      this.processQueue()
    }
  }

  async deleteItem(event) {
    const itemId = event.target.dataset.id
    
    // Clean up blob URL
    const cachedUrl = this.blobUrlCache.get(itemId)
    if (cachedUrl) {
      URL.revokeObjectURL(cachedUrl)
      this.blobUrlCache.delete(itemId)
    }

    // Remove from database
    await this.queueManager.dequeue(itemId)
    await this.renderQueue()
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
          resolve(position)
        },
        () => reject(new Error('Location access denied or failed')),
        options
      )
    })
  }

  async enqueueFile(file) {
    const queueItem = {
      id: crypto.randomUUID(),
      file: file,
      latitude: parseFloat(this.latitudeTarget.value),
      longitude: parseFloat(this.longitudeTarget.value),
      state: 'queued',
      error: null,
      progress: 0,
      createdAt: Date.now()
    }

    await this.queueManager.enqueue(queueItem)
  }

  async processQueue() {
    if (this.uploadManager.isUploading || !navigator.onLine) {
      return
    }

    this.uploadManager.isUploading = true
    
    try {
      const queuedItems = await this.queueManager.getQueuedItems()
      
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
        
        // Clean up successful uploads after a delay
        setTimeout(() => {
          this.queueManager.dequeue(item.id).then(() => this.renderQueue())
        }, 3000)
        
      } else if (result.isNetworkError) {
        // Network error - requeue for retry
        item.state = 'queued'
        item.progress = 0
      } else {
        // Server error - mark as failed
        item.state = 'failed'
        item.error = result.response?.error || `Server error (${result.status})`
        item.progress = 0
      }

      await this.queueManager.updateItem(item)
      await this.renderQueue()

    } catch (error) {
      item.state = 'failed'
      item.error = 'Upload failed: ' + error.message
      await this.queueManager.updateItem(item)
      await this.renderQueue()
    }
  }

  // UI Methods
  async renderQueue() {
    const items = await this.queueManager.getAllItems()
    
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
    if (!imageUrl && item.file) {
      imageUrl = URL.createObjectURL(item.file)
      this.blobUrlCache.set(item.id, imageUrl)
    }

    const stateConfig = {
      queued: { badge: 'Queued', badgeClass: 'bg-blue-100 text-blue-800' },
      uploading: { badge: `${item.progress}%`, badgeClass: 'bg-yellow-100 text-yellow-800' },
      success: { badge: '✅ Uploaded', badgeClass: 'bg-green-100 text-green-800' },
      failed: { badge: '❌ Failed', badgeClass: 'bg-red-100 text-red-800' }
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

    const fallbackImage = 'data:image/svg+xml;base64,PHN2ZyB3aWR0aD0iNjQiIGhlaWdodD0iNjQiIHZpZXdCb3g9IjAgMCA2NCA2NCIgZmlsbD0ibm9uZSIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj4KPHJlY3Qgd2lkdGg9IjY0IiBoZWlnaHQ9IjY0IiBmaWxsPSIjRjNGNEY2Ii8+CjxwYXRoIGQ9Ik0zMiAyMEM0NC40MiAyMCA1NCAyNS41OCA1NCAzMkM1NCAzOC40MiA0OC40MiA0NCAzMiA0NEMxOS41OCA0NCAxNCAzOC40MiAxNCAzMkMxNCAyNS41OCAxOS41OCAyMCAzMiAyMFoiIGZpbGw9IiNEMUQ1REIiLz4KPC9zdmc+'

    return `
      <div class="flex items-center space-x-3 p-3 bg-gray-50 rounded-lg border"
           data-queue-item="${item.id}">
        <img src="${imageUrl || fallbackImage}"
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
    
    if (progressBar) progressBar.style.width = `${progress}%`
    if (badge) badge.textContent = `${progress}%`
  }

  setupConnectionMonitoring() {
    const updateConnectionStatus = () => {
      const isOnline = navigator.onLine
      
      if (this.hasConnectionIndicatorTarget) {
        this.connectionIndicatorTarget.className = isOnline
          ? 'w-2 h-2 bg-green-500 rounded-full'
          : 'w-2 h-2 bg-red-500 rounded-full'
      }
      
      if (this.hasConnectionTextTarget) {
        this.connectionTextTarget.textContent = isOnline ? 'Online' : 'Offline'
      }
    }

    updateConnectionStatus()

    window.addEventListener('online', () => {
      updateConnectionStatus()
      this.processQueue()
    })
    
    window.addEventListener('offline', updateConnectionStatus)
  }

  showLoading(text) {
    if (this.hasLoadingTextTarget) {
      this.loadingTextTarget.textContent = text
    }
    if (this.hasLoadingOverlayTarget) {
      this.loadingOverlayTarget.classList.remove('hidden')
    }
  }

  hideLoading() {
    if (this.hasLoadingOverlayTarget) {
      this.loadingOverlayTarget.classList.add('hidden')
    }
  }

  showError(message) {
    const errorDiv = document.createElement('div')
    errorDiv.className = 'fixed top-4 left-1/2 transform -translate-x-1/2 bg-red-500 text-white px-4 py-2 rounded-lg shadow-lg z-50'
    errorDiv.textContent = message
    
    document.body.appendChild(errorDiv)
    
    setTimeout(() => {
      errorDiv.remove()
    }, 5000)
  }
}
