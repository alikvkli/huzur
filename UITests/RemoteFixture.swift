import Foundation
import XCTest

extension XCUIApplication {
    func useRemoteFixture() throws {
        let directory = try XCTUnwrap(Bundle(for: HuzurUITests.self).resourceURL)
            .appendingPathComponent("RemoteBundles", isDirectory: true)
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        let bundles = try Dictionary(uniqueKeysWithValues: files.filter { $0.pathExtension == "json" }.map { file in
            let json = try JSONSerialization.jsonObject(with: Data(contentsOf: file))
            let data = try JSONSerialization.data(withJSONObject: json)
            return (file.deletingPathExtension().lastPathComponent, data)
        })
        let fixture = try JSONEncoder().encode(bundles)
        launchEnvironment["HUZUR_UI_TEST_REMOTE_FIXTURE"] = String(decoding: fixture, as: UTF8.self)
    }
}
