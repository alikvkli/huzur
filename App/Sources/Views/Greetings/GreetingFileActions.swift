import HuzurKit
import Photos
import SwiftUI
import UIKit

@MainActor
@Observable
final class GreetingFileActions {
    enum Action {
        case share, save
    }

    enum Issue {
        case file, permission, save, refresh
    }

    struct SharedFile: Identifiable {
        let url: URL
        var id: URL { url }
    }

    var sharedFile: SharedFile?
    var issue: Issue?
    private var sharedDirectory: URL?
    private(set) var isWorking = false
    private(set) var savedID: UUID?

    func perform(_ action: Action, greeting: Greeting, files: GreetingFileStore?, online: Bool) {
        guard !isWorking, sharedDirectory == nil else { return }
        isWorking = true
        Task {
            defer { isWorking = false }

            guard let files else {
                issue = .file
                return
            }
            let file = greeting.primaryFile
            let source = online ? try? await files.file(file) : await files.cachedFile(file)
            guard let source, let staged = try? await Self.stageFile(source) else {
                issue = .file
                return
            }

            switch action {
            case .share:
                sharedDirectory = staged.deletingLastPathComponent()
                sharedFile = SharedFile(url: staged)
            case .save:
                defer { try? FileManager.default.removeItem(at: staged.deletingLastPathComponent()) }
                await save(staged, isVideo: greeting.isVideo)
            }
        }
    }

    func finishSharing() {
        if let sharedDirectory { try? FileManager.default.removeItem(at: sharedDirectory) }
        sharedDirectory = nil
    }

    func showRefreshError() {
        issue = .refresh
    }

    func dismissSavedFeedback() { savedID = nil }

    private nonisolated static func stageFile(_ source: URL) async throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let destination = directory.appending(path: "Tebrikler.\(source.pathExtension)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            try FileManager.default.copyItem(at: source, to: destination)
            return destination
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
    }

    private func save(_ file: URL, isVideo: Bool) async {
        let current = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        let status = current == .notDetermined ? await PHPhotoLibrary.requestAuthorization(for: .addOnly) : current
        guard status == .authorized || status == .limited else {
            issue = .permission
            return
        }
        do {
            try await Self.addToLibrary(file, isVideo: isVideo)
            savedID = UUID()
            AccessibilityNotification.Announcement(String(localized: "Fotoğraflara kaydedildi")).post()
        } catch {
            issue = .save
        }
    }

    /// Photos değişiklik bloğu kendi kuyruğunda çalışır; ana aktöre bağlı olmamalıdır.
    private nonisolated static func addToLibrary(_ file: URL, isVideo: Bool) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(with: isVideo ? .video : .photo, fileURL: file, options: nil)
        }
    }

    @ViewBuilder
    var feedback: some View {
        if isWorking {
            ProgressView("Dosya hazırlanıyor…")
                .padding(12)
                .background(.black.opacity(0.8), in: Capsule())
                .padding(.bottom, 12)
        } else if let savedID {
            Label("Fotoğraflara kaydedildi", systemImage: "checkmark")
                .font(.footnote.weight(.semibold))
                .padding(12)
                .background(.black.opacity(0.8), in: Capsule())
                .padding(.bottom, 12)
                .task(id: savedID) {
                    do {
                        try await Task.sleep(for: .seconds(2))
                        self.dismissSavedFeedback()
                    } catch {}
                }
        }
    }
}

struct GreetingActionPresentation: ViewModifier {
    @Bindable var actions: GreetingFileActions
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        content
            .sheet(item: $actions.sharedFile, onDismiss: actions.finishSharing) { item in
                GreetingShareSheet(file: item.url)
                    .ignoresSafeArea()
            }
            .alert(issueTitle, isPresented: Binding(
                get: { actions.issue != nil },
                set: { if !$0 { actions.issue = nil } }
            ), presenting: actions.issue) { issue in
                if issue == .permission {
                    Button("Ayarlar'ı aç") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    Button("Vazgeç", role: .cancel) {}
                } else {
                    Button("Tamam", role: .cancel) {}
                }
            } message: { issue in
                switch issue {
                case .file: Text("Bağlantınızı kontrol edip tekrar deneyin.")
                case .permission: Text("Tebriği kaydetmek için Ayarlar’dan Fotoğraflar’a ekleme izni verin.")
                case .save: Text("Fotoğraflar’a kaydedilemedi. Biraz sonra tekrar deneyin.")
                case .refresh: Text("Bağlantınızı kontrol edip tekrar deneyin.")
                }
            }
    }

    private var issueTitle: LocalizedStringKey {
        switch actions.issue {
        case .file, nil: "Tebrik indirilemedi"
        case .permission: "Fotoğraflara erişim izni yok"
        case .save: "Tebrik kaydedilemedi"
        case .refresh: "Tebrikler yenilenemedi"
        }
    }
}

private struct GreetingShareSheet: UIViewControllerRepresentable {
    let file: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [file], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
