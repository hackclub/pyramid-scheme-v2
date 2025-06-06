# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"

# QR Code scanning
pin "qr-scanner", to: "https://cdnjs.cloudflare.com/ajax/libs/qr-scanner/1.4.2/qr-scanner.min.js"
pin "@zxing/library", to: "https://unpkg.com/@zxing/library@0.20.0/esm/index.js"

# IndexedDB and image compression
pin "idb", to: "https://esm.sh/idb@8.0.0"
pin "browser-image-compression", to: "https://esm.sh/browser-image-compression@2.0.2"

# Utility modules
pin_all_from "app/javascript/utils", under: "utils"
