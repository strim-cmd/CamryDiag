import Foundation
import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: DiagnosticsViewModel
    @ObservedObject var logViewModel: DiagnosticLogViewModel
    @ObservedObject var profileViewModel: VehicleProfileViewModel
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
                    reportCard
                    logCard
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("CamryDiag")
            .onAppear { profileViewModel.loadIfNeeded() }
            .sheet(isPresented: $profileViewModel.isEditorPresented) {
                VehicleProfileEditorView(profileViewModel: profileViewModel)
            }
            .alert(
                "Удалить автомобиль?",
                isPresented: $profileViewModel.isDeleteConfirmationPresented
            ) {
                Button("Отмена", role: .cancel) {
                    profileViewModel.cancelDeleteProfile()
                }
                Button("Удалить", role: .destructive) {
                    profileViewModel.confirmDeleteProfile()
                }
            } message: {
                Text("Профиль автомобиля будет удалён без возможности восстановления.")
            }
        }
    }

    private var vehicleCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            switch profileViewModel.state {
            case .loading:
                Text("Профиль автомобиля").font(.headline)
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Загрузка профиля…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            case .empty:
                Text("Добавьте автомобиль").font(.headline)
                Text("Профиль автомобиля ещё не настроен.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Добавить автомобиль") {
                    profileViewModel.presentCreateEditor()
                }
                .buttonStyle(.borderedProminent)
            case .loaded(let profile):
                Text(profile.displayName).font(.headline)
                Text("\(profile.modelYear) • \(String(format: "%.1f", profile.displacementLiters)) л • \(profile.engineCode)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Button("Редактировать") {
                        profileViewModel.presentEditEditor()
                    }
                    .buttonStyle(.bordered)
                    Button(
                        profileViewModel.isDeleting ? "Удаление…" : "Удалить автомобиль",
                        role: .destructive
                    ) {
                        profileViewModel.requestDeleteProfile()
                    }
                    .buttonStyle(.bordered)
                }
                .disabled(profileViewModel.isDeleting)
                if let deleteError = profileViewModel.deleteError {
                    Label(deleteError, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            case .failed(let message):
                Text("Не удалось загрузить профиль").font(.headline)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Повторить") {
                    profileViewModel.reload()
                }
                .buttonStyle(.bordered)
            }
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
                    metric("Обороты", viewModel.rpm, displayUnit(for: viewModel.rpm, fallback: "об/мин"), "—")
                    metric("ОЖ", viewModel.coolant, displayUnit(for: viewModel.coolant, fallback: "°C"), "—")
                    metric("Скорость", viewModel.speed, displayUnit(for: viewModel.speed, fallback: "км/ч"), "—")
                }
            } else {
                HStack(spacing: 10) {
                    ForEach(OBDParameterID.allCases, id: \.self) { id in
                        if let reading = viewModel.parameterReadings[id] {
                            metric(
                                reading.metadata.presentation.displayName,
                                viewModel.displayValue(for: reading),
                                DiagnosticReportFormatter.liveUnitText(for: reading),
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

    private func displayUnit(for value: String, fallback: String) -> String {
        switch value {
        case "—", "Н/Д", "Ошибка": return ""
        default: return fallback
        }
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
                        parameter.numericValue == nil ? "—" : (parameter.unit ?? "—"),
                        viewModel.freezeFrameAvailabilityText(for: parameter)
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var reportCard: some View {
        let report = viewModel.diagnosticReport
        return VStack(alignment: .leading, spacing: 12) {
            Text("Структурированный отчёт").font(.headline)

            reportGroup("Сессия", rows: [
                (label: "Начало", value: reportDateText(report.session.startedAt)),
                (label: "Сформирован", value: reportDateText(report.session.generatedAt)),
                (label: "Соединение", value: report.session.connection.status),
                (label: "Адаптер", value: report.session.adapterIdentification ?? "—"),
                (label: "Протокол до", value: report.session.protocolBefore ?? "—"),
                (label: "Протокол после", value: report.session.protocolAfter ?? "—")
            ])

            reportStatusRow("Инициализация ELM327", report.initialization.status)
            reportGroup("Данные инициализации", rows: [
                (label: "ATI", value: report.initialization.adapterIdentification ?? "—"),
                (label: "ATDP до", value: report.initialization.protocolBefore ?? "—"),
                (label: "ATDP после", value: report.initialization.protocolAfter ?? "—"),
                (label: "ECU", value: DiagnosticReportFormatter.ecuCommunicationText(report.initialization.ecuCommunication)),
                (label: "ECU raw", value: report.initialization.ecuRawResponse ?? "—"),
                (label: "Начало", value: reportDateText(report.initialization.startedAt)),
                (label: "Конец", value: reportDateText(report.initialization.finishedAt))
            ])
            ForEach(report.initialization.commands) { command in
                reportStatusRow(command.command, command.outcome.reportStatus)
            }
            ForEach(Array(report.initialization.transcript.enumerated()), id: \.offset) { _, entry in
                Text("\(entry.command): \(entry.rawResponses.joined(separator: " | "))")
                    .font(.caption2).foregroundStyle(.secondary)
            }

            reportStatusRow("Обнаружение PID", report.pidDiscovery.status)
            reportGroup("Поддержка PID", rows: [
                (label: "Поддерживаемые", value: DiagnosticReportFormatter.pidListText(report.pidDiscovery.supportedPIDs)),
                (label: "Обнаружено", value: reportDateText(report.pidDiscovery.discoveredAt)),
                (label: "Неподтверждённые диапазоны", value: DiagnosticReportFormatter.listText(report.pidDiscovery.unconfirmedRanges)),
                (label: "Кэш", value: report.pidDiscovery.cache.hasCachedReport ? "есть (\(report.pidDiscovery.cache.supportedPIDCount ?? 0))" : "нет")
            ])
            if report.pidDiscovery.processedRanges.isEmpty {
                Text("Обработанные диапазоны PID: —")
                    .font(.caption2).foregroundStyle(.secondary)
            } else {
                ForEach(report.pidDiscovery.processedRanges, id: \.command) { range in
                    Text("\(range.command): \(range.firstPID)-\(range.lastPID) • \(DiagnosticReportFormatter.pidRangeStatusText(range.status))")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }

            reportStatusRow("Live Data", report.liveData.status)
            ForEach(report.liveData.parameters) { parameter in
                reportParameterRow(
                    title: parameter.name,
                    detail: "\(parameter.command) • PID \(String(format: "%02X", parameter.pid)) • \(reportDateText(parameter.receivedAt))",
                    value: reportValueText(parameter.value, unit: parameter.unit),
                    status: parameter.status
                )
            }

            ForEach(report.dtc.categories) { category in
                reportStatusRow("DTC \(category.category.displayName)", category.status)
                reportGroup(
                    "DTC \(category.category.displayName) данные",
                    rows: [
                        (label: "Кодов", value: String(category.count)),
                        (label: "Коды", value: reportCodeText(category.codes)),
                        (label: "Получено", value: reportDateText(category.readAt))
                    ]
                )
            }

            reportStatusRow("Freeze Frame", report.freezeFrame.status)
            reportGroup("Кадр freeze frame", rows: [
                (label: "Доступность", value: DiagnosticReportFormatter.freezeFrameSupportText(report.freezeFrame.support)),
                (label: "Подтверждённые PID", value: DiagnosticReportFormatter.pidListText(report.freezeFrame.supportedPIDs)),
                (label: "Номер кадра", value: report.freezeFrame.frame.map(String.init) ?? "—"),
                (label: "DTC", value: report.freezeFrame.dtc?.code ?? "—"),
                (label: "Источник", value: report.freezeFrame.source?.displayText ?? "—"),
                (label: "Получено", value: reportDateText(report.freezeFrame.receivedAt)),
                (label: "Чтение", value: reportDateText(report.freezeFrame.readAt)),
                (label: "Ошибка", value: report.freezeFrame.error ?? "—")
            ])
            ForEach(report.freezeFrame.parameters) { parameter in
                reportParameterRow(
                    title: parameter.name,
                    detail: "PID \(String(format: "%02X", parameter.pid)) • \(reportDateText(parameter.receivedAt))",
                    value: reportValueText(parameter.value, unit: parameter.unit),
                    status: parameter.status
                )
            }

            Text("Ошибки и предупреждения").font(.subheadline.bold())
            if report.issues.isEmpty {
                Text("Записанных ошибок и предупреждений нет.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(report.issues) { issue in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(DiagnosticReportFormatter.severityText(issue.severity)) • \(DiagnosticReportFormatter.stageText(issue.stage))")
                            .font(.caption.bold())
                            .foregroundStyle(reportIssueColor(issue.severity))
                        Text(issue.message).font(.caption2)
                        Text(issue.source).font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }

            ForEach(report.logs) { log in
                Text("\(DiagnosticReportFormatter.stageText(log.stage)): \(log.text)")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private func reportGroup(_ title: String, rows: [(label: String, value: String)]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.bold())
            ForEach(rows.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(rows[index].label).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text(rows[index].value).font(.caption).multilineTextAlignment(.trailing)
                }
            }
        }
    }

    private func reportStatusRow(_ title: String, _ status: DiagnosticReportStatus) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(.caption)
            Spacer()
            Text(DiagnosticReportFormatter.statusText(status))
                .font(.caption)
                .foregroundStyle(reportStatusColor(status))
        }
    }

    private func reportParameterRow(
        title: String,
        detail: String,
        value: String,
        status: DiagnosticReportStatus
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title).font(.caption)
                Spacer()
                Text(value).font(.caption.bold())
            }
            Text(detail).font(.caption2).foregroundStyle(.secondary)
            Text(DiagnosticReportFormatter.statusText(status))
                .font(.caption2)
                .foregroundStyle(reportStatusColor(status))
        }
    }

    private func reportStatusColor(_ status: DiagnosticReportStatus) -> Color {
        DiagnosticReportFormatter.statusColor(status)
    }

    private func reportIssueColor(_ severity: DiagnosticReportIssueSeverity) -> Color {
        DiagnosticReportFormatter.severityColor(severity)
    }

    private func reportDateText(_ date: Date?) -> String {
        DiagnosticReportFormatter.dateText(date)
    }

    private func reportValueText(_ value: Double?, unit: String?) -> String {
        DiagnosticReportFormatter.valueText(value, unit: unit)
    }

    private func reportCodeText(_ codes: [DiagnosticCode]) -> String {
        DiagnosticReportFormatter.codeText(codes)
    }

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Журнал").font(.headline)
                Spacer()
                NavigationLink("Подробнее") {
                    DiagnosticLogView(viewModel: logViewModel)
                }
                .font(.caption)
            }
            Text(viewModel.log).font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }
}
