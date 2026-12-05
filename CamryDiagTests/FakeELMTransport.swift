import Foundation
@testable import CamryDiag

final class FakeELMTransport: ELMTransport, @unchecked Sendable {
    typealias SendCompletion = @Sendable (Result<Void, TransportFailure>) -> Void

    private let lock = NSLock()
    private let automaticallyReady: Bool
    private var eventHandler: (@Sendable (ELMTransportEvent) -> Void)?
    private var eventQueue: DispatchQueue?
    private var receiveCompletion: (@Sendable (ELMReceiveEvent) -> Void)?
    private var receiveQueue: DispatchQueue?
    private var receiveCompletionsByConnection: [Int: (@Sendable (ELMReceiveEvent) -> Void)] = [:]
    private var receiveQueuesByConnection: [Int: DispatchQueue] = [:]
    private var pendingReceiveEvents: [ELMReceiveEvent] = []
    private var sendCompletions: [SendCompletion] = []
    private var sendQueues: [DispatchQueue] = []
    private var observedSentData: [Data] = []
    private var observedCancelCount = 0
    private var observedConnectCount = 0

    init(automaticallyReady: Bool = true) {
        self.automaticallyReady = automaticallyReady
    }

    var cancelCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return observedCancelCount
    }

    var connectCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return observedConnectCount
    }

    func connect(
        host: String,
        port: UInt16,
        queue: DispatchQueue,
        onEvent: @escaping @Sendable (ELMTransportEvent) -> Void
    ) {
        lock.lock()
        observedConnectCount += 1
        eventHandler = onEvent
        eventQueue = queue
        let shouldEmitReady = automaticallyReady
        lock.unlock()
        if shouldEmitReady {
            queue.async { onEvent(.ready) }
        }
    }

    func send(
        _ data: Data,
        queue: DispatchQueue,
        completion: @escaping @Sendable (Result<Void, TransportFailure>) -> Void
    ) {
        lock.lock()
        observedSentData.append(data)
        sendCompletions.append(completion)
        sendQueues.append(queue)
        lock.unlock()
    }

    func receive(
        maximumLength: Int,
        queue: DispatchQueue,
        completion: @escaping @Sendable (ELMReceiveEvent) -> Void
    ) {
        lock.lock()
        receiveCompletion = completion
        receiveQueue = queue
        let connectionIndex = observedConnectCount
        receiveCompletionsByConnection[connectionIndex] = completion
        receiveQueuesByConnection[connectionIndex] = queue
        let queuedEvent = pendingReceiveEvents.isEmpty ? nil : pendingReceiveEvents.removeFirst()
        lock.unlock()
        if let queuedEvent {
            queue.async { completion(queuedEvent) }
        }
    }

    func cancel() {
        lock.lock()
        observedCancelCount += 1
        lock.unlock()
    }

    func sentCommands() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return observedSentData.map(Self.command(from:))
    }

    func completeNextSend(_ result: Result<Void, TransportFailure> = .success(())) {
        lock.lock()
        guard !sendCompletions.isEmpty, !sendQueues.isEmpty else {
            lock.unlock()
            return
        }
        let completion = sendCompletions.removeFirst()
        let queue = sendQueues.removeFirst()
        lock.unlock()
        queue.async { completion(result) }
    }

    func emitTransportEvent(_ event: ELMTransportEvent) {
        lock.lock()
        guard let handler = eventHandler, let queue = eventQueue else {
            lock.unlock()
            return
        }
        lock.unlock()
        queue.async { handler(event) }
    }

    func emitReceive(_ event: ELMReceiveEvent) {
        lock.lock()
        guard let completion = receiveCompletion, let queue = receiveQueue else {
            pendingReceiveEvents.append(event)
            lock.unlock()
            return
        }
        receiveCompletion = nil
        receiveQueue = nil
        lock.unlock()
        queue.async { completion(event) }
    }

    func emitReceive(_ event: ELMReceiveEvent, fromConnection connectionIndex: Int) {
        lock.lock()
        guard let completion = receiveCompletionsByConnection[connectionIndex],
              let queue = receiveQueuesByConnection[connectionIndex] else {
            lock.unlock()
            return
        }
        lock.unlock()
        queue.async { completion(event) }
    }

    func discardPendingSendCompletions() {
        lock.lock()
        sendCompletions.removeAll()
        sendQueues.removeAll()
        lock.unlock()
    }

    private static func command(from data: Data) -> String {
        let payload = data.last == 0x0D ? data.dropLast() : data[...]
        return String(decoding: payload, as: UTF8.self)
    }
}

final class ScriptedELMTransport: ELMTransport, @unchecked Sendable {
    typealias ScriptStep = (command: String, responses: [String])

    private let lock = NSLock()
    private var remaining: [ScriptStep]
    private var receiveCompletion: (@Sendable (ELMReceiveEvent) -> Void)?
    private var observedSentCommands: [String] = []

    init(script: [ScriptStep]) {
        remaining = script
    }

    func connect(
        host: String,
        port: UInt16,
        queue: DispatchQueue,
        onEvent: @escaping @Sendable (ELMTransportEvent) -> Void
    ) {
        queue.async { onEvent(.ready) }
    }

    func send(
        _ data: Data,
        queue: DispatchQueue,
        completion: @escaping @Sendable (Result<Void, TransportFailure>) -> Void
    ) {
        let command = Self.command(from: data)
        lock.lock()
        observedSentCommands.append(command)
        let index = remaining.firstIndex { $0.command == command }
        let responses = index.map { remaining.remove(at: $0).responses } ?? []
        lock.unlock()

        queue.async {
            completion(.success(()))
            for response in responses {
                self.emitReceive(Data("\(response)>".utf8), queue: queue)
            }
        }
    }

    func receive(
        maximumLength: Int,
        queue: DispatchQueue,
        completion: @escaping @Sendable (ELMReceiveEvent) -> Void
    ) {
        lock.lock()
        receiveCompletion = completion
        lock.unlock()
    }

    func cancel() {}

    func sentCommands() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return observedSentCommands
    }

    private func emitReceive(_ data: Data, queue: DispatchQueue) {
        lock.lock()
        let completion = receiveCompletion
        receiveCompletion = nil
        lock.unlock()
        guard let completion else { return }
        queue.async { completion(.data(data)) }
    }

    private static func command(from data: Data) -> String {
        let payload = data.last == 0x0D ? data.dropLast() : data[...]
        return String(decoding: payload, as: UTF8.self)
    }
}
