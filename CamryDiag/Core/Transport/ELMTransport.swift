import Foundation
import Network

enum TransportFailure: LocalizedError, Sendable {
    case invalidAddress
    case notReady
    case sendFailed(String)
    case receiveFailed(String)
    case closed

    var errorDescription: String? {
        switch self {
        case .invalidAddress: return "Проверьте IP-адрес и порт адаптера."
        case .notReady: return "Транспорт не готов к отправке."
        case .sendFailed(let message): return "Ошибка отправки: \(message)"
        case .receiveFailed(let message): return "Ошибка получения: \(message)"
        case .closed: return "Соединение закрыто транспортом."
        }
    }
}

enum ELMTransportEvent: Sendable {
    case ready
    case waiting(String)
    case failed(TransportFailure)
    case cancelled
}

enum ELMReceiveEvent: Sendable {
    case data(Data)
    case closed(Data?)
    case failed(TransportFailure)
}

enum ELMEndpointValidator {
    static func isAllowed(host: String) -> Bool {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        let lower = trimmed.lowercased()
        if lower == "localhost" || lower.hasSuffix(".local") || lower.hasSuffix(".local.") {
            return true
        }
        return isAllowedIPv4(lower) || isAllowedIPv6(lower)
    }

    private static func isAllowedIPv4(_ value: String) -> Bool {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return false }

        var octets: [UInt8] = []
        for part in parts {
            let token = String(part)
            guard let octet = UInt8(token), String(octet) == token else { return false }
            octets.append(octet)
        }

        if octets[0] == 10 || octets[0] == 127 { return true }
        if octets[0] == 169 && octets[1] == 254 { return true }
        if octets[0] == 192 && octets[1] == 168 { return true }
        if octets[0] == 172 && (16...31).contains(octets[1]) { return true }
        return false
    }

    private static func isAllowedIPv6(_ value: String) -> Bool {
        if value == "::1" { return true }

        let address = value
            .split(separator: "%", maxSplits: 1, omittingEmptySubsequences: false)
            .first
            .map(String.init) ?? value

        if address.hasPrefix("fc") || address.hasPrefix("fd") { return true }
        guard address.hasPrefix("fe8") || address.hasPrefix("fe9")
                || address.hasPrefix("fea") || address.hasPrefix("feb") else { return false }

        guard let hextet = UInt16(String(address.prefix(4)), radix: 16) else { return false }
        return (0xFE80...0xFEBF).contains(hextet)
    }
}

protocol ELMTransport: AnyObject, Sendable {
    func connect(
        host: String,
        port: UInt16,
        queue: DispatchQueue,
        onEvent: @escaping @Sendable (ELMTransportEvent) -> Void
    )
    func send(
        _ data: Data,
        queue: DispatchQueue,
        completion: @escaping @Sendable (Result<Void, TransportFailure>) -> Void
    )
    func receive(
        maximumLength: Int,
        queue: DispatchQueue,
        completion: @escaping @Sendable (ELMReceiveEvent) -> Void
    )
    func cancel()
}

final class NWELMTransport: ELMTransport, @unchecked Sendable {
    private var connection: NWConnection?

    func connect(
        host: String,
        port: UInt16,
        queue: DispatchQueue,
        onEvent: @escaping @Sendable (ELMTransportEvent) -> Void
    ) {

        guard ELMEndpointValidator.isAllowed(host: host),
              let nwPort = NWEndpoint.Port(rawValue: port) else {
            queue.async { onEvent(.failed(.invalidAddress)) }
            return
        }

        let conn = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .tcp)
        connection = conn
        conn.stateUpdateHandler = { state in
            queue.async { onEvent(Self.event(from: state)) }
        }
        conn.start(queue: queue)
    }

    func send(
        _ data: Data,
        queue: DispatchQueue,
        completion: @escaping @Sendable (Result<Void, TransportFailure>) -> Void
    ) {
        guard let connection else {
            queue.async { completion(.failure(.notReady)) }
            return
        }

        connection.send(content: data, completion: .contentProcessed { error in
            if let error {
                queue.async { completion(.failure(.sendFailed(error.localizedDescription))) }
            } else {
                queue.async { completion(.success(())) }
            }
        })
    }

    func receive(
        maximumLength: Int,
        queue: DispatchQueue,
        completion: @escaping @Sendable (ELMReceiveEvent) -> Void
    ) {
        guard let connection else {
            queue.async { completion(.failed(.notReady)) }
            return
        }

        connection.receive(minimumIncompleteLength: 1, maximumLength: maximumLength) { data, _, isComplete, error in
            queue.async {
                if let error {
                    completion(.failed(.receiveFailed(error.localizedDescription)))
                    return
                }
                if isComplete {
                    completion(.closed(data))
                    return
                }
                if let data {
                    completion(.data(data))
                }
            }
        }
    }

    func cancel() {
        connection?.cancel()
        connection = nil
    }

    private static func event(from state: NWConnection.State) -> ELMTransportEvent {
        switch state {
        case .ready:
            return .ready
        case .waiting(let error):
            return .waiting(error.localizedDescription)
        case .failed(let error):
            return .failed(.receiveFailed(error.localizedDescription))
        case .cancelled:
            return .cancelled
        default:
            return .waiting("Состояние соединения изменилось")
        }
    }
}
