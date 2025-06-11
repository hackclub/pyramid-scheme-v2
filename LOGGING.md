# Frontend Logging Documentation

The poster upload system includes comprehensive logging for debugging and monitoring. All logging is handled by a custom `Logger` class with multiple log levels and structured output.

## Log Levels

The logging system supports four levels:

- **`debug`** - Detailed debugging information, performance timings, internal state changes
- **`info`** - General operational messages, user actions, successful operations  
- **`warn`** - Warning conditions, recoverable errors, fallback behaviors
- **`error`** - Error conditions, failures, exceptions

## Automatic Log Level Selection

- **Development** (`localhost`): Uses `debug` level for maximum detail
- **Production**: Uses `info` level for essential information only

## Log Output Format

All logs include:
- **Timestamp** (ISO 8601 format)
- **Component name** (`PosterForm`)
- **Log level** 
- **Structured data** (when available)

Example:
```
[2024-01-15T10:30:45.123Z] [PosterForm] [INFO] 📤 Starting upload {fileId: "abc-123", fileSize: 245760}
```

## Key Logging Areas

### 🚀 Controller Initialization
- Tracks connection process, IndexedDB setup, and initial state
- Logs browser capabilities and environment information

### 📁 File Processing  
- File selection, compression ratios, QR code detection results
- Performance timing for image processing operations

### 📤 Upload Operations
- Detailed upload progress, network requests, and server responses
- State transitions and retry logic decisions

### 👤 User Actions
- Button clicks, retry attempts, item deletions
- Location permission requests and results

### 🎨 Queue Management
- Queue state changes, item counts by status
- Rendering operations and UI updates

## Performance Timing

The logger includes a `.timing()` method that automatically measures and logs operation duration:

```javascript
await this.logger.timing('Image compression', async () => {
  return await compressToWebP(originalFile)
})
```

This outputs both start and completion logs with precise timing information.

## Performance Optimizations

### Blob URL Caching
- Image URLs are cached to prevent flashing during progress updates
- Cached URLs are automatically cleaned up when items are deleted
- Reduces memory usage and improves rendering performance

### Efficient Progress Updates
- Progress bar updates use direct DOM manipulation instead of full re-rendering
- Only the progress elements are updated, keeping images stable
- Significantly reduces visual flashing and improves user experience

## Accessing Logs

### Browser DevTools
1. Open Developer Tools (F12)
2. Go to Console tab
3. Use console filters to show specific log levels
4. Search for specific operations using emojis (📤, 🎨, etc.)

### Filtering Logs
- Filter by level: `console.warn`, `console.error`
- Filter by component: Search for `[PosterForm]`
- Filter by operation: Search for emojis like `📤` (upload), `🎨` (render), `📍` (location)

## Common Debugging Scenarios

### Upload Issues
Search for: `📤 Starting upload` → `📤 Upload processing completed`
Look for error logs between these markers.

### Performance Problems  
Look for: `⏱️` timing logs to identify slow operations
Check compression ratios and file sizes.

### Queue State Issues
Search for: `📊 Queue status` to see item counts and states
Check `🎨 Queue rendered` for UI update issues.

### Location Problems
Search for: `📍` to trace geolocation request flow
Check for permission denials or accuracy issues.

## Example Log Filtering

To debug a specific upload:
1. Note the `fileId` from initial file selection log
2. Filter console by that ID to see the complete upload lifecycle
3. Look for state transitions and any error messages

The structured logging makes it easy to trace issues and understand the system's behavior in both development and production environments.
