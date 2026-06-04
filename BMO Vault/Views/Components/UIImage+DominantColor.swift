import UIKit
import SwiftUI

extension UIImage {
    func dominantColor() -> Color {
        guard let cgImage = self.cgImage else { return Color.bmoDeepBackground }
        
        let width = 50
        let height = 50
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        
        var pixelData = [UInt8](repeating: 0, count: width * height * bytesPerPixel)
        
        guard let context = CGContext(data: &pixelData,
                                      width: width,
                                      height: height,
                                      bitsPerComponent: 8,
                                      bytesPerRow: bytesPerRow,
                                      space: colorSpace,
                                      bitmapInfo: bitmapInfo) else {
            return Color.bmoDeepBackground
        }
        
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        
        var rTotal = 0
        var gTotal = 0
        var bTotal = 0
        
        for x in 0..<width {
            for y in 0..<height {
                let offset = (y * bytesPerRow) + (x * bytesPerPixel)
                rTotal += Int(pixelData[offset])
                gTotal += Int(pixelData[offset + 1])
                bTotal += Int(pixelData[offset + 2])
            }
        }
        
        let count = width * height
        let r = CGFloat(rTotal) / CGFloat(count) / 255.0
        let g = CGFloat(gTotal) / CGFloat(count) / 255.0
        let b = CGFloat(bTotal) / CGFloat(count) / 255.0
        
        let uiColor = UIColor(red: r, green: g, blue: b, alpha: 1.0)
        
        // DARK MODE GUARD: Prevent extreme brightness/flashbang
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        
        uiColor.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        
        // Clamp brightness to a max of 0.4 for a deep, rich dark aesthetic
        let safeBrightness = min(brightness, 0.4)
        // Optionally boost saturation slightly so the color pops in the dark
        let safeSaturation = min(saturation * 1.2, 1.0)
        
        let safeColor = UIColor(hue: hue, saturation: safeSaturation, brightness: safeBrightness, alpha: alpha)
        
        return Color(safeColor)
    }
}
