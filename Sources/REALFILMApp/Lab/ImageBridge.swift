import Foundation
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import UIKit
import RealFilmCore

enum ExportFormatOption: String, CaseIterable, Identifiable {
    case tiff16 = "16-bit TIFF (Linear sRGB)"
    case jpeg = "JPEG (sRGB, High quality)"
    case dngCopy = "Original RAW / DNG copy"
    case rfnegBundle = ".rfneg Bundle"

    var id: String { rawValue }
    var fileExtension: String {
        switch self {
        case .tiff16: return "tiff"
        case .jpeg: return "jpg"
        case .dngCopy: return "dng"
        case .rfnegBundle: return "rfneg"
        }
    }
    var colorSpaceLabel: String {
        switch self {
        case .tiff16: return "Linear sRGB"
        case .jpeg: return "sRGB"
        case .dngCopy: return "Camera native"
        case .rfnegBundle: return "Density Float32"
        }
    }
}

/// Bridges linear scene-referred CoreImage buffers (`CIRAWFilter`) and `RealFilmCore` float buffers.
enum ImageBridge {
    // Apple documents CIContext as thread-safe for concurrent rendering across threads.
    nonisolated(unsafe) private static let ciContext = CIContext(options: [
        .workingColorSpace: CGColorSpace(name: CGColorSpace.extendedLinearSRGB) as Any,
        .useSoftwareRenderer: false
    ])

    static func decodeLinearRAW(from data: Data, maxDimension: Int = 1280) -> (width: Int, height: Int, rgb: [Float])? {
        guard let rawFilter = CIRAWFilter(imageData: data, identifierHint: UTType.rawImage.identifier) else {
            return nil
        }
        rawFilter.boostAmount = 0.0
        rawFilter.shadowBias = 0.0
        rawFilter.extendedDynamicRangeAmount = 0.0
        rawFilter.localToneMapAmount = 0.0
        guard let output = rawFilter.outputImage else { return nil }
        return extractLinearRGB(from: output, maxDimension: maxDimension)
    }

    static func decodeLinearFromImageData(_ data: Data, maxDimension: Int = 1280) -> (width: Int, height: Int, rgb: [Float])? {
        if let raw = decodeLinearRAW(from: data, maxDimension: maxDimension) {
            return raw
        }
        guard let ci = CIImage(data: data, options: [.applyOrientationProperty: true]) else { return nil }
        return extractLinearRGB(from: ci, maxDimension: maxDimension)
    }

    static func extractLinearRGB(from ciImage: CIImage, maxDimension: Int) -> (width: Int, height: Int, rgb: [Float])? {
        let extent = ciImage.extent
        guard !extent.isInfinite, !extent.isEmpty, extent.width > 1, extent.height > 1 else { return nil }
        let longEdge = max(extent.width, extent.height)
        let scale = longEdge > CGFloat(maxDimension) ? CGFloat(maxDimension) / longEdge : 1.0
        let scaled = ciImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let integral = scaled.extent.integral
        guard !integral.isInfinite, integral.width >= 1, integral.height >= 1 else { return nil }
        let w = Int(integral.width)
        let h = Int(integral.height)

        var rgba = [Float](repeating: 0, count: w * h * 4)
        let colorSpace = CGColorSpace(name: CGColorSpace.linearSRGB) ?? CGColorSpaceCreateDeviceRGB()
        ciContext.render(
            scaled,
            toBitmap: &rgba,
            rowBytes: w * 4 * MemoryLayout<Float>.size,
            bounds: integral,
            format: .RGBAf,
            colorSpace: colorSpace
        )

        var rgb = [Float](repeating: 0, count: w * h * 3)
        for i in 0..<(w * h) {
            rgb[i * 3] = max(0, rgba[i * 4])
            rgb[i * 3 + 1] = max(0, rgba[i * 4 + 1])
            rgb[i * 3 + 2] = max(0, rgba[i * 4 + 2])
        }
        return (w, h, rgb)
    }

