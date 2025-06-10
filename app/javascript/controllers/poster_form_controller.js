// app/javascript/controllers/poster_form_controller.js
import { Controller } from "@hotwired/stimulus"
import { openDB }   from "idb"

const DB_NAME   = "posterUploader"
const STORE     = "queue"
const VERSION   = 1       // bump if schema changes

export default class extends Controller {
  static targets = [
    "fileInput",
    "latitude",
    "longitude",
    "takePhotoButton",
    "queue"
  ]

  /* ───────── CONNECT ───────── */
  async connect() {
    this.csrfToken = document.querySelector("meta[name='csrf-token']").content
    this.db        = await openDB(DB_NAME, VERSION, {
      upgrade(db) { db.createObjectStore(STORE, { keyPath: "id" }) }
    })

    this.processing = false
    await this.renderQueue()      // draw existing items
    this.processQueue()           // start background uploads

    window.addEventListener("online", () => this.processQueue())
  }

  /* ───────── UI EVENTS ───────── */
  takePhoto() { this.fileInputTarget.click() }

  async fileSelected() {
    if (this.fileInputTarget.files.length === 0) return
    try {
      await this.captureLocation()
      await this.enqueue()        // save to IndexedDB first
      await this.renderQueue()
      this.processQueue()
    } finally {
      // always reset camera button UI
      this.resetUI()
    }
  }

  /* ───────── OFFLINE QUEUE ───────── */
  async enqueue() {
    const record = {
      id:        crypto.randomUUID(),
      file:      this.fileInputTarget.files[0],
      latitude:  this.latitudeTarget.value,
      longitude: this.longitudeTarget.value,
      state:     "queued",        // queued ▸ uploading ▸ success | failed
      progress:  0,
      error:     null,
      createdAt: Date.now()
    }
    await this.db.put(STORE, record)
  }

  async processQueue() {
    if (this.processing) return
    this.processing = true

    const tx   = this.db.transaction(STORE, "readwrite")
    const store= tx.objectStore(STORE)
    const all  = await store.getAll()        // newest first later in UI

    for (const record of all) {
      if (record.state !== "queued") continue
      record.state    = "uploading"
      record.progress = 0
      await store.put(record)
      this.renderQueue()

      await this.uploadItem(record).catch(() => {/* handled below */})
    }
    await tx.done
    this.processing = false
  }

  async uploadItem(record) {
    const formData = new FormData()
    formData.append("poster[image]",     record.file)
    formData.append("poster[latitude]",  record.latitude)
    formData.append("poster[longitude]", record.longitude)

    // Use XHR so we can track progress
    const xhr = new XMLHttpRequest()
    xhr.open("POST", "/posters")
    xhr.responseType = "json"
    xhr.setRequestHeader("X-CSRF-Token", this.csrfToken)
    xhr.setRequestHeader("Accept", "application/json")

    // progress callback
    xhr.upload.onprogress = evt => {
      if (evt.lengthComputable) {
        record.progress = Math.round((evt.loaded / evt.total) * 100)
        this.db.put(STORE, record)
        this.renderQueue()
      }
    }

    const result = await new Promise(resolve => {
      xhr.onload  = () => resolve({ ok: xhr.status >= 200 && xhr.status < 300,
                                    xhr })
      xhr.onerror = () => resolve({ ok: false, xhr, network: true })
      xhr.send(formData)
    })

    if (result.ok) {
      record.state = "success"
    } else {
      record.state = result.network ? "queued"  /* try again when online */
                                    : "failed"  /* only retry manually */
      record.error = result.network ? null
                                    : (result.xhr.response?.error ||
                                       result.xhr.statusText ||
                                       "Server error")
    }
    record.progress = 100
    await this.db.put(STORE, record)
    this.renderQueue()
  }

  /* ───────── QUEUE ITEM ACTIONS ───────── */
  async retry(event) {
    const id     = event.params.id
    const record = await this.db.get(STORE, id)
    if (!record) return
    record.state = "queued"
    record.error = null
    await this.db.put(STORE, record)
    this.renderQueue()
    this.processQueue()
  }

  async delete(event) {
    const id = event.params.id
    await this.db.delete(STORE, id)
    this.renderQueue()
  }

  /* ───────── RENDER QUEUE PANEL ───────── */
  async renderQueue() {
    const items = (await this.db.getAll(STORE))
                  .sort((a, b) => b.createdAt - a.createdAt)

    const html  = items.map(item => {
      const blobURL = URL.createObjectURL(item.file)
      const bar     = item.state === "uploading"
                    ? `<div class="h-1 bg-gray-200">
                         <div class="h-1 bg-blue-500" style="width:${item.progress}%"></div>
                       </div>`
                    : ""
      const badge   = {
        queued:    "Queued",
        uploading: `${item.progress}%`,
        success:   "✅ Uploaded",
        failed:    "❌ Failed"
      }[item.state]

      const actions =
        item.state === "failed"
          ? `<button data-action="poster-form#retry"
                     data-poster-form-params='{"id":"${item.id}"}'
                     class="text-blue-600 underline text-xs mr-2">Retry</button>`
          : ""

      return `
      <div class="border border-gray-200 rounded-lg p-2 flex space-x-3 relative">
        <img src="${blobURL}" alt="" class="w-16 h-16 object-cover rounded">
        <div class="flex-1">
          <p class="text-sm font-medium">${badge}</p>
          ${item.error ? `<p class="text-xs text-red-600">${item.error}</p>` : ""}
          ${bar}
        </div>
        ${actions}
        <button data-action="poster-form#delete"
                data-poster-form-params='{"id":"${item.id}"}'
                class="absolute top-1 right-1 text-gray-400 hover:text-red-600 text-sm">✕</button>
      </div>`
    }).join("")

    this.queueTarget.innerHTML = items.length ? html :
      '<p class="text-sm text-gray-500 text-center">No queued uploads.</p>'
  }

  /* ───────── LOCATION & UI HELPERS ───────── */
  captureLocation() {
    return new Promise((resolve, reject) => {
      if (!navigator.geolocation) return reject(alert("Geolocation unsupported"))
      this.lockUI("📍 Getting location…")
      navigator.geolocation.getCurrentPosition(
        pos => {
          this.latitudeTarget.value  = String(pos.coords.latitude)
          this.longitudeTarget.value = String(pos.coords.longitude)
          resolve()
        },
        ()  => { reject(alert("Location permission denied.")) },
        { enableHighAccuracy: true, timeout: 15_000, maximumAge: 60_000 }
      )
    })
  }

  lockUI(text) {
    this.takePhotoButtonTarget.disabled = true
    this.takePhotoButtonTarget.innerHTML = `<span class="text-2xl mr-3"></span>${text}`
  }

  resetUI() {
    this.fileInputTarget.value          = ""
    this.takePhotoButtonTarget.disabled = false
    this.takePhotoButtonTarget.innerHTML =
      '<span class="text-2xl mr-3">📸</span>Take a Photo'
  }
}
