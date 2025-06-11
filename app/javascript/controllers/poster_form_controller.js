// app/javascript/controllers/poster_form_controller.js
import { Controller } from "@hotwired/stimulus"
import { openDB }     from "idb"
import jsQR           from "jsqr"

/* DB config -------------------------------------------------------------- */
const DB_NAME  = "posterUploader"
const STORE    = "queue"
const VERSION  = 2                   // bump on schema change

/* Logging utility -------------------------------------------------------- */
class Logger {
  constructor(name, level = 'info') {
    this.name = name
    this.level = level
    this.levels = { debug: 0, info: 1, warn: 2, error: 3 }
  }

  _shouldLog(level) {
    return this.levels[level] >= this.levels[this.level]
  }

  _formatMessage(level, message, data = {}) {
    const timestamp = new Date().toISOString()
    const prefix = `[${timestamp}] [${this.name}] [${level.toUpperCase()}]`
    
    if (Object.keys(data).length > 0) {
      return `${prefix} ${message}`, data
    }
    return `${prefix} ${message}`
  }

  debug(message, data) {
    if (this._shouldLog('debug')) {
      const formatted = this._formatMessage('debug', message, data)
      if (Array.isArray(formatted)) {
        console.debug(formatted[0], formatted[1])
      } else {
        console.debug(formatted)
      }
    }
  }

  info(message, data) {
    if (this._shouldLog('info')) {
      const formatted = this._formatMessage('info', message, data)
      if (Array.isArray(formatted)) {
        console.info(formatted[0], formatted[1])
      } else {
        console.info(formatted)
      }
    }
  }

  warn(message, data) {
    if (this._shouldLog('warn')) {
      const formatted = this._formatMessage('warn', message, data)
      if (Array.isArray(formatted)) {
        console.warn(formatted[0], formatted[1])
      } else {
        console.warn(formatted)
      }
    }
  }

  error(message, data) {
    if (this._shouldLog('error')) {
      const formatted = this._formatMessage('error', message, data)
      if (Array.isArray(formatted)) {
        console.error(formatted[0], formatted[1])
      } else {
        console.error(formatted)
      }
    }
  }

  timing(label, fn) {
    const start = performance.now()
    this.debug(`⏱️ Starting ${label}`)
    
    try {
      const result = fn()
      
      if (result instanceof Promise) {
        return result.then(res => {
          const duration = performance.now() - start
          this.debug(`⏱️ Completed ${label}`, { duration: `${duration.toFixed(2)}ms` })
          return res
        }).catch(err => {
          const duration = performance.now() - start
          this.error(`⏱️ Failed ${label}`, { duration: `${duration.toFixed(2)}ms`, error: err })
          throw err
        })
      } else {
        const duration = performance.now() - start
        this.debug(`⏱️ Completed ${label}`, { duration: `${duration.toFixed(2)}ms` })
        return result
      }
    } catch (err) {
      const duration = performance.now() - start
      this.error(`⏱️ Failed ${label}`, { duration: `${duration.toFixed(2)}ms`, error: err })
      throw err
    }
  }
}

/* Helpers --------------------------------------------------------------- */
async function compressToWebP(file, { quality = 0.7, maxW = 3840 } = {}) {
  const img   = await createImageBitmap(file)
  const scale = Math.min(1, maxW / img.width)
  const canvas = new OffscreenCanvas(img.width * scale, img.height * scale)
  const ctx    = canvas.getContext("2d")
  ctx.drawImage(img, 0, 0, canvas.width, canvas.height)
  const blob   = await canvas.convertToBlob({ type: "image/webp", quality })
  return blob
}

async function hasQRCode(blob) {
  const img = await createImageBitmap(blob)
  const canvas = new OffscreenCanvas(img.width, img.height)
  const ctx = canvas.getContext("2d")
  ctx.drawImage(img, 0, 0)
  const data = ctx.getImageData(0, 0, img.width, img.height)
  return !!jsQR(data.data, img.width, img.height)
}

/* Stimulus controller --------------------------------------------------- */
export default class extends Controller {
  static targets = [
    "fileInput", "latitude", "longitude",
    "takePhotoButton", "queue"
  ]

