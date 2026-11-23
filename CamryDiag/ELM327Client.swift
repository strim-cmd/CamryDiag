import Foundation
import Combine
import Network

enum ELMError: LocalizedError {
    case invalidAddress
    case notConnected
    case commandInProgress
    case connectionFailed(String)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .invalidAddress: return "Проверьте IP-адрес и порт адаптера."
        case .notConnected: return "Нет подключения к адаптеру."
        case .commandInProgress: return "Предыдущая команда ещё выполняется."
        case .connectionFailed(let message): return "Ошибка соединения: \(message)"
        case .emptyResponse: return "Адаптер не вернул ответ."
        }
    }
}

/// Минимальный TCP-клиент для Wi-Fi ELM327.
/// Команды выполняются последовательно: большинство адаптеров не рассчитано
/// на параллельные запросы.
final class ELM327Client: ObservableObject {
    @Published private(set) var isConnected = false
    @Published private(set) var status = "Не подключено"

    private let queue = DispatchQueue(label: "CamryDiag.ELM327")
    private var connection: NWConnection?
    private var receiveBuffer = ""
    private var pending: CheckedContinuation<String, Error>?
    private var connectContinuation: CheckedContinuation<Void, Error>?

    func connect(host: String, port: UInt16) async throws {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            throw ELMError.invalidAddress
        }

        await disconnect()

        try await withCheckedThrowingContinuation { continuation in
            let params = NWParameters.tcp
            let conn = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: params)
            self.connection = conn
            self.connectContinuation = continuation

            conn.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .ready:
                    DispatchQueue.main.async {
                        self.isConnected = true
                        self.status = "Соединение установлено"
                    }
                    let pending = self.connectContinuation
                    self.connectContinuation = nil
                    pending?.resume()
                case .failed(let error):
                    DispatchQueue.main.async {
                        self.isConnected = false
                        self.status = "Ошибка соединения"
                    }
                    let pending = self.connectContinuation
                    self.connectContinuation = nil
                    pending?.resume(throwing: ELMError.connectionFailed(error.localizedDescription))
                case .cancelled:
                    break
                default:
                    break
                }
            }
            conn.start(queue: self.queue)
            self.receiveNext()
        }
    }

    func disconnect() async {
        connection?.cancel()
        connection = nil
        receiveBuffer = ""
        isConnected = false
        status = "Не подключено"
    }

    func send(_ command: String) async throws -> String {
        guard isConnected, let connection else { throw ELMError.notConnected }

        return try await withCheckedThrowingContinuation { continuation in
            queue.async {
                guard self.pending == nil else {
                    continuation.resume(throwing: ELMError.commandInProgress)
                    return
                }
                self.pending = continuation
                let payload = (command + "\r").data(using: .ascii)!
                connection.send(content: payload, completion: .contentProcessed { error in
                    if let error {
                        self.finish(.failure(ELMError.connectionFailed(error.localizedDescription)))
                    }
                })
            }
        }
    }

    private func receiveNext() {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, let chunk = String(data: data, encoding: .ascii) {
                self.receiveBuffer += chunk
                if self.receiveBuffer.contains(">") {
                    let response = self.receiveBuffer
                    self.receiveBuffer = ""
                    self.finish(.success(response))
                }
            }
            if let error {
                self.finish(.failure(ELMError.connectionFailed(error.localizedDescription)))
                return
            }
            if isComplete {
                self.finish(.failure(ELMError.connectionFailed("Соединение закрыто адаптером.")))
                return
            }
            self.receiveNext()
        }
    }

    private func finish(_ result: Result<String, Error>) {
        queue.async {
            guard let continuation = self.pending else { return }
            self.pending = nil
            switch result {
            case .success(let response):
                continuation.resume(returning: response)
            case .failure(let error):
                continuation.resume(throwing: error)
            }
        }
    }

    func initialize() async throws -> [String] {
        let commands = ["ATZ", "ATE0", "ATL0", "ATS0", "ATH0", "ATSP0", "ATI", "ATDP"]
        var responses: [String] = []
        for command in commands {
            responses.append(try await send(command))
        }
        return responses
    }
}
