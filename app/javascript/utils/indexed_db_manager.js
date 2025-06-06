import { openDB } from 'idb'

/**
 * IndexedDB Manager for Poster Queue System
 * Handles storage of queue items and image data
 */
class IndexedDBManager {
  constructor() {
    this.dbName = 'PosterQueueDB'
    this.version = 1
    this.db = null
  }

  /**
   * Initialize the database with required object stores
   */
  async init() {
    if (this.db) return this.db

    this.db = await openDB(this.dbName, this.version, {
      upgrade(db) {
        // Queue items store - metadata and status
        if (!db.objectStoreNames.contains('queue_items')) {
          const queueStore = db.createObjectStore('queue_items', { keyPath: 'id' })
          queueStore.createIndex('status', 'status')
          queueStore.createIndex('timestamp', 'timestamp')
        }

        // Image data store - compressed image blobs
        if (!db.objectStoreNames.contains('image_data')) {
          const imageStore = db.createObjectStore('image_data', { keyPath: 'id' })
        }
      },
    })

    return this.db
  }

  /**
   * Add a queue item with metadata
   */
  async addQueueItem(item) {
    const db = await this.init()
    const tx = db.transaction('queue_items', 'readwrite')
    await tx.store.add(item)
    await tx.complete
  }

  /**
   * Update an existing queue item
   */
  async updateQueueItem(item) {
    const db = await this.init()
    const tx = db.transaction('queue_items', 'readwrite')
    await tx.store.put(item)
    await tx.complete
  }

  /**
   * Get a queue item by ID
   */
  async getQueueItem(id) {
    const db = await this.init()
    return await db.get('queue_items', id)
  }

  /**
   * Get all queue items, optionally filtered by status
   */
  async getAllQueueItems(statusFilter = null) {
    const db = await this.init()
    
    if (statusFilter) {
      return await db.getAllFromIndex('queue_items', 'status', statusFilter)
    }
    
    return await db.getAll('queue_items')
  }

  /**
   * Delete a queue item by ID
   */
  async deleteQueueItem(id) {
    const db = await this.init()
    const tx = db.transaction(['queue_items', 'image_data'], 'readwrite')
    
    // Delete queue item and associated image data
    await tx.objectStore('queue_items').delete(id)
    await tx.objectStore('image_data').delete(id)
    
    await tx.complete
  }

  /**
   * Store image data (thumbnail and upload blobs)
   */
  async storeImageData(id, thumbnailBlob, uploadBlob, originalSize) {
    const db = await this.init()
    const tx = db.transaction('image_data', 'readwrite')
    
    await tx.store.put({
      id,
      thumbnailBlob,
      uploadBlob,
      originalSize,
      storedAt: new Date().toISOString()
    })
    
    await tx.complete
  }

  /**
   * Get image data by ID
   */
  async getImageData(id) {
    const db = await this.init()
    return await db.get('image_data', id)
  }

  /**
   * Get thumbnail blob for UI display
   */
  async getThumbnailBlob(id) {
    const imageData = await this.getImageData(id)
    return imageData?.thumbnailBlob || null
  }

  /**
   * Get upload blob for server submission
   */
  async getUploadBlob(id) {
    const imageData = await this.getImageData(id)
    return imageData?.uploadBlob || null
  }

  /**
   * Clean up uploaded items older than specified time
   */
  async cleanupOldItems(olderThanHours = 24) {
    const db = await this.init()
    const cutoffTime = new Date(Date.now() - (olderThanHours * 60 * 60 * 1000))
    
    const tx = db.transaction(['queue_items', 'image_data'], 'readwrite')
    const queueStore = tx.objectStore('queue_items')
    const imageStore = tx.objectStore('image_data')
    
    // Get all uploaded items older than cutoff
    const cursor = await queueStore.index('timestamp').openCursor()
    const itemsToDelete = []
    
    if (cursor) {
      do {
        const item = cursor.value
        if (item.status === 'uploaded' && new Date(item.timestamp) < cutoffTime) {
          itemsToDelete.push(item.id)
        }
      } while (await cursor.continue())
    }
    
    // Delete old items and their image data
    for (const id of itemsToDelete) {
      await queueStore.delete(id)
      await imageStore.delete(id)
    }
    
    await tx.complete
    return itemsToDelete.length
  }

  /**
   * Get database size estimation
   */
  async getStorageInfo() {
    const db = await this.init()
    const queueItems = await db.getAll('queue_items')
    const imageData = await db.getAll('image_data')
    
    let totalSize = 0
    for (const data of imageData) {
      if (data.thumbnailBlob) totalSize += data.thumbnailBlob.size
      if (data.uploadBlob) totalSize += data.uploadBlob.size
    }
    
    return {
      queueItemCount: queueItems.length,
      imageDataCount: imageData.length,
      estimatedSizeBytes: totalSize,
      estimatedSizeMB: Math.round(totalSize / (1024 * 1024) * 100) / 100
    }
  }

  /**
   * Clear all data (for development/testing)
   */
  async clearAll() {
    const db = await this.init()
    const tx = db.transaction(['queue_items', 'image_data'], 'readwrite')
    
    await tx.objectStore('queue_items').clear()
    await tx.objectStore('image_data').clear()
    
    await tx.complete
  }

  /**
   * Export queue data for migration
   */
  async exportData() {
    const queueItems = await this.getAllQueueItems()
    const imageDataIds = queueItems.map(item => item.id)
    
    const exportData = {
      queueItems,
      imageDataIds,
      exportedAt: new Date().toISOString()
    }
    
    return exportData
  }
}

// Export singleton instance
const indexedDBManager = new IndexedDBManager()
export default indexedDBManager