  /* CONNECT ************************************************************* */
  async connect() {
    // Initialize core properties first to prevent undefined errors
    this.processing = false
    this.blobURLCache = new Map() // Initialize cache immediately
    
    // Initialize logger - use debug level in development
    const logLevel = window.location.hostname === 'localhost' ? 'debug' : 'info'
    this.logger = new Logger('PosterForm', logLevel)
    
    this.logger.info('🚀 Controller connecting...', {
      hostname: window.location.hostname,
      userAgent: navigator.userAgent,
      online: navigator.onLine
    })

    try {
      // Initialize CSRF token
      this.csrf = document.querySelector("meta[name='csrf-token']").content
      this.logger.debug('🔐 CSRF token obtained', { tokenLength: this.csrf?.length })

      // Initialize IndexedDB
      this.logger.debug('💾 Opening IndexedDB...', { dbName: DB_NAME, version: VERSION })
      this.db = await this.logger.timing('IndexedDB initialization', async () => {
        return await openDB(DB_NAME, VERSION, {
          upgrade(db) { 
            db.createObjectStore(STORE, { keyPath: "id" })
          }
        })
      })
      this.logger.info('💾 IndexedDB initialized successfully')

      this.logger.debug('📊 Core state verified', { 
        processing: this.processing,
        cacheInitialized: !!this.blobURLCache 
      })

      // Render existing queue items
      const queueCount = await this.logger.timing('Initial queue render', async () => {
        await this.renderQueue()
        const items = await this.db.getAll(STORE)
        return items.length
      })
      this.logger.info('🎨 Initial queue rendered', { itemCount: queueCount })

      // Start background processing
      this.logger.debug('⚙️ Starting background queue processing...')
      this.processQueue()

      // Set up online event listener
      window.addEventListener("online", () => {
        this.logger.info('🌐 Connection restored, processing queue...')
        this.processQueue()
      })

      window.addEventListener("offline", () => {
        this.logger.warn('📴 Connection lost, switching to offline mode')
      })

      this.logger.info('✅ Controller connected successfully', {
        hasCSRF: !!this.csrf,
        hasDB: !!this.db,
        queueItems: queueCount
      })

    } catch (error) {
      this.logger.error('❌ Controller connection failed', { error: error.message, stack: error.stack })
      throw error
    }
  }

  /* UI EVENTS *********************************************************** */
  takePhoto() { 
    this.logger.debug('📸 Take photo button clicked')
    this.fileInputTarget.click() 
  }

  async fileSelected() {
    const fileCount = this.fileInputTarget.files.length
    this.logger.info('📁 File(s) selected', { fileCount })
    
    if (!fileCount) {
      this.logger.debug('📁 No files selected, returning')
      return
    }

    const file = this.fileInputTarget.files[0]
    this.logger.info('📁 Processing selected file', {
      name: file.name,
      size: file.size,
      type: file.type,
      lastModified: new Date(file.lastModified).toISOString()
    })

    try {
      await this.logger.timing('Complete file processing', async () => {
        await this.captureLocation()
        await this.enqueue(file)
        await this.renderQueue()
        this.processQueue()
      })
    } catch (error) {
      this.logger.error('❌ File processing failed', { 
        error: error.message, 
        fileName: file.name,
        fileSize: file.size 
      })
    } finally { 
      this.resetUI() 
    }
  }

