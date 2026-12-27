import Foundation
import Testing

/// RC-T41 kalıcı bağımlılık ve ağ yüzeyi denetimi (RC-FR-001, RC-FR-024, RC-FR-072, RC-AC-7, RC-AC-13).
@Suite("Bağımlılık taraması (RC-T41)")
struct DependencyAuditTests {

    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // VakitKitTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // VakitKit
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // repo root
    }

    // MARK: - 1. PrayerTimes & Notifications -> Remote yalıtımı (RC-FR-024, RC-AC-7)

    @Test("PrayerTimes/ ve Notifications/ içinden Remote/'a import veya sembol başvurusu yoktur")
    func prayerTimesAndNotificationsDoNotDependOnRemote() throws {
        let vakitKitRoot = Self.repoRoot.appendingPathComponent("Packages/VakitKit/Sources/VakitKit")
        let remoteDir = vakitKitRoot.appendingPathComponent("Remote")
        let prayerTimesFiles = try Self.swiftFiles(in: vakitKitRoot.appendingPathComponent("PrayerTimes"))
        let notificationsFiles = try Self.swiftFiles(in: vakitKitRoot.appendingPathComponent("Notifications"))

        #expect(!prayerTimesFiles.isEmpty)
        #expect(!notificationsFiles.isEmpty)

        let remoteSymbols = try Self.extractRemoteDeclaredSymbols(in: remoteDir)
        // Sembol çıkarıcının sessizce bozulmadığını doğrula.
        let expectedCoreSymbols: Set<String> = [
            "RemoteConfigClient",
            "MetricsClient",
            "RemoteSync",
            "EffectiveRemoteConfig",
            "Manifest",
            "RemoteCache",
            "SignatureVerifier",
            "CityOverrides",
            "applyingCityOverrides",
        ]
        #expect(expectedCoreSymbols.isSubset(of: remoteSymbols))

        var importViolations: [String] = []
        var symbolViolations: [String] = []

        for fileURL in prayerTimesFiles + notificationsFiles {
            let relPath = Self.relativePath(of: fileURL)
            let stripped = Self.stripCommentsAndStringLiterals(try String(contentsOf: fileURL, encoding: .utf8))

            for (lineNo, module) in Self.extractImports(fromStripped: stripped) where module != "Foundation" {
                importViolations.append("\(relPath):\(lineNo): import \(module)")
            }

            let lines = stripped.components(separatedBy: "\n")
            for (idx, line) in lines.enumerated() {
                for token in Self.identifiers(in: line) where remoteSymbols.contains(token) {
                    symbolViolations.append("\(relPath):\(idx + 1): \(token)")
                }
            }
        }

        #expect(
            importViolations.isEmpty,
            "PrayerTimes/ ve Notifications/ yalnızca Foundation import edebilir: \(importViolations)"
        )
        #expect(
            symbolViolations.isEmpty,
            "PrayerTimes/ ve Notifications/ içinden Remote/ sembollerine başvuru bulundu: \(symbolViolations)"
        )
    }

    // MARK: - 2. URLSession ve ağ yüzeyi yalnızca iki istemcide (RC-FR-072, RC-AC-13)

    @Test("URLSession ve HTTP istek API'leri yalnızca RemoteConfigClient ve MetricsClient içindedir")
    func urlSessionIsRestrictedToTwoClients() throws {
        let productionRoots = [
            "Packages/VakitKit/Sources",
            "App",
            "Shared",
            "Widgets",
        ]

        let allowedClientFiles: Set<String> = [
            "Packages/VakitKit/Sources/VakitKit/Remote/RemoteConfigClient.swift",
            "Packages/VakitKit/Sources/VakitKit/Remote/Metrics/MetricsClient.swift",
            "Packages/VakitKit/Sources/VakitKit/Remote/HatimGroupClient.swift",
        ]
        // RC-T41 tarama notu: RemoteSync.init test enjeksiyonu için opsiyonel `URLSession?` parametrelerini
        // doğrudan iki istemciye iletir; kendi başına oturum oluşturmaz, yapılandırmaz ve istek atmaz.
        let allowedPassThroughFile = "Packages/VakitKit/Sources/VakitKit/Remote/RemoteSync.swift"

        let activeNetworkIdentifiers: Set<String> = [
            "URLSessionConfiguration",
            "URLRequest",
            "URLProtocol",
            "NSURLSession",
            "NSURLConnection",
            "URLConnection",
            "CFNetwork",
            "NWConnection",
            "NWListener",
            "WKWebView",
            "SFSafariViewController",
        ]

        var filesWithClientSessionUsage: Set<String> = []
        var activeNetworkViolations: [String] = []
        var urlSessionTypeViolations: [String] = []

        for root in productionRoots {
            let files = try Self.swiftFiles(in: Self.repoRoot.appendingPathComponent(root))
            #expect(!files.isEmpty, "\(root) altında Swift dosyası bulunamadı")

            for fileURL in files {
                let relPath = Self.relativePath(of: fileURL)
                let stripped = Self.stripCommentsAndStringLiterals(try String(contentsOf: fileURL, encoding: .utf8))
                let lines = stripped.components(separatedBy: "\n")

                for (idx, line) in lines.enumerated() {
                    let lineNo = idx + 1
                    let tokens = Self.identifiers(in: line)

                    let hasDirectSessionInitOrShared = Self.matchesRegex(
                        #"URLSession\s*(\(|\.)"#,
                        in: line
                    )
                    let matchedActiveAPIs = tokens.filter { activeNetworkIdentifiers.contains($0) }

                    if hasDirectSessionInitOrShared || !matchedActiveAPIs.isEmpty {
                        if allowedClientFiles.contains(relPath) {
                            filesWithClientSessionUsage.insert(relPath)
                        } else {
                            let detail = matchedActiveAPIs.isEmpty ? "URLSession( / URLSession." : matchedActiveAPIs.joined(separator: ", ")
                            activeNetworkViolations.append("\(relPath):\(lineNo): \(detail)")
                        }
                    }

                    let sessionTypeTokens = tokens.filter { $0.hasPrefix("URLSession") }
                    guard !sessionTypeTokens.isEmpty else { continue }

                    if allowedClientFiles.contains(relPath) {
                        filesWithClientSessionUsage.insert(relPath)
                    } else if relPath == allowedPassThroughFile {
                        // Yalnızca `configSession: URLSession?` / `metricsSession: URLSession?` parametre imzasına izin verilir.
                        let isOptionalDIParam = Self.matchesRegex(
                            #"^\s*(configSession|metricsSession)\s*:\s*URLSession\?\s*(=\s*nil)?\s*,?\s*$"#,
                            in: line
                        )
                        if !isOptionalDIParam {
                            urlSessionTypeViolations.append("\(relPath):\(lineNo): \(line.trimmingCharacters(in: .whitespaces))")
                        }
                    } else {
                        urlSessionTypeViolations.append("\(relPath):\(lineNo): \(sessionTypeTokens.joined(separator: ", "))")
                    }
                }
            }
        }

        #expect(
            filesWithClientSessionUsage == allowedClientFiles,
            "İki ağ istemcisinin (RemoteConfigClient, MetricsClient) konumu değişmiş olabilir: \(filesWithClientSessionUsage)"
        )
        #expect(
            activeNetworkViolations.isEmpty,
            "İki istemci dışında URLSession oluşturma/istek veya ağ API'si kullanımı bulundu: \(activeNetworkViolations)"
        )
        #expect(
            urlSessionTypeViolations.isEmpty,
            "İzinli istemciler dışında URLSession başvurusu bulundu: \(urlSessionTypeViolations)"
        )
    }

    // MARK: - 3. Üçüncü parti SDK ve harici paket yasağı (RC-FR-001, RC-AC-13, Anayasa I & VI)

    @Test("Session Replay (spec 018) dışında üçüncü parti SDK, harici SwiftPM paketi veya ikili çerçeve yoktur")
    func noThirdPartySDKsOrExternalPackages() throws {
        // 3a. Packages/VakitKit/Package.swift içinde harici .package(...) bağımlılığı olmamalı.
        let packageSwiftURL = Self.repoRoot.appendingPathComponent("Packages/VakitKit/Package.swift")
        let packageSwift = Self.stripCommentsAndStringLiterals(
            try String(contentsOf: packageSwiftURL, encoding: .utf8)
        )
        #expect(
            !Self.matchesRegex(#"\.\s*package\s*\("#, in: packageSwift),
            "Packages/VakitKit/Package.swift içinde harici paket bağımlılığı olmamalıdır"
        )

        // 3b. project.yml içinde yalnızca yerel VakitKit paketi olmalı; uzak URL / Carthage / CocoaPods / xcframework olmamalı.
        let projectYmlURL = Self.repoRoot.appendingPathComponent("project.yml")
        let projectYmlLines = try String(contentsOf: projectYmlURL, encoding: .utf8)
            .components(separatedBy: "\n")
            .map { line -> String in
                if let hashIdx = line.firstIndex(of: "#") {
                    return String(line[..<hashIdx])
                }
                return line
            }
        let projectYmlClean = projectYmlLines.joined(separator: "\n")

        let forbiddenProjectYmlPatterns = [
            #"^\s*url\s*:"#,
            #"^\s*github\s*:"#,
            #"^\s*from\s*:"#,
            #"^\s*exactVersion\s*:"#,
            #"^\s*majorVersion\s*:"#,
            #"^\s*minorVersion\s*:"#,
            #"^\s*branch\s*:"#,
            #"^\s*revision\s*:"#,
            #"^\s*carthage\s*:"#,
            #"^\s*framework\s*:"#,
            #"\.xcframework\b"#,
        ]
        for pattern in forbiddenProjectYmlPatterns {
            #expect(
                !Self.matchesMultilineRegex(pattern, in: projectYmlClean),
                "project.yml içinde harici bağımlılık kalıbı bulundu: \(pattern)"
            )
        }

        // 3c. Depoda Podfile, Cartfile, Package.resolved veya gömülü ikili SDK bulunmamalı.
        let forbiddenArtifacts = try Self.findForbiddenDependencyArtifacts(in: Self.repoRoot)
        #expect(
            forbiddenArtifacts.isEmpty,
            "Depoda üçüncü parti paket/çerçeve dosyaları bulundu: \(forbiddenArtifacts)"
        )

        // 3d. Tüm Swift hedeflerinde yalnızca birinci parti (VakitKit) ve Apple sistem çerçeveleri import edilebilir.
        let allowedVakitKitImports: Set<String> = [
            "CryptoKit",
            "Darwin",
            "Foundation",
            "os",
            "Security",
        ]
        let allowedAppleAppImports: Set<String> = allowedVakitKitImports.union([
            "ActivityKit",
            "AlarmKit",
            "AppIntents",
            "AVFoundation",
            "BackgroundTasks",
            "Charts",
            "Combine",
            "CoreImage",
            "CoreLocation",
            "VakitKit",
            "Network",
            "Observation",
            "Photos",
            "SwiftUI",
            "Synchronization",
            "UIKit",
            "UserNotifications",
            "WidgetKit",
        ])
        let allowedTestImports: Set<String> = allowedAppleAppImports.union([
            "Testing",
            "XCTest",
        ])

        let scanTargets: [(path: String, allowed: Set<String>)] = [
            ("Packages/VakitKit/Sources", allowedVakitKitImports),
            ("App", allowedAppleAppImports),
            ("Shared", allowedAppleAppImports),
            ("Widgets", allowedAppleAppImports),
            ("Packages/VakitKit/Tests", allowedTestImports),
            ("Tests", allowedTestImports.union(["Vakit"])),
            ("UITests", allowedTestImports),
        ]

        var unexpectedImports: [String] = []
        for target in scanTargets {
            let files = try Self.swiftFiles(in: Self.repoRoot.appendingPathComponent(target.path))
            #expect(!files.isEmpty)
            for fileURL in files {
                let relPath = Self.relativePath(of: fileURL)
                let stripped = Self.stripCommentsAndStringLiterals(try String(contentsOf: fileURL, encoding: .utf8))
                for (lineNo, module) in Self.extractImports(fromStripped: stripped) where !target.allowed.contains(module) {
                    // Spec 018 NFR-001: tek onaylı SDK, tek giriş noktası.
                    if module == "SessionReplay", relPath == "App/Sources/Services/SessionRecording.swift" { continue }
                    if module == "SessionReplay", relPath == "Tests/SessionRecordingTests.swift" { continue }
                    unexpectedImports.append("\(relPath):\(lineNo): import \(module)")
                }
            }
        }

        #expect(
            unexpectedImports.isEmpty,
            "Onaylı Apple çerçeveleri ve VakitKit dışında import bulundu: \(unexpectedImports)"
        )
    }

    // MARK: - 4. Tarayıcı öz-doğrulama testi

    @Test("Tarayıcı yorum ve düz metin sabitlerini yok sayar, gerçek kod ve string interpolasyonunu yakalar")
    func scannerIgnoresCommentsAndLiteralsButCatchesCode() {
        let sample = #"""
        // import FirebaseAnalytics ve URLSession.shared yorumda geçebilir
        /* Çok satırlı yorum:
           /* iç içe yorum: RemoteConfigClient */
           URLSession(configuration: .ephemeral)
        */
        import Foundation
        @preconcurrency import UserNotifications
        let plainLiteral = "URLSession.shared RemoteConfigClient"
        let rawLiteral = #"URLSession(configuration: .default)"#
        let multiLiteral = """
        RemoteConfigClient
        """
        let interpolated = "sızıntı: \(URLSession.shared)"
        """#

        let stripped = Self.stripCommentsAndStringLiterals(sample)
        let imports = Self.extractImports(fromStripped: stripped).map(\.module)
        #expect(imports == ["Foundation", "UserNotifications"])

        let tokens = Self.identifiers(in: stripped)
        #expect(!tokens.contains("FirebaseAnalytics"))
        #expect(!tokens.contains("RemoteConfigClient"))
        #expect(tokens.contains("URLSession"))
    }

    // MARK: - Yardımcılar

    private static func relativePath(of fileURL: URL) -> String {
        let rootPath = repoRoot.standardizedFileURL.path
        let fullPath = fileURL.standardizedFileURL.path
        if fullPath.hasPrefix(rootPath + "/") {
            return String(fullPath.dropFirst(rootPath.count + 1))
        }
        return fullPath
    }

    private static func swiftFiles(in directory: URL) throws -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        var result: [URL] = []
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            result.append(url)
        }
        return result.sorted { $0.path < $1.path }
    }

    private static func findForbiddenDependencyArtifacts(in root: URL) throws -> [String] {
        let forbiddenNames: Set<String> = [
            "Podfile",
            "Podfile.lock",
            "Cartfile",
            "Cartfile.resolved",
            "Package.resolved",
        ]
        let forbiddenExtensions: Set<String> = [
            "xcframework",
            "framework",
            "dylib",
            "a",
        ]
        let skippedDirs: Set<String> = [".git", ".build", ".swiftpm", "DerivedData", "build"]

        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: []
        ) else {
            return []
        }

        var matches: [String] = []
        for case let url as URL in enumerator {
            let name = url.lastPathComponent
            if skippedDirs.contains(name) {
                enumerator.skipDescendants()
                continue
            }
            if forbiddenNames.contains(name) || forbiddenExtensions.contains(url.pathExtension.lowercased()) {
                matches.append(relativePath(of: url))
                enumerator.skipDescendants()
            }
        }
        return matches.sorted()
    }

    /// `Remote/` altında tanımlanan tüm tip adlarını ve dış tiplere eklenen `extension` üyelerini çıkarır.
    private static func extractRemoteDeclaredSymbols(in remoteDir: URL) throws -> Set<String> {
        let files = try swiftFiles(in: remoteDir)
        var strippedByFile: [String] = []
        var declaredTypes: Set<String> = []

        let typeRegex = try NSRegularExpression(
            pattern: #"\b(?:struct|class|actor|enum|protocol|typealias)\s+([A-Za-z_][A-Za-z0-9_]*)\b"#
        )

        for fileURL in files {
            let stripped = stripCommentsAndStringLiterals(try String(contentsOf: fileURL, encoding: .utf8))
            strippedByFile.append(stripped)
            let range = NSRange(stripped.startIndex..<stripped.endIndex, in: stripped)
            for match in typeRegex.matches(in: stripped, range: range) {
                if let nameRange = Range(match.range(at: 1), in: stripped) {
                    declaredTypes.insert(String(stripped[nameRange]))
                }
            }
        }

        var symbols = declaredTypes
        let extHeaderRegex = try NSRegularExpression(
            pattern: #"^\s*(?:public\s+|package\s+|internal\s+)?extension\s+([A-Za-z_][A-Za-z0-9_.]*)"#
        )
        let memberRegex = try NSRegularExpression(
            pattern: #"\b(?:func|var|let)\s+([A-Za-z_][A-Za-z0-9_]*)\b"#
        )

        for stripped in strippedByFile {
            var trackingExternalExtension = false
            var braceDepth = 0

            for line in stripped.components(separatedBy: "\n") {
                if braceDepth == 0 {
                    trackingExternalExtension = false
                    let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
                    if let match = extHeaderRegex.firstMatch(in: line, range: nsRange),
                       let nameRange = Range(match.range(at: 1), in: line) {
                        let extendedType = String(line[nameRange]).components(separatedBy: ".").first ?? ""
                        if !declaredTypes.contains(extendedType) {
                            trackingExternalExtension = true
                        }
                    }
                }

                if trackingExternalExtension && braceDepth == 1 {
                    let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
                    for match in memberRegex.matches(in: line, range: nsRange) {
                        if let nameRange = Range(match.range(at: 1), in: line) {
                            symbols.insert(String(line[nameRange]))
                        }
                    }
                }

                for ch in line {
                    if ch == "{" {
                        braceDepth += 1
                    } else if ch == "}" {
                        braceDepth = max(0, braceDepth - 1)
                        if braceDepth == 0 {
                            trackingExternalExtension = false
                        }
                    }
                }
            }
        }

        return symbols
    }

    private static func extractImports(fromStripped stripped: String) -> [(line: Int, module: String)] {
        let regex = try! NSRegularExpression(
            pattern: #"^\s*(?:@[A-Za-z_][A-Za-z0-9_]*(?:\([^)]*\))?\s+)*import\s+(?:(?:struct|class|enum|protocol|typealias|func|var|let)\s+)?([A-Za-z_][A-Za-z0-9_]*)"#
        )
        var results: [(Int, String)] = []
        for (idx, line) in stripped.components(separatedBy: "\n").enumerated() {
            let range = NSRange(line.startIndex..<line.endIndex, in: line)
            if let match = regex.firstMatch(in: line, range: range),
               let modRange = Range(match.range(at: 1), in: line) {
                results.append((idx + 1, String(line[modRange])))
            }
        }
        return results
    }

    private static func identifiers(in text: String) -> [String] {
        var result: [String] = []
        var current = ""
        for ch in text {
            if ch.isASCII && (ch.isLetter || ch.isNumber || ch == "_") {
                if current.isEmpty && ch.isNumber {
                    continue
                }
                current.append(ch)
            } else if !current.isEmpty {
                result.append(current)
                current.removeAll(keepingCapacity: true)
            }
        }
        if !current.isEmpty {
            result.append(current)
        }
        return result
    }

    private static func matchesRegex(_ pattern: String, in text: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.firstMatch(in: text, range: range) != nil
    }

    private static func matchesMultilineRegex(_ pattern: String, in text: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else {
            return false
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.firstMatch(in: text, range: range) != nil
    }

    /// Yorumları ve string sabitlerinin düz metin kısımlarını boşlukla değiştirir (satır numaralarını ve `\(...)` interpolasyonlarını korur).
    private static func stripCommentsAndStringLiterals(_ source: String) -> String {
        enum Mode {
            case code(interpParenDepth: Int?)
            case lineComment
            case blockComment(depth: Int)
            case string(multiline: Bool, hashCount: Int)
        }

        let chars = Array(source)
        let count = chars.count
        var out: [Character] = []
        out.reserveCapacity(count)

        var stack: [Mode] = [.code(interpParenDepth: nil)]
        var i = 0

        func hasRepeated(_ ch: Character, times: Int, at index: Int) -> Bool {
            guard times >= 0, index + times <= count else { return false }
            for offset in 0..<times where chars[index + offset] != ch {
                return false
            }
            return true
        }

        while i < count {
            let c = chars[i]
            switch stack[stack.count - 1] {
            case .lineComment:
                if c == "\n" {
                    out.append("\n")
                    _ = stack.popLast()
                } else {
                    out.append(" ")
                }
                i += 1

            case .blockComment(let depth):
                if c == "/" && i + 1 < count && chars[i + 1] == "*" {
                    out.append(" ")
                    out.append(" ")
                    stack[stack.count - 1] = .blockComment(depth: depth + 1)
                    i += 2
                } else if c == "*" && i + 1 < count && chars[i + 1] == "/" {
                    out.append(" ")
                    out.append(" ")
                    if depth > 1 {
                        stack[stack.count - 1] = .blockComment(depth: depth - 1)
                    } else {
                        _ = stack.popLast()
                    }
                    i += 2
                } else {
                    out.append(c == "\n" ? "\n" : " ")
                    i += 1
                }

            case .string(let multiline, let hashCount):
                if multiline {
                    if hasRepeated("\"", times: 3, at: i) && hasRepeated("#", times: hashCount, at: i + 3) {
                        for _ in 0..<(3 + hashCount) { out.append(" ") }
                        _ = stack.popLast()
                        i += 3 + hashCount
                        continue
                    }
                } else {
                    if c == "\"" && hasRepeated("#", times: hashCount, at: i + 1) {
                        for _ in 0..<(1 + hashCount) { out.append(" ") }
                        _ = stack.popLast()
                        i += 1 + hashCount
                        continue
                    }
                }

                if c == "\\" && hasRepeated("#", times: hashCount, at: i + 1) {
                    let afterHashes = i + 1 + hashCount
                    if afterHashes < count && chars[afterHashes] == "(" {
                        for _ in 0..<(2 + hashCount) { out.append(" ") }
                        stack.append(.code(interpParenDepth: 1))
                        i = afterHashes + 1
                        continue
                    } else if afterHashes < count {
                        for _ in 0..<(1 + hashCount) { out.append(" ") }
                        out.append(chars[afterHashes] == "\n" ? "\n" : " ")
                        i = afterHashes + 1
                        continue
                    }
                }

                out.append(c == "\n" ? "\n" : " ")
                i += 1

            case .code(let interpDepth):
                if c == "/" && i + 1 < count && chars[i + 1] == "/" {
                    out.append(" ")
                    out.append(" ")
                    stack.append(.lineComment)
                    i += 2
                    continue
                }
                if c == "/" && i + 1 < count && chars[i + 1] == "*" {
                    out.append(" ")
                    out.append(" ")
                    stack.append(.blockComment(depth: 1))
                    i += 2
                    continue
                }

                // Ham (`#"..."#`) veya normal (`"..."` / `"""..."""`) string başlangıcı
                var hashCount = 0
                while i + hashCount < count && chars[i + hashCount] == "#" {
                    hashCount += 1
                }
                if i + hashCount < count && chars[i + hashCount] == "\"" {
                    let quoteStart = i + hashCount
                    let isMultiline = hasRepeated("\"", times: 3, at: quoteStart)
                    let delimLen = hashCount + (isMultiline ? 3 : 1)
                    for _ in 0..<delimLen { out.append(" ") }
                    stack.append(.string(multiline: isMultiline, hashCount: hashCount))
                    i += delimLen
                    continue
                }

                if let depth = interpDepth {
                    if c == "(" {
                        stack[stack.count - 1] = .code(interpParenDepth: depth + 1)
                        out.append(c)
                        i += 1
                        continue
                    } else if c == ")" {
                        if depth <= 1 {
                            _ = stack.popLast()
                            out.append(" ")
                        } else {
                            stack[stack.count - 1] = .code(interpParenDepth: depth - 1)
                            out.append(c)
                        }
                        i += 1
                        continue
                    }
                }

                out.append(c)
                i += 1
            }
        }

        return String(out)
    }
}
