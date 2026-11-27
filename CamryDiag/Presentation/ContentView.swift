import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: DiagnosticsViewModel
    @State private var host = ""
    @State private var port = ""
    @State private var freezeFrameFrame = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    vehicleCard
                    connectionCard
                    pidSupportCard
                    liveCard
                    diagnosticsCard
                    freezeFrameCard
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
                Label(viewModel.isConnected ? "Подключено" : "Нет соединения",
                      systemImage: viewModel.isConnected ? "wifi" : "wifi.slash")
                Spacer()
                Circle().fill(viewModel.isConnected ? .green : .gray).frame(width: 9, height: 9)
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
            Button(viewModel.busy ? "Подождите…" : (viewModel.isConnected ? "Отключить" : "Подключить")) {
                guard !viewModel.busy else { return }
                Task { await viewModel.toggleConnection(host: host, port: port) }
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.busy)
            Text(viewModel.statusText).font(.caption).foregroundStyle(.secondary)
            Text("Инициализация: \(viewModel.initializationStatus)")
                .font(.caption).foregroundStyle(.secondary)
            Text("Адаптер по его ответу: \(viewModel.adapterIdentification)")
                .font(.caption).foregroundStyle(.secondary)
            Text("Протокол до запроса: \(viewModel.protocolBefore)")
                .font(.caption).foregroundStyle(.secondary)
            Text("Протокол после запроса: \(viewModel.protocolAfter)")
                .font(.caption).foregroundStyle(.secondary)
            Text("Ошибка инициализации: \(viewModel.initializationError)")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var liveCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Параметры двигателя").font(.headline)
                Spacer()
                Button("Обновить") {
                    guard !viewModel.busy else { return }
                    Task { await viewModel.refreshLiveData() }
                }
                    .disabled(!viewModel.isConnected || viewModel.busy)
            }
            if viewModel.parameterReadings.isEmpty {
                HStack(spacing: 10) {
                    metric("Обороты", viewModel.rpm, "об/мин", "—")
                    metric("ОЖ", viewModel.coolant, "°C", "—")
                    metric("Скорость", viewModel.speed, "км/ч", "—")
                }
            } else {
                HStack(spacing: 10) {
                    ForEach(OBDParameterID.allCases, id: \.self) { id in
                        if let reading = viewModel.parameterReadings[id] {
                            metric(
                                reading.metadata.presentation.displayName,
                                viewModel.displayValue(for: reading),
                                reading.metadata.standard.unit ?? "—",
                                viewModel.availabilityText(for: reading)
                            )
                        }
                    }
                }
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private func metric(
        _ title: String,
        _ value: String,
        _ unit: String,
        _ availability: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.bold()).minimumScaleFactor(0.6).lineLimit(1)
            Text(unit).font(.caption2).foregroundStyle(.secondary)
            Text(availability).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var diagnosticsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Коды неисправностей").font(.headline)
            Button("Считать коды") {
                guard !viewModel.busy else { return }
                Task { await viewModel.readCodes() }
            }
            .buttonStyle(.bordered)
            .disabled(!viewModel.isConnected || viewModel.busy)

            ForEach(DTCCategory.allCases, id: \.self) { category in
                VStack(alignment: .leading, spacing: 4) {
                    Text(category.displayName).font(.subheadline.bold())
                    Text(viewModel.dtcStatusText(for: category))
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(viewModel.dtcCodes(for: category)) { code in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(code.code).font(.system(.body, design: .monospaced))
                            Text(viewModel.dtcSourceText(for: code))
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text("Очистка ошибок будет добавлена после проверки чтения и сохранения данных.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var pidSupportCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Поддерживаемые PID").font(.headline)
            Button("Определить PID") {
                guard !viewModel.busy else { return }
                Task { await viewModel.refreshPIDSupport() }
            }
            .buttonStyle(.bordered)
            .disabled(!viewModel.isConnected || viewModel.busy)
            Text("Поиск: \(viewModel.pidSupportStatus)")
                .font(.caption).foregroundStyle(.secondary)
            Text("PID: \(viewModel.pidSupportedPIDs)")
                .font(.caption).foregroundStyle(.secondary)
            Text("Ошибка поиска PID: \(viewModel.pidDiscoveryError)")
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var freezeFrameCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Freeze frame").font(.headline)
            Stepper("Кадр \(freezeFrameFrame)", value: $freezeFrameFrame, in: 0...255)
            Button("Считать freeze frame") {
                guard !viewModel.busy else { return }
                Task { await viewModel.readFreezeFrame(frame: UInt8(freezeFrameFrame)) }
            }
            .buttonStyle(.bordered)
            .disabled(!viewModel.isConnected || viewModel.busy)
            Text(viewModel.freezeFrameStatusText())
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                ForEach(viewModel.freezeFrameParameters(), id: \.id) { parameter in
                    metric(
                        parameter.displayName,
                        viewModel.freezeFrameValueText(for: parameter),
                        parameter.unit ?? "—",
                        viewModel.freezeFrameAvailabilityText(for: parameter)
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Журнал").font(.headline)
            Text(viewModel.log).font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }
}