    static func makeSyntheticLinearTestScene(width: Int = 720, height: Int = 480) -> (width: Int, height: Int, rgb: [Float]) {
        var rgb = [Float](repeating: 0, count: width * height * 3)
        for y in 0..<height {
            let v = Float(y) / Float(max(1, height - 1))
            for x in 0..<width {
                let u = Float(x) / Float(max(1, width - 1))
                var r: Float
                var g: Float
                var b: Float
                if u < 0.30 && v < 0.72 {
                    let pane = (sin(v * 22.0) > 0.94 || sin(u * 26.0) > 0.94)
                    if pane {
                        r = 0.08; g = 0.075; b = 0.07
                    } else {
                        let sky = 0.62 + (1.0 - v) * 0.28 + (0.30 - u) * 0.35
                        r = sky * 1.02; g = sky * 1.00; b = sky * 0.97
                    }
                } else if v > 0.56 {
                    let falloff = max(0.25, 1.0 - abs(u - 0.52) * 0.85)
                    let grain = 0.015 * sin(v * 140.0 + sin(u * 12.0) * 1.5)
                    r = (0.32 * falloff + grain)
                    g = (0.20 * falloff + grain * 0.6)
                    b = (0.095 * falloff + grain * 0.3)
                } else {
                    let light = 0.14 + 0.36 * max(0, 1.0 - (u - 0.30) * 1.15 - v * 0.25)
                    r = light * 1.04; g = light * 1.00; b = light * 0.92
                }

                let dx = (u - 0.63) / 0.055
                let dy = (v - 0.50) / 0.14
                if dx * dx + dy * dy < 1.0 && v > 0.38 {
                    let shade = max(0.2, 0.9 - dx * 0.45)
                    r = 0.26 * shade; g = 0.24 * shade; b = 0.19 * shade
                }

                let cx = (u - 0.49) / 0.036
                let cy = (v - 0.67) / 0.025
                if cx * cx + cy * cy < 1.0 {
                    let spec = max(0.25, 0.85 - cx * 0.35 - cy * 0.2)
                    r = 0.46 * spec; g = 0.37 * spec; b = 0.14 * spec
                }

                let idx = (y * width + x) * 3
                rgb[idx] = max(0.002, r)
                rgb[idx + 1] = max(0.002, g)
                rgb[idx + 2] = max(0.002, b)
            }
        }
        return (width, height, rgb)
    }

    static func makeUIImage(fromSRGBFloat rgb: [Float], width: Int, height: Int, addRebateBorder: Bool = false) -> UIImage? {
        guard width > 0, height > 0, rgb.count == width * height * 3 else { return nil }
        var rgba = [UInt8](repeating: 255, count: width * height * 4)
        for i in 0..<(width * height) {
            rgba[i * 4] = UInt8(max(0, min(255, Int(rgb[i * 3] * 255.0 + 0.5))))
            rgba[i * 4 + 1] = UInt8(max(0, min(255, Int(rgb[i * 3 + 1] * 255.0 + 0.5))))
            rgba[i * 4 + 2] = UInt8(max(0, min(255, Int(rgb[i * 3 + 2] * 255.0 + 0.5))))
            rgba[i * 4 + 3] = 255
        }
        let srgb = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let provider = CGDataProvider(data: Data(rgba) as CFData),
              let cg = CGImage(
                width: width, height: height,
                bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                space: srgb,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
              ) else { return nil }

        let img = UIImage(cgImage: cg)
        if !addRebateBorder { return img }

        let pad: CGFloat = max(12, CGFloat(width) * 0.03)
        let total = CGSize(width: CGFloat(width) + pad * 2, height: CGFloat(height) + pad * 2)
        let renderer = UIGraphicsImageRenderer(size: total)
        return renderer.image { ctx in
            UIColor(red: 0.09, green: 0.075, blue: 0.06, alpha: 1.0).setFill()
            ctx.fill(CGRect(origin: .zero, size: total))
            img.draw(in: CGRect(x: pad, y: pad, width: CGFloat(width), height: CGFloat(height)))
        }
    }

    /// Encodes true scene-referred linear sRGB Float32 data into a properly tagged 16-bit Linear sRGB TIFF.
    static func encode16BitLinearTIFF(linearRGB: [Float], width: Int, height: Int) -> Data? {
        guard width > 0, height > 0, linearRGB.count == width * height * 3 else { return nil }
        var rgba16 = [UInt16](repeating: 65535, count: width * height * 4)
        for i in 0..<(width * height) {
            rgba16[i * 4] = UInt16(max(0, min(65535, Int(linearRGB[i * 3] * 65535.0 + 0.5))))
            rgba16[i * 4 + 1] = UInt16(max(0, min(65535, Int(linearRGB[i * 3 + 1] * 65535.0 + 0.5))))
            rgba16[i * 4 + 2] = UInt16(max(0, min(65535, Int(linearRGB[i * 3 + 2] * 65535.0 + 0.5))))
            rgba16[i * 4 + 3] = 65535
        }
        let byteData = rgba16.withUnsafeBufferPointer { Data(buffer: $0) }
        guard let provider = CGDataProvider(data: byteData as CFData),
              let cs = CGColorSpace(name: CGColorSpace.linearSRGB),
              let cg = CGImage(
                width: width, height: height,
                bitsPerComponent: 16, bitsPerPixel: 64, bytesPerRow: width * 8,
                space: cs,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder16Little.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
              ) else { return nil }

        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.tiff.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(dest, cg, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return out as Data
    }
}
