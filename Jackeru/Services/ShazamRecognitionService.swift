import AVFAudio
import Combine
import Foundation
import ShazamKit

struct ShazamSuggestion: Equatable, Sendable {
    var title: String
    var artist: String
    var albumTitle: String
}

@MainActor
final class ShazamRecognitionStore: ObservableObject {
    @Published var isRecognizing = false
    @Published var suggestion: ShazamSuggestion?
    @Published var lastError: String?

    private var session: SHSession?
    private var delegateProxy: ShazamSessionDelegateProxy?

    func recognize(audioURL: URL) async {
        isRecognizing = true
        defer { isRecognizing = false }

        do {
            let recognizedSuggestion = try await recognizeSuggestion(audioURL: audioURL)
            suggestion = recognizedSuggestion
            lastError = recognizedSuggestion == nil ? "ShazamKit で一致する候補が見つかりませんでした。" : nil
        } catch {
            lastError = "ShazamKit の認識に失敗しました。\(error.localizedDescription)"
        }
    }

    func clear() {
        suggestion = nil
        lastError = nil
    }

    private func recognizeSuggestion(audioURL: URL) async throws -> ShazamSuggestion? {
        let signature = try makeSignature(for: audioURL)
        let session = SHSession()
        let delegateProxy = ShazamSessionDelegateProxy()
        self.session = session
        self.delegateProxy = delegateProxy
        session.delegate = delegateProxy

        defer {
            self.session = nil
            self.delegateProxy = nil
        }

        return try await delegateProxy.match(signature: signature, with: session)
    }

    private func makeSignature(for audioURL: URL) throws -> SHSignature {
        let file = try AVAudioFile(forReading: audioURL)
        let generator = SHSignatureGenerator()
        let bufferCapacity: AVAudioFrameCount = 2048

        while true {
            guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: bufferCapacity) else {
                break
            }
            try file.read(into: buffer)
            if buffer.frameLength == 0 {
                break
            }
            try generator.append(buffer, at: nil)
        }

        return generator.signature()
    }
}

private final class ShazamSessionDelegateProxy: NSObject, SHSessionDelegate {
    private var continuation: CheckedContinuation<ShazamSuggestion?, Error>?

    @MainActor
    func match(signature: SHSignature, with session: SHSession) async throws -> ShazamSuggestion? {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            session.match(signature)
        }
    }

    func session(_ session: SHSession, didFind match: SHMatch) {
        let mediaItem = match.mediaItems.first
        let suggestion = mediaItem.map {
            ShazamSuggestion(
                title: $0.title ?? "",
                artist: $0.artist ?? "",
                albumTitle: $0.subtitle ?? ""
            )
        }
        let continuation = continuation
        self.continuation = nil
        continuation?.resume(returning: suggestion)
    }

    func session(_ session: SHSession, didNotFindMatchFor signature: SHSignature, error: Error?) {
        let continuation = continuation
        self.continuation = nil
        if let error {
            continuation?.resume(throwing: error)
        } else {
            continuation?.resume(returning: nil)
        }
    }
}
