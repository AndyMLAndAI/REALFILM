import Foundation
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

/// Linear scene-referred halation backscatter model using O(W×H) 2-pass sliding-window blur.
/// Radius scales proportionally with frame resolution so halos remain consistent across preview and export sizes.
public enum HalationModel {
    private static func slidingBoxBlurPass(src: [Float], dst: inout [Float], width: Int, height: Int, radius: Int) {
        let win = Float(radius * 2 + 1)
        var temp = [Float](repeating: 0, count: width * height)

        // Horizontal sliding window
        for y in 0..<height {
            let row = y * width
            var sum: Float = 0
            for k in (-radius)...radius {
                sum += src[row + max(0, min(width - 1, k))]
            }
            temp[row] = sum / win
            if width > 1 {
                for x in 1..<width {
                    let addIdx = min(width - 1, x + radius)
                    let remIdx = max(0, x - radius - 1)
                    sum += src[row + addIdx] - src[row + remIdx]
                    temp[row + x] = sum / win
                }
            }
        }

        // Vertical sliding window
        for x in 0..<width {
            var sum: Float = 0
            for k in (-radius)...radius {
                sum += temp[max(0, min(height - 1, k)) * width + x]
            }
            dst[x] = sum / win
            if height > 1 {
                for y in 1..<height {
                    let addRow = min(height - 1, y + radius)
                    let remRow = max(0, y - radius - 1)
                    sum += temp[addRow * width + x] - temp[remRow * width + x]
                    dst[y * width + x] = sum / win
                }
            }
        }
    }

    public static func apply(
        buffer: inout [Float],
        width: Int,
        height: Int,
        params: HalationParameters
    ) {
        guard params.enabled, params.strength > 1.0e-5, width > 0, height > 0 else { return }
        let pixelCount = width * height
        guard buffer.count == pixelCount * 3 else { return }

        let thr = Float(params.threshold)
        let strength = Float(params.strength)
        let resScale = Float(max(width, height)) / 720.0
        let radius = max(1, min(16, Int(round(Float(params.radius) * resScale))))
        let tintR = params.tintRGB.count == 3 ? Float(params.tintRGB[0]) : 1.0
        let tintG = params.tintRGB.count == 3 ? Float(params.tintRGB[1]) : 0.32
        let tintB = params.tintRGB.count == 3 ? Float(params.tintRGB[2]) : 0.12

        var energy = [Float](repeating: 0, count: pixelCount)
        var anyBright = false
        for i in 0..<pixelCount {
            let luma = 0.2126 * buffer[i * 3] + 0.7152 * buffer[i * 3 + 1] + 0.0722 * buffer[i * 3 + 2]
            if luma > thr {
                let excess = luma - thr
                energy[i] = excess / (1.0 + excess * 0.5)
                anyBright = true
            }
        }
        guard anyBright else { return }

        var pass1 = [Float](repeating: 0, count: pixelCount)
        var pass2 = [Float](repeating: 0, count: pixelCount)
        slidingBoxBlurPass(src: energy, dst: &pass1, width: width, height: height, radius: radius)
        slidingBoxBlurPass(src: pass1, dst: &pass2, width: width, height: height, radius: max(1, radius / 2))

        for i in 0..<pixelCount {
            let h = pass2[i] * strength
            let idx = i * 3
            buffer[idx] += h * tintR
            buffer[idx + 1] += h * tintG
            buffer[idx + 2] += h * tintB
        }
    }
}