  /* QUEUE *************************************************************** */
  async enqueue(originalFile) {
    const fileId = crypto.randomUUID()
    this.logger.info('📝 Enqueueing file', { 
      fileId, 
      fileName: originalFile.name,
      originalSize: originalFile.size 
    })

    try {
      /* --- image compression ------------------------------------------- */
      const compressed = await this.logger.timing('Image compression', async () => {
        const result = await compressToWebP(originalFile)
        this.logger.info('🗜️ Image compressed successfully', {
          fileId,
          originalSize: originalFile.size,
          compressedSize: result.size,
          compressionRatio: ((1 - result.size / originalFile.size) * 100).toFixed(1) + '%'
        })
        return result
      })

      /* --- QR validation ----------------------------------------------- */
      const qrOk = await this.logger.timing('QR code detection', async () => {
        const result = await hasQRCode(compressed)
        this.logger.info('🔍 QR code detection completed', { fileId, qrDetected: result })
        return result
      })

      const record = {
        id:          fileId,
        file:        compressed,              // compressed blob
        latitude:    this.latitudeTarget.value,
        longitude:   this.longitudeTarget.value,
        state:       qrOk ? "queued" : "invalid",
        progress:    0,
        error:       qrOk ? null : "No QR code detected.",
        createdAt:   Date.now()
      }

      await this.db.put(STORE, record)
      
      this.logger.info('✅ File enqueued successfully', {
        fileId,
        state: record.state,
        hasLocation: !!(record.latitude && record.longitude),
        queuedAt: new Date(record.createdAt).toISOString()
      })

    } catch (error) {
      this.logger.error('❌ Failed to enqueue file', {
        fileId,
        fileName: originalFile.name,
        error: error.message,
        stack: error.stack
      })
      throw error
    }
  }

  async processQueue() {
    if (this.processing) {
      this.logger.debug('⚙️ Queue processing already in progress, skipping')
      return
    }
    
    this.processing = true
    this.logger.info('⚙️ Starting queue processing...', { online: navigator.onLine })

    try {
      const tx    = this.db.transaction(STORE, "readwrite")
      const store = tx.objectStore(STORE)
      const items = await store.getAll()
      
      const queuedItems = items.filter(r => r.state === "queued")
      this.logger.info('📊 Queue status', {
        totalItems: items.length,
        queuedItems: queuedItems.length,
        itemStates: items.reduce((acc, item) => {
          acc[item.state] = (acc[item.state] || 0) + 1
          return acc
        }, {})
      })

      if (queuedItems.length === 0) {
        this.logger.debug('📊 No queued items to process')
      }

      for (const record of queuedItems) {
        this.logger.debug('📤 Processing queued item', { 
          fileId: record.id,
          queuedAt: new Date(record.createdAt).toISOString() 
        })
        
        try {
          await this.upload(record)
        } catch (error) {
          this.logger.error('❌ Upload failed for item', { 
            fileId: record.id, 
            error: error.message 
          })
        }
      }
      
      await tx.done
      this.logger.info('✅ Queue processing completed')
      
    } catch (error) {
      this.logger.error('❌ Queue processing failed', { 
        error: error.message, 
        stack: error.stack 
      })
    } finally {
      this.processing = false
      this.logger.debug('⚙️ Queue processing state reset')
    }
  }

  async upload(record) {
    const fileId = record.id
    this.logger.info('📤 Starting upload', { 
      fileId,
      fileSize: record.file.size,
      hasLocation: !!(record.latitude && record.longitude) 
    })

    // Update state to uploading
    record.state    = "uploading"
    record.progress = 0
    await this.db.put(STORE, record)
    this.renderQueue()

    /* Build form‑data */
    const form = new FormData()
    form.append("poster[image]",     record.file, "poster.webp")
    form.append("poster[latitude]",  record.latitude)
    form.append("poster[longitude]", record.longitude)

    this.logger.debug('📦 Form data prepared', {
      fileId,
      formFields: ['image', 'latitude', 'longitude'],
      imageSize: record.file.size
    })

    /* XHR for progress ************************************************* */
    const xhr = new XMLHttpRequest()
    xhr.open("POST", "/posters")
    xhr.responseType = "json"
    xhr.setRequestHeader("X-CSRF-Token", this.csrf)
    xhr.setRequestHeader("Accept",       "application/json")

    this.logger.debug('🌐 XHR request configured', { fileId, url: '/posters' })

    xhr.upload.onprogress = evt => {
      if (evt.lengthComputable) {
        const progress = Math.round((evt.loaded / evt.total) * 100)
        this.logger.debug('📊 Upload progress', { 
          fileId, 
          progress, 
          loaded: evt.loaded, 
          total: evt.total 
        })
        
        record.progress = progress
        this.db.put(STORE, record)
        // Use efficient progress update instead of full re-render
        this.updateProgress(fileId, progress)
      }
    }

    const outcome = await new Promise(resolve => {
      xhr.onload  = () => {
        this.logger.debug('🌐 XHR onload triggered', { 
          fileId, 
          status: xhr.status, 
          statusText: xhr.statusText 
        })
        resolve({ ok: xhr.status >= 200 && xhr.status < 300, xhr })
      }
      
      xhr.onerror = () => {
        this.logger.warn('🌐 XHR network error', { fileId })
        resolve({ ok: false, xhr, network: true })
      }
      
      this.logger.info('🚀 Sending XHR request', { fileId })
      xhr.send(form)
    })

    /* ---------- classify result -------------------------------------- */
    if (outcome.ok) {
      record.state = "success"
      this.logger.info('✅ Upload successful', { 
        fileId, 
        status: outcome.xhr.status,
        response: outcome.xhr.response 
      })
    } else if (outcome.network) {
      record.state = "queued"                   // try later automatically
      this.logger.warn('🔄 Network error, requeuing for retry', { fileId })
    } else {
      record.state = "failed"                   // server rejected
      record.error = outcome.xhr.response?.error ||
                     outcome.xhr.statusText     ||
                     "Server error"
      this.logger.error('❌ Upload failed', { 
        fileId,
        status: outcome.xhr.status,
        statusText: outcome.xhr.statusText,
        error: record.error,
        response: outcome.xhr.response
      })
    }
    
    record.progress = 100
    await this.db.put(STORE, record)
    this.renderQueue()
    
    this.logger.info('📤 Upload processing completed', { 
      fileId, 
      finalState: record.state,
      processingTime: Date.now() - record.createdAt + 'ms'
    })
  }

