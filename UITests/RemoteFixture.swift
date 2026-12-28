import Foundation
import XCTest

extension XCUIApplication {
    func useRemoteFixture(flags: [String: Bool] = [:], replacing replacements: [String: Any] = [:]) throws {
        let directory = try XCTUnwrap(Bundle(for: VakitUITests.self).resourceURL)
            .appendingPathComponent("RemoteBundles", isDirectory: true)
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        let bundles = try Dictionary(uniqueKeysWithValues: files.filter { $0.pathExtension == "json" }.map { file in
            let name = file.deletingPathExtension().lastPathComponent
            var json = try JSONSerialization.jsonObject(with: Data(contentsOf: file))
            if name == "config", !flags.isEmpty {
                var config = try XCTUnwrap(json as? [String: Any])
                let existingFlags = try XCTUnwrap(config["flags"] as? [String: Bool])
                config["flags"] = existingFlags.merging(flags) { _, override in override }
                json = config
            }
            if let replacement = replacements[name] { json = replacement }
            let data = try JSONSerialization.data(withJSONObject: json)
            return (name, data)
        })
        let fixture = try JSONEncoder().encode(bundles)
        launchEnvironment["VAKIT_UI_TEST_REMOTE_FIXTURE"] = String(decoding: fixture, as: UTF8.self)
    }
}

extension XCUIApplication {
    /// İbadet sekmesindeki bölümün başlığından kendi ekranını açar.
    @MainActor
    func openWorship(_ section: String) {
        let tab = tabBars.buttons["İbadet"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        let header = buttons["worship.\(section)"]
        XCTAssertTrue(header.waitForExistence(timeout: 10))
        header.tap()
    }
}
