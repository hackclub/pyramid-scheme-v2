const CACHE_NAME = 'pyramid-scheme-v1';
const OFFLINE_CACHE = 'offline-v1';

// Files to cache for offline functionality  
const STATIC_CACHE_URLS = [
  '/',
  '/posters/new',
  '/dashboard'
];

// Install event - cache static resources
self.addEventListener('install', event => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then(cache => {
        console.log('Caching static resources');
        // Cache each URL individually to avoid failing if one fails
        return Promise.allSettled(
          STATIC_CACHE_URLS.map(url => 
            cache.add(url).catch(err => {
              console.log('Failed to cache:', url, err);
              return null;
            })
          )
        );
      })
      .then(() => {
        console.log('Service worker installed');
        self.skipWaiting();
      })
      .catch(err => {
        console.log('Service worker install failed:', err);
      })
  );
});

// Activate event - clean up old caches
self.addEventListener('activate', event => {
  event.waitUntil(
    caches.keys().then(cacheNames => {
      return Promise.all(
        cacheNames.map(cacheName => {
          if (cacheName !== CACHE_NAME && cacheName !== OFFLINE_CACHE) {
            console.log('Deleting old cache:', cacheName);
            return caches.delete(cacheName);
          }
        })
      );
    }).then(() => self.clients.claim())
  );
});

// Fetch event - serve from cache when offline
self.addEventListener('fetch', event => {
  // Handle poster upload page specifically
  if (event.request.url.includes('/posters/new')) {
    event.respondWith(
      caches.match(event.request)
        .then(response => {
          if (response) {
            return response;
          }
          return fetch(event.request).then(response => {
            // Cache successful responses
            if (response.status === 200) {
              const responseClone = response.clone();
              caches.open(CACHE_NAME).then(cache => {
                cache.put(event.request, responseClone);
              });
            }
            return response;
          });
        })
        .catch(() => {
          // Return cached version if available
          return caches.match('/posters/new');
        })
    );
    return;
  }

  // Handle other requests
  event.respondWith(
    caches.match(event.request)
      .then(response => {
        // Return cached version if available
        if (response) {
          return response;
        }
        
        // Try to fetch from network
        return fetch(event.request).then(response => {
          // Only cache successful responses
          if (response.status === 200) {
            const responseClone = response.clone();
            
            // Cache CSS, JS, images, and fonts
            if (event.request.url.includes('/assets/') || 
                event.request.destination === 'image' ||
                event.request.destination === 'style' ||
                event.request.destination === 'script' ||
                event.request.destination === 'font') {
              caches.open(CACHE_NAME).then(cache => {
                cache.put(event.request, responseClone);
              });
            }
          }
          return response;
        });
      })
      .catch(() => {
        // Offline fallback
        if (event.request.destination === 'document') {
          return caches.match('/dashboard') || caches.match('/');
        }
      })
  );
});

// Handle background sync for poster uploads
self.addEventListener('sync', event => {
  if (event.tag === 'poster-upload') {
    event.waitUntil(
      // This will be handled by the poster upload controller
      self.registration.showNotification('Upload queued', {
        body: 'Your poster will be uploaded when you\'re back online',
        icon: '/favicon.ico'
      })
    );
  }
});