  /* ITEM ACTIONS ******************************************************* */
  async retry(event) {
    const id = event.target.dataset.id
    this.logger.info('🔄 User initiated retry', { fileId: id })
    
    const r = await this.db.get(STORE, id)
    if (!r) {
      this.logger.warn('🔄 Retry failed: record not found', { fileId: id })
      return
    }
    
    if (r.state !== "failed") {
      this.logger.warn('🔄 Retry skipped: item not in failed state', { 
        fileId: id, 
        currentState: r.state 
      })
      return
    }
    
    this.logger.debug('🔄 Resetting item state for retry', { fileId: id })
    r.state  = "queued"
    r.error  = null
    await this.db.put(STORE, r)
    this.renderQueue()
    this.processQueue()
    
    this.logger.info('✅ Item requeued for retry', { fileId: id })
  }

  async delete(event) {
    const id = event.target.dataset.id
    this.logger.info('🗑️ User initiated delete', { fileId: id })
    
    const record = await this.db.get(STORE, id)
    if (record) {
      this.logger.debug('🗑️ Deleting item', { 
        fileId: id, 
        state: record.state,
        createdAt: new Date(record.createdAt).toISOString() 
      })
      
      // Clean up cached blob URL to prevent memory leaks
      if (this.blobURLCache) {
        const cachedURL = this.blobURLCache.get(id)
        if (cachedURL) {
          URL.revokeObjectURL(cachedURL)
          this.blobURLCache.delete(id)
          this.logger.debug('🧹 Cleaned up blob URL', { fileId: id })
        }
      } else {
        this.logger.warn('🔧 Cache missing during cleanup', { fileId: id })
      }
      
      await this.db.delete(STORE, id)
      this.renderQueue()
      
      this.logger.info('✅ Item deleted successfully', { fileId: id })
    } else {
      this.logger.warn('🗑️ Delete failed: record not found', { fileId: id })
    }
  }

