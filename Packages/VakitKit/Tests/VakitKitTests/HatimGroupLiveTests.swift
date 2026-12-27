import Foundation
import Network
import Synchronization
import Testing
import VakitKit

/// Sözleşme §11.10: gerçek bir yerel WebSocket sunucusuna karşı.
@Suite("Hatim grubu canlı bağlantısı", .serialized)
struct HatimGroupLiveTests {
    private final class Header: Sendable {
        private let stored = Mutex<String?>(nil)
        var value: String? { stored.withLock { $0 } }
        func set(_ value: String?) { stored.withLock { $0 = value } }
    }

    private final class Server: Sendable {
        let listener: NWListener
        let connection = Mutex<NWConnection?>(nil)
        let authorization = Header()
        let closed = Mutex(false)

        init(greeting: [String]) async throws {
            let options = NWProtocolWebSocket.Options()
            options.autoReplyPing = true
            // İşleyici yığına eklenmeden önce kurulmalı; seçenekler o anda kopyalanır.
            let received = authorization
            options.setClientRequestHandler(.global()) { _, headers in
                received.set(headers.first { $0.name.lowercased() == "authorization" }?.value)
                return .init(status: .accept, subprotocol: nil)
            }
            let parameters = NWParameters.tcp
            parameters.defaultProtocolStack.applicationProtocols.insert(options, at: 0)
            listener = try NWListener(using: parameters, on: .any)
            listener.newConnectionHandler = { [weak self] connection in
                guard let self else { return }
                self.connection.withLock { $0 = connection }
                connection.stateUpdateHandler = { state in
                    if case .ready = state { greeting.forEach { self.send($0) } }
                }
                connection.start(queue: .global())
                self.receive(connection)
            }
            await withCheckedContinuation { ready in
                listener.stateUpdateHandler = { if case .ready = $0 { ready.resume() } }
                listener.start(queue: .global())
            }
        }

        private func receive(_ connection: NWConnection) {
            connection.receiveMessage { [weak self] _, context, _, error in
                let metadata = context?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata
                if error != nil || metadata == nil || metadata?.opcode == .close {
                    self?.closed.withLock { $0 = true }
                } else {
                    self?.receive(connection)
                }
            }
        }

        var url: URL { URL(string: "http://localhost:\(listener.port!.rawValue)")! }

        func send(_ text: String) {
            let context = NWConnection.ContentContext(identifier: "text", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)])
            connection.withLock { $0 }?.send(content: Data(text.utf8), contentContext: context, completion: .idempotent)
        }

        func stop() {
            connection.withLock { $0 }?.cancel()
            listener.cancel()
        }
    }

    private let credential = HatimGroupCredential(id: "grup-1", memberKey: "anahtar")

    @Test("Sürümler sırayla gelir, anahtar başlıkta gider, bağlantı kopunca akış biter", .timeLimit(.minutes(1)))
    func deliversVersionsUntilClosed() async throws {
        let server = try await Server(greeting: [#"{"version":41}"#])
        var changes = HatimGroupClient(apiBaseURL: server.url).changes(credential).makeAsyncIterator()
        #expect(await changes.next() == 41)
        #expect(server.authorization.value == "Bearer anahtar")
        server.send(#"{"version":42,"yeni":true}"#)
        #expect(await changes.next() == 42)
        server.stop()
        #expect(await changes.next() == nil)
    }

    @Test("Beklenmeyen ileti akışı bitirir", .timeLimit(.minutes(1)))
    func endsOnUnexpectedMessage() async throws {
        let server = try await Server(greeting: ["merhaba"])
        defer { server.stop() }
        var changes = HatimGroupClient(apiBaseURL: server.url).changes(credential).makeAsyncIterator()
        #expect(await changes.next() == nil)
    }

    @Test("Ekran kapanınca bağlantı da kapanır", .timeLimit(.minutes(1)))
    func cancellingClosesSocket() async throws {
        let server = try await Server(greeting: [#"{"version":1}"#])
        defer { server.stop() }
        let (opened, open) = AsyncStream<Void>.makeStream()
        let screen = Task {
            for await _ in HatimGroupClient(apiBaseURL: server.url).changes(credential) { open.yield() }
        }
        var iterator = opened.makeAsyncIterator()
        _ = await iterator.next()
        screen.cancel()
        while !server.closed.withLock({ $0 }) { try await Task.sleep(for: .milliseconds(20)) }
        await screen.value
    }

    @Test("Sunucu yoksa akış hemen biter", .timeLimit(.minutes(1)))
    func endsWhenUnreachable() async {
        var changes = HatimGroupClient(apiBaseURL: URL(string: "http://localhost:9")!).changes(credential).makeAsyncIterator()
        #expect(await changes.next() == nil)
    }
}
