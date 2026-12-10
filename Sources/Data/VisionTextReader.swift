import Foundation
import Vision

/// Reads text from a screenshot with Apple's Vision framework. Everything runs on the device.
struct VisionTextReader: ScreenshotTextReader {
    func fragments(in imageData: Data) async throws -> [RecognizedFragment] {
        try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            // Correction would "fix" names such as iCloud+ into ordinary words.
            request.usesLanguageCorrection = false
            request.automaticallyDetectsLanguage = true

            do {
                try VNImageRequestHandler(data: imageData).perform([request])
            } catch {
                throw ScreenReadError.unreadableImage
            }

            return (request.results ?? []).compactMap { observation in
                guard let text = observation.topCandidates(1).first?.string else { return nil }
                let box = observation.boundingBox
                // Vision's origin is bottom left; the parser expects top left.
                return RecognizedFragment(text: text, minX: box.minX, midY: 1 - box.midY, height: box.height)
            }
        }.value
    }
}
