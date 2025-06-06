import imageCompression from 'browser-image-compression'

/**
 * Image Compression Utility for Poster Queue System
 * Handles compression and resizing of images before storage
 */
class ImageCompressor {
  constructor() {
    // Compression settings
    this.thumbnailSettings = {
      maxSizeMB: 0.01, // 10KB max for thumbnails
      maxWidthOrHeight: 80,
      useWebWorker: true,
      fileType: 'image/jpeg',
      initialQuality: 0.7
    }

    this.uploadSettings = {
      maxSizeMB: 0.5, // 500KB max for uploads 
      maxWidthOrHeight: 1920,
      useWebWorker: true,
      fileType: 'image/jpeg',
      initialQuality: 0.85
    }
  }

  /**
   * Convert File to data URI (for compatibility with existing code)
   */
  async fileToDataUri(file) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader()
      reader.onload = () => resolve(reader.result)
      reader.onerror = () => reject(new Error('Failed to convert file to data URI'))
      reader.readAsDataURL(file)
    })
  }

  /**
   * Convert data URI to File object
   */
  async dataUriToFile(dataUri, filename = 'image.jpg') {
    const response = await fetch(dataUri)
    const blob = await response.blob()
    return new File([blob], filename, { type: 'image/jpeg' })
  }

  /**
   * Convert Blob to data URI for UI display
   */
  async blobToDataUri(blob) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader()
      reader.onload = () => resolve(reader.result)
      reader.onerror = () => reject(new Error('Failed to convert blob to data URI'))
      reader.readAsDataURL(blob)
    })
  }

  /**
   * Create compressed thumbnail blob
   */
  async createThumbnail(file) {
    try {
      const thumbnailFile = await imageCompression(file, this.thumbnailSettings)
      return thumbnailFile
    } catch (error) {
      console.error('Thumbnail compression failed:', error)
      // Fallback to canvas-based thumbnail
      return this.createCanvasThumbnail(file)
    }
  }

  /**
   * Create compressed upload blob
   */
  async createUploadImage(file) {
    try {
      const uploadFile = await imageCompression(file, this.uploadSettings)
      return uploadFile
    } catch (error) {
      console.error('Upload compression failed:', error)
      // Fallback to canvas-based compression
      return this.createCanvasUploadImage(file)
    }
  }

  /**
   * Process image: create both thumbnail and upload versions
   */
  async processImage(file) {
    const originalSize = file.size

    // Create compressed versions in parallel
    const [thumbnailBlob, uploadBlob] = await Promise.all([
      this.createThumbnail(file),
      this.createUploadImage(file)
    ])

    return {
      thumbnailBlob,
      uploadBlob,
      originalSize,
      compressionRatio: Math.round((1 - uploadBlob.size / originalSize) * 100)
    }
  }

  /**
   * Fallback canvas-based thumbnail creation
   */
  async createCanvasThumbnail(file) {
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

        // Convert to blob
        canvas.toBlob(resolve, 'image/jpeg', 0.7)
      }

      img.onerror = () => reject(new Error('Failed to create canvas thumbnail'))
      img.src = URL.createObjectURL(file)
    })
  }

  /**
   * Fallback canvas-based upload image creation
   */
  async createCanvasUploadImage(file) {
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

        // Convert to blob
        canvas.toBlob(resolve, 'image/jpeg', 0.85)
      }

      img.onerror = () => reject(new Error('Failed to create canvas upload image'))
      img.src = URL.createObjectURL(file)
    })
  }

  /**
   * Get compression statistics
   */
  getCompressionStats(originalSize, thumbnailSize, uploadSize) {
    return {
      originalSizeMB: Math.round(originalSize / (1024 * 1024) * 100) / 100,
      thumbnailSizeKB: Math.round(thumbnailSize / 1024 * 100) / 100,
      uploadSizeMB: Math.round(uploadSize / (1024 * 1024) * 100) / 100,
      thumbnailReduction: Math.round((1 - thumbnailSize / originalSize) * 100),
      uploadReduction: Math.round((1 - uploadSize / originalSize) * 100),
      totalSaved: Math.round((originalSize - uploadSize) / (1024 * 1024) * 100) / 100
    }
  }

  /**
   * Validate image file
   */
  validateImage(file) {
    const errors = []

    if (!file.type.startsWith('image/')) {
      errors.push('File must be an image')
    }

    if (file.size > 50 * 1024 * 1024) { // 50MB limit
      errors.push('Image must be smaller than 50MB')
    }

    const allowedTypes = ['image/jpeg', 'image/jpg', 'image/png', 'image/webp']
    if (!allowedTypes.includes(file.type)) {
      errors.push('Image must be JPEG, PNG, or WebP format')
    }

    return {
      valid: errors.length === 0,
      errors
    }
  }
}

// Export singleton instance
const imageCompressor = new ImageCompressor()
export default imageCompressor
