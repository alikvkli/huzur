import Foundation
import os

public enum PanelText {
    private static let current = OSAllocatedUnfairLock(initialState: RemoteCopy(bundle: nil))

    public static func update(_ copy: RemoteCopy) {
        current.withLock { $0 = copy }
    }

    public static func string(_ resource: LocalizedStringResource) -> String {
        let copy = current.withLock { $0 }
        return copy.string(resource.key, default: String(localized: resource))
    }

    public static func string(_ resource: LocalizedStringResource, arguments: [RemoteCopy.Argument]) -> String {
        let copy = current.withLock { $0 }
        return copy.string(resource.key, arguments: arguments, default: String(localized: resource))
    }
}