  /* RENDER ************************************************************* */
  async renderQueue() {
    this.logger.debug('🎨 Rendering queue...')
    
    const items = (await this.db.getAll(STORE)).sort((a,b) => b.createdAt-a.createdAt)
    
    this.logger.debug('🎨 Queue items retrieved', { 
      itemCount: items.length,
      itemStates: items.reduce((acc, item) => {
        acc[item.state] = (acc[item.state] || 0) + 1
        return acc
      }, {})
    })

    const html = items.map(r => {
      // Use cached blob URL or create new one (with defensive initialization)
      if (!this.blobURLCache) {
        this.blobURLCache = new Map()
        this.logger.warn('🔧 Cache was missing, reinitializing', { fileId: r.id })
      }
      
      let url = this.blobURLCache.get(r.id)
      if (!url) {
        url = URL.createObjectURL(r.file)
        this.blobURLCache.set(r.id, url)
      }
      
      const badge = {
        queued:    "Queued",
        uploading: `${r.progress}%`,
        success:   "✅ Uploaded",
        failed:    "❌ Failed",
        invalid:   "⚠️ Invalid"
      }[r.state]

      const bar   = r.state === "uploading"
        ? `<div class="h-1 bg-gray-200"><div class="h-1 bg-blue-500" data-progress-bar="${r.id}"
             style="width:${r.progress}%"></div></div>` : ""

      const retry = r.state === "failed"
        ? `<button data-id="${r.id}" class="text-blue-600 underline text-xs mr-2"
                   data-action="click->poster-form#retry">Retry</button>` : ""

      const err   = r.error ? `<p class="text-xs text-red-600">${r.error}</p>` : ""

      return `<div class="border rounded-lg p-2 flex space-x-3 relative" data-queue-item="${r.id}">
                <img src="${url}" class="w-16 h-16 object-cover rounded">
                <div class="flex-1">
                  <p class="text-sm font-medium" data-badge="${r.id}">${badge}</p>${err}${bar}
                </div>
                ${retry}
                <button class="absolute top-1 right-1 text-gray-400 hover:text-red-600 text-sm"
                        data-id="${r.id}"
                        data-action="click->poster-form#delete">✕</button>
              </div>`
    }).join("")

    this.queueTarget.innerHTML = items.length ? html :
      "<p class='text-sm text-gray-500 text-center'>No queued uploads.</p>"
      
    this.logger.debug('🎨 Queue rendered successfully', { 
      htmlLength: html.length,
      isEmpty: items.length === 0 
    })
  }

  // Update only progress without full re-render to prevent image flashing
  updateProgress(fileId, progress) {
    const progressBar = this.queueTarget.querySelector(`[data-progress-bar="${fileId}"]`)
    const badge = this.queueTarget.querySelector(`[data-badge="${fileId}"]`)
    
    if (progressBar) {
      progressBar.style.width = `${progress}%`
    }
    
    if (badge) {
      badge.textContent = `${progress}%`
    }
    
    this.logger.debug('📊 Progress updated efficiently', { fileId, progress })
  }

  /* LOCATION + BUTTON STATE ******************************************** */
  captureLocation() {
    this.logger.info('📍 Requesting location access...')
    
    return new Promise((res, rej) => {
      if (!navigator.geolocation) {
        this.logger.error('📍 Geolocation not supported by browser')
        return rej(alert("Geolocation unsupported"))
      }
      
      this.lockUI("📍 Getting location…")
      
      const options = { enableHighAccuracy: true, timeout: 15_000, maximumAge: 60_000 }
      this.logger.debug('📍 Geolocation options configured', options)
      
      navigator.geolocation.getCurrentPosition(
        position => {
          const { latitude, longitude, accuracy } = position.coords
          this.logger.info('📍 Location obtained successfully', {
            latitude,
            longitude,
            accuracy: `${accuracy}m`,
            timestamp: new Date(position.timestamp).toISOString()
          })
          
          this.latitudeTarget.value = latitude
          this.longitudeTarget.value = longitude
          res()
        },
        error => {
          this.logger.error('📍 Location access denied or failed', {
            code: error.code,
            message: error.message
          })
          rej(alert("Location permission denied."))
        },
        options
      )
    })
  }

  lockUI(text) {
    this.logger.debug('🔒 Locking UI', { text })
    this.takePhotoButtonTarget.disabled = true
    this.takePhotoButtonTarget.innerHTML = `<span class="mr-3 text-xl"></span>${text}`
  }
  
  resetUI() {
    this.logger.debug('🔓 Resetting UI to default state')
    this.fileInputTarget.value = ""
    this.takePhotoButtonTarget.disabled = false
    this.takePhotoButtonTarget.innerHTML =
      '<span class="text-2xl mr-3">📸</span>Take a Photo'
  }
}
