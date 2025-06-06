// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

// Block service worker registration and remove existing ones
if ('serviceWorker' in navigator) {
  // Prevent any new service worker registrations
  navigator.serviceWorker.register = function() {
    return Promise.resolve();
  };
  // Clear all service worker registrations
  navigator.serviceWorker.getRegistrations().then(registrations => {
    const unregisterPromises = registrations.map(registration => {
      return registration.unregister();
    });
    
    return Promise.all(unregisterPromises);
  }).then(() => {
    // Also clear any cached service worker controller
    if (navigator.serviceWorker.controller) {
      navigator.serviceWorker.controller.postMessage({ action: 'skipWaiting' });
    }
    
    // Clear service worker caches
    if ('caches' in window) {
      caches.keys().then(cacheNames => {
        return Promise.all(
          cacheNames.map(cacheName => {
            return caches.delete(cacheName);
          })
        );
      });
    }
  }).catch(() => {
    // Silently handle any errors
  });
}
