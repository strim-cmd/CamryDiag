import Foundation
@testable import CamryDiag

final class FakeELMTransport: ELMTransport, @unchecked Sendable {
    typealias SendCompletion = @Sendable (Result<Void, TransportFailure>) -> Void

    private let lock = NSLock()
    private let automaticallyReady: Bool
    private var eventHandler: (@Sendable (ELMTransportEvent) -> Void)?
    private var receiveCompletion: (@Sendable (ELMReceiveEvent) -> Void)?
    private var receiveQueue: DispatchQueue?
    private var pendingReceiveEvents: [ELMReceiveEvent] = []
    private var sendCompletions: [SendCompletion] = []
    private var sendQueues: [DispatchQueue] = []
    private var observedSentData: [Data] = []
    private var observedCancelCount = 0

    init(automaticallyReady: Bool = true) {
        self.automaticallyReady = automaticallyReady
    }

    var cancelCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return observedCancelCount
    }

    func connect(
        host: String,
        port: UInt16,
        queue: DispatchQueue,
        onEvent: @escaping @Sendable (ELMTransportEvent) -> Void
    ) {
        lock.lock()
        eventHandler = onEvent
        lock.unlock()
        if automaticallyReady {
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

    private static func command(from data: Data) -> String {
        let payload = data.last == 0x0D ? data.dropLast() : data[...]
        return String(decoding: payload, as: UTF8.self)
    }
}
