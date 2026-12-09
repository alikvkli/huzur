import Foundation
import PackagePlugin

@main
struct EmbedDefaultBundles: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target: Target) throws -> [Command] {
        let root = context.package.directoryURL.deletingLastPathComponent().deletingLastPathComponent()
        let seed = root.appending(path: "docs/platform/seed")
        let script = root.appending(path: "scripts/fetch-default-bundles.sh")
        let output = context.pluginWorkDirectoryURL.appending(path: "EmbeddedSeed.swift")
        let inputs = ["config", "content", "ramadan", "copy", "cities", "dhikr", "calc"]
            .map { seed.appending(path: "\($0).json") }
        return [.buildCommand(
            displayName: "Embed platform seed bundles",
            executable: URL(fileURLWithPath: "/bin/sh"),
            arguments: [script.path, output.path] + inputs.map(\.path),
            inputFiles: [script] + inputs,
            outputFiles: [output]
        )]
    }
}
