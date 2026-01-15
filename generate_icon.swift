#!/usr/bin/env swift

import AppKit
import Foundation

// App Icon Generator for spotCP
// Generates all required sizes for macOS app icon

let sizes: [(size: Int, scale: Int, name: String)] = [
    (16, 1, "16x16"),
    (16, 2, "16x16@2x"),
    (32, 1, "32x32"),
    (32, 2, "32x32@2x"),
    (128, 1, "128x128"),
    (128, 2, "128x128@2x"),
    (256, 1, "256x256"),
    (256, 2, "256x256@2x"),
    (512, 1, "512x512"),
    (512, 2, "512x512@2x"),
]

// Grau-Blau Hintergrund
let backgroundColor = NSColor(red: 0.35, green: 0.42, blue: 0.49, alpha: 1.0) // #5A6B7D

// Output directory
let outputDir = "spotCP-app/spotCP/Assets.xcassets/AppIcon.appiconset"
let baseDir = FileManager.default.currentDirectoryPath

// Create output directory
let fullOutputDir = "\(baseDir)/\(outputDir)"
try? FileManager.default.createDirectory(atPath: fullOutputDir, withIntermediateDirectories: true)

func generateIcon(pixelSize: Int, name: String) -> Bool {
    let size = CGFloat(pixelSize)
    
    // Create bitmap with explicit pixel dimensions
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        print("Failed to create bitmap for \(name)")
        return false
    }
    
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    
    // Draw rounded rect background
    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let cornerRadius = size * 0.22 // macOS icon corner radius
    let path = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
    backgroundColor.setFill()
    path.fill()
    
    // Draw SF Symbol - scale to fit nicely in the icon
    let symbolSize = size * 0.6
    
    // Use hierarchical rendering with white as primary color
    // This makes the circle outline and arrows white, with inner parts slightly transparent
    let symbolConfig = NSImage.SymbolConfiguration(pointSize: symbolSize, weight: .semibold)
        .applying(NSImage.SymbolConfiguration(hierarchicalColor: .white))
    
    // Use the non-filled circle variant so we see the arrows
    if let symbolImage = NSImage(systemSymbolName: "arrow.up.arrow.down.circle", accessibilityDescription: nil)?
        .withSymbolConfiguration(symbolConfig) {
        
        // Calculate centered position
        let symbolRect = NSRect(
            x: (size - symbolSize) / 2,
            y: (size - symbolSize) / 2,
            width: symbolSize,
            height: symbolSize
        )
        
        // Draw the symbol
        symbolImage.draw(in: symbolRect, from: .zero, operation: .sourceOver, fraction: 1.0)
    }
    
    NSGraphicsContext.restoreGraphicsState()
    
    // Save as PNG
    guard let pngData = bitmap.representation(using: .png, properties: [:]) else {
        print("Failed to create PNG for \(name)")
        return false
    }
    
    let filePath = "\(fullOutputDir)/icon_\(name).png"
    do {
        try pngData.write(to: URL(fileURLWithPath: filePath))
        print("✓ Generated \(name) (\(pixelSize)x\(pixelSize))")
        return true
    } catch {
        print("✗ Failed to write \(name): \(error)")
        return false
    }
}

// Generate Contents.json
let contentsJSON = """
{
  "images" : [
    { "filename" : "icon_16x16.png", "idiom" : "mac", "scale" : "1x", "size" : "16x16" },
    { "filename" : "icon_16x16@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "16x16" },
    { "filename" : "icon_32x32.png", "idiom" : "mac", "scale" : "1x", "size" : "32x32" },
    { "filename" : "icon_32x32@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "32x32" },
    { "filename" : "icon_128x128.png", "idiom" : "mac", "scale" : "1x", "size" : "128x128" },
    { "filename" : "icon_128x128@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "128x128" },
    { "filename" : "icon_256x256.png", "idiom" : "mac", "scale" : "1x", "size" : "256x256" },
    { "filename" : "icon_256x256@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "256x256" },
    { "filename" : "icon_512x512.png", "idiom" : "mac", "scale" : "1x", "size" : "512x512" },
    { "filename" : "icon_512x512@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "512x512" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
"""

print("Generating spotCP App Icon...")
print("Output: \(fullOutputDir)\n")

// Generate all sizes
var success = true
for (size, scale, name) in sizes {
    let pixelSize = size * scale
    if !generateIcon(pixelSize: pixelSize, name: name) {
        success = false
    }
}

// Write Contents.json
let contentsPath = "\(fullOutputDir)/Contents.json"
do {
    try contentsJSON.write(toFile: contentsPath, atomically: true, encoding: .utf8)
    print("\n✓ Generated Contents.json")
} catch {
    print("\n✗ Failed to write Contents.json: \(error)")
    success = false
}

print("\n" + (success ? "✅ Icon generation complete!" : "⚠️ Some icons failed to generate"))
