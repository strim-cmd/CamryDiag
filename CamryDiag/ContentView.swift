import SwiftUI

struct ContentView: View {
    @StateObject private var elm = ELM327Client()
    @State private var host = "192.168.0.10"
    @State private var port = "35000"
    @State private var rpm = "—"
    @State private var coolant = "—"
    @State private var speed = "—"
    @State private var dtcs: [String] = []
    @State private var log = "Готово к подключению."
    @State private var busy = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    vehicleCard
                    connectionCard
                    liveCard
                    diagnosticsCard
                    logCard
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("CamryDiag")
        }
    }

    private var vehicleCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("TOYOTA CAMRY").font(.headline)
            Text("2013 • 2.0 • OBD-II").font(.subheadline).foregroundStyle(.secondary)
            Text("Персональный диагностический сканер")
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(elm.isConnected ? "Подключено" : "Нет соединения",
                      systemImage: elm.isConnected ? "wifi" : "wifi.slash")
                Spacer()
                Circle().fill(elm.isConnected ? .green : .gray).frame(width: 9, height: 9)
            }
            HStack {
                TextField("IP адаптера", text: $host)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.numbersAndPunctuation)
                    .textFieldStyle(.roundedBorder)
                TextField("Порт", text: $port)
                    .keyboardType(.numberPad)
                    .frame(width: 85)
                    .textFieldStyle(.roundedBorder)
            }
            Button(busy ? "Подождите…" : (elm.isConnected ? "Отключить" : "Подключить")) {
                Task { await toggleConnection() }
            }
            .buttonStyle(.borderedProminent)
            .disabled(busy)
            Text(elm.status).font(.caption).foregroundStyle(.secondary)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var liveCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Параметры двигателя").font(.headline)
                Spacer()
                Button("Обновить") { Task { await refreshLiveData() } }
                    .disabled(!elm.isConnected || busy)
            }
            HStack(spacing: 10) {
                metric("Обороты", rpm, "об/мин")
                metric("ОЖ", coolant, "°C")
                metric("Скорость", speed, "км/ч")
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private func metric(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.bold()).minimumScaleFactor(0.6).lineLimit(1)
            Text(unit).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var diagnosticsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ошибки двигателя").font(.headline)
            Button("Считать коды неисправностей") {
                Task { await readCodes() }
            }
            .buttonStyle(.bordered)
            .disabled(!elm.isConnected || busy)

            if dtcs.isEmpty {
                Text("Коды ещё не считаны или ошибок не обнаружено.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(dtcs, id: \.self) { code in
                    Text(code).font(.system(.body, design: .monospaced))
                }
            }
            Text("Очистка ошибок будет добавлена после проверки чтения и сохранения данных.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Журнал").font(.headline)
            Text(log).font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    @MainActor
    private func toggleConnection() async {
        busy = true
        defer { busy = false }
        do {
            if elm.isConnected {
                await elm.disconnect()
                log = "Соединение закрыто."
            } else {
                guard let p = UInt16(port) else { throw ELMError.invalidAddress }
                try await elm.connect(host: host, port: p)
                let responses = try await elm.initialize()
                log = responses.joined(separator: "\n")
            }
        } catch {
            log = error.localizedDescription
        }
    }

    @MainActor
    private func refreshLiveData() async {
        busy = true
        defer { busy = false }
        do {
            let r = try await elm.send("010C")
            rpm = OBDParser.parseRPM(r).map { String(Int($0)) } ?? "Н/Д"
            let c = try await elm.send("0105")
            coolant = OBDParser.parseCoolant(c).map(String.init) ?? "Н/Д"
            let s = try await elm.send("010D")
            speed = OBDParser.parseSpeed(s).map(String.init) ?? "Н/Д"
            log = "Данные обновлены.\n010C: \(r)\n0105: \(c)\n010D: \(s)"
        } catch {
            log = error.localizedDescription
        }
    }

    @MainActor
    private func readCodes() async {
        busy = true
        defer { busy = false }
        do {
            let response = try await elm.send("03")
            dtcs = OBDParser.parseDTCs(response)
            log = "Ответ ECU на запрос 03:\n\(response)"
        } catch {
            log = error.localizedDescription
        }
    }
}
