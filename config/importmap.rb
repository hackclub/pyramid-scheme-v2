# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"

# QR Code scanning with jsQR
pin "jsqr", to: "https://esm.sh/jsqr@1.4.0"

# IndexedDB and image compression
pin "idb", to: "https://esm.sh/idb@8.0.0"
pin "browser-image-compression", to: "https://esm.sh/browser-image-compression@2.0.2"
