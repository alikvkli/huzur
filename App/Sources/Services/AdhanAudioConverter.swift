import AVFoundation
import Foundation
import HuzurKit

extension AdhanSoundStore {
    /// m4a baytlarını 16-bit lineer PCM caf'e çevirir (bildirim sesi için geçerli biçim).
    static let convertWithAVFoundation: Convert = { source, destination in
        let input = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).m4a")
        try source.write(to: input)
        defer { try? FileManager.default.removeItem(at: input) }

        let file = try AVAudioFile(forReading: input)
        let format = file.processingFormat
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
        ]
        let out = try AVAudioFile(forWriting: destination, settings: settings, commonFormat: format.commonFormat, interleaved: format.isInterleaved)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 32768) else {
            throw CocoaError(.fileWriteUnknown)
        }
        var frames: AVAudioFramePosition = 0
        while file.framePosition < file.length {
            try file.read(into: buffer)
            if buffer.frameLength == 0 { break }
            try out.write(from: buffer)
            frames += AVAudioFramePosition(buffer.frameLength)
        }
        // Bildirim sesi 30 sn'den kısa olmalı (§8.5); aksi halde dosya atılır, çağıran gömülü varsayılana düşer.
        if Double(frames) / format.sampleRate >= 30 {
            try? FileManager.default.removeItem(at: destination)
            throw CocoaError(.fileReadCorruptFile)
        }
    }
}
