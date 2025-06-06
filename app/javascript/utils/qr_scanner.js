import QrScanner from "qr-scanner"

/**
 * Enhanced QR Code Scanner with Fallback Support
 * Tries modern @zxing/library first, falls back to qr-scanner
 */
class EnhancedQRScanner {
  constructor() {
    this.primaryScanner = null
    this.fallbackScanner = QrScanner
    
    // Set fallback scanner worker path
    this.fallbackScanner.WORKER_PATH = 'https://cdnjs.cloudflare.com/ajax/libs/qr-scanner/1.4.2/qr-scanner-worker.min.js'
    
    this.scanAttempts = 0
    this.maxAttempts = 3
    
    // Try to initialize primary scanner asynchronously
    this.initPrimaryScanner()
  }

  /**
   * Initialize primary scanner with dynamic import
   */
  async initPrimaryScanner() {
    try {
      const { BrowserQRCodeReader } = await import("@zxing/library")
      this.primaryScanner = new BrowserQRCodeReader()
      console.log('Primary QR scanner (@zxing/library) loaded')
    } catch (error) {
      console.log('Primary QR scanner failed to load, will use fallback only:', error.message)
    }
  }

  /**
   * Scan QR code from image file
   */
  async scanImage(imageSource) {
    this.scanAttempts = 0
    
    // Try primary scanner first if available
    if (this.primaryScanner) {
      try {
        const result = await this.scanWithPrimary(imageSource)
        if (result) {
          console.log('QR code detected with primary scanner (@zxing/library)')
          return result
        }
      } catch (error) {
        console.log('Primary scanner failed, trying fallback:', error.message)
      }
    }

    // Try fallback scanner
    try {
      const result = await this.scanWithFallback(imageSource)
      if (result) {
        console.log('QR code detected with fallback scanner (qr-scanner)')
        return result
      }
    } catch (error) {
      console.log('Fallback scanner failed:', error.message)
    }

    // No QR code found with either scanner
    throw new Error('No QR code detected in image')
  }

  /**
   * Scan with primary scanner (@zxing/library)
   */
  async scanWithPrimary(imageSource) {
    try {
      // Convert various input types to image element
      const img = await this.prepareImageForPrimaryScanner(imageSource)
      
      // Scan with ZXing
      const result = await this.primaryScanner.decodeFromImageElement(img)
      return result.getText()
      
    } catch (error) {
      console.log('Primary scanner error:', error.message)
      throw error
    }
  }

  /**
   * Scan with fallback scanner (qr-scanner)
   */
  async scanWithFallback(imageSource) {
    try {
      // qr-scanner can handle various input types directly
      if (typeof imageSource === 'string') {
        // Data URI or URL
        return await this.fallbackScanner.scanImage(imageSource)
      } else if (imageSource instanceof File) {
        // File object - convert to data URI
        const dataUri = await this.fileToDataUri(imageSource)
        return await this.fallbackScanner.scanImage(dataUri)
      } else if (imageSource instanceof HTMLImageElement) {
        // Image element
        return await this.fallbackScanner.scanImage(imageSource)
      } else {
        throw new Error('Unsupported image source type for fallback scanner')
      }
    } catch (error) {
      console.log('Fallback scanner error:', error.message)
      throw error
    }
  }

  /**
   * Prepare image for primary scanner
   */
  async prepareImageForPrimaryScanner(imageSource) {
    if (imageSource instanceof HTMLImageElement) {
      return imageSource
    }

    // Create image element
    const img = document.createElement('img')
    
    if (typeof imageSource === 'string') {
      // Data URI or URL
      img.src = imageSource
    } else if (imageSource instanceof File) {
      // File object
      img.src = URL.createObjectURL(imageSource)
    } else if (imageSource instanceof Blob) {
      // Blob
      img.src = URL.createObjectURL(imageSource)
    } else {
      throw new Error('Unsupported image source type')
    }

    // Wait for image to load
    await new Promise((resolve, reject) => {
      img.onload = resolve
      img.onerror = () => reject(new Error('Failed to load image'))
    })

    return img
  }

  /**
   * Convert File to data URI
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
   * Enhanced scan with preprocessing
   */
  async scanImageWithPreprocessing(imageSource) {
    // Try normal scan first
    try {
      return await this.scanImage(imageSource)
    } catch (error) {
      console.log('Normal scan failed, trying with preprocessing...')
    }

    // Try with image preprocessing
    try {
      const preprocessedImage = await this.preprocessImage(imageSource)
      return await this.scanImage(preprocessedImage)
    } catch (error) {
      console.log('Preprocessed scan also failed:', error.message)
      throw new Error('No QR code detected in image after preprocessing')
    }
  }

  /**
   * Preprocess image to improve QR detection
   */
  async preprocessImage(imageSource) {
    return new Promise((resolve, reject) => {
      const img = new Image()
      const canvas = document.createElement('canvas')
      const ctx = canvas.getContext('2d')

      img.onload = () => {
        canvas.width = img.width
        canvas.height = img.height
        
        // Draw original image
        ctx.drawImage(img, 0, 0)
        
        // Get image data for processing
        const imageData = ctx.getImageData(0, 0, canvas.width, canvas.height)
        const data = imageData.data
        
        // Convert to grayscale and increase contrast
        for (let i = 0; i < data.length; i += 4) {
          // Convert to grayscale
          const gray = Math.round(0.299 * data[i] + 0.587 * data[i + 1] + 0.114 * data[i + 2])
          
          // Increase contrast (simple threshold)
          const processed = gray > 128 ? 255 : 0
          
          data[i] = processed     // Red
          data[i + 1] = processed // Green
          data[i + 2] = processed // Blue
          // Alpha stays the same
        }
        
        // Put processed image data back
        ctx.putImageData(imageData, 0, 0)
        
        // Convert to data URI
        const dataUri = canvas.toDataURL('image/jpeg', 0.9)
        resolve(dataUri)
      }

      img.onerror = () => reject(new Error('Failed to load image for preprocessing'))
      
      if (typeof imageSource === 'string') {
        img.src = imageSource
      } else if (imageSource instanceof File) {
        img.src = URL.createObjectURL(imageSource)
      } else {
        reject(new Error('Unsupported image source for preprocessing'))
      }
    })
  }

  /**
   * Test scanner functionality
   */
  async testScanners() {
    console.log('Testing QR scanners...')
    
    const testResults = {
      primary: false,
      fallback: false,
      errors: []
    }

    // Test primary scanner if available
    if (this.primaryScanner) {
      try {
        // This will fail if no QR code, but shouldn't throw initialization errors
        await this.primaryScanner.decodeFromImageElement(new Image())
      } catch (error) {
        if (error.message.includes('No QR code') || error.message.includes('not found')) {
          testResults.primary = true // Scanner works, just no QR code in empty image
        } else {
          testResults.errors.push(`Primary scanner error: ${error.message}`)
        }
      }
    } else {
      testResults.errors.push('Primary scanner not loaded yet')
    }

    // Test fallback scanner
    try {
      // Create a small test image data URI
      const testDataUri = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=='
      await this.fallbackScanner.scanImage(testDataUri)
    } catch (error) {
      if (error.message.includes('No QR code') || error.message.includes('not found')) {
        testResults.fallback = true // Scanner works, just no QR code in test image
      } else {
        testResults.errors.push(`Fallback scanner error: ${error.message}`)
      }
    }

    console.log('Scanner test results:', testResults)
    return testResults
  }
}

// Export singleton instance
const qrScanner = new EnhancedQRScanner()
export default qrScanner
