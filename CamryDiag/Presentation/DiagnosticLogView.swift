import Foundation
import SwiftUI
import UIKit

@MainActor
final class DiagnosticLogViewModel: ObservableObject {
    @Published private(set) var events: [DiagnosticLogEvent] = []
    @Published var exportError: String?
    @Published var storageError: String?
    @Published var categoryFilter: DiagnosticLogCategory?
    @Published var severityFilter: DiagnosticLogSeverity?
    @Published var searchText = ""

    private let reader: DiagnosticLogReading
    private let exporter: DiagnosticLogExporting

    init(reader: DiagnosticLogReading, exporter: DiagnosticLogExporting) {
        self.reader = reader
        self.exporter = exporter
    }

    var filteredEvents: [DiagnosticLogEvent] {
        let filter = DiagnosticLogFilter(
            categories: categoryFilter.map { [$0] },
            severities: severityFilter.map { [$0] },
            searchText: searchText
        )
        return filter.applying(to: events)
    }

    func refresh() async {
        storageError = nil
        do {
            events = try await reader.readEvents()
        } catch {
            events = []
            storageError = DiagnosticLogSanitizer.errorDescription(error)
        }
    }

    func clear() async {
        do {
            try await reader.clear()
            await refresh()
        } catch {
            storageError = DiagnosticLogSanitizer.errorDescription(error)
        }
    }

    func makeExport() -> DiagnosticLogExport {
        exporter.makeExport(events: filteredEvents, now: Date())
    }

    func exportData() -> Data? {
        exportError = nil
        let export = makeExport()
        do {
            return try exporter.data(for: export)
        } catch {
            exportError = DiagnosticLogSanitizer.errorDescription(error)
            return nil
        }
    }
}

struct DiagnosticLogView: View {
    @ObservedObject var viewModel: DiagnosticLogViewModel
    @State private var showClearConfirmation = false
    @State private var shareItems: [Any] = []
    @State private var showShareSheet = false

    var body: some View {
        List {
            Section("Фильтр") {
                Picker("Категория", selection: $viewModel.categoryFilter) {
                    Text("Все").tag(nil as DiagnosticLogCategory?)
                    ForEach(DiagnosticLogCategory.allCases, id: \.self) { category in
                        Text(category.rawValue).tag(category as DiagnosticLogCategory?)
                    }
                }
                Picker("Уровень", selection: $viewModel.severityFilter) {
                    Text("Все").tag(nil as DiagnosticLogSeverity?)
                    ForEach(DiagnosticLogSeverity.allCases, id: \.self) { severity in
                        Text(severity.rawValue).tag(severity as DiagnosticLogSeverity?)
                    }
                }
                TextField("Поиск по событиям", text: $viewModel.searchText)
                    .textInputAutocapitalization(.never)
            }

            Section("События (\(viewModel.filteredEvents.count))") {
                if viewModel.filteredEvents.isEmpty {
                    Text("События не найдены.").foregroundStyle(.secondary)
                } else {
                    ForEach(viewModel.filteredEvents) { event in
                        NavigationLink {
                            DiagnosticLogEventDetailView(event: event)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(event.name).font(.headline)
                                    Spacer()
                                    Text(event.severity.rawValue)
                                        .font(.caption)
                                        .foregroundStyle(severityColor(event.severity))
                                }
                                Text(event.message).font(.caption).foregroundStyle(.secondary)
                                Text(Self.timeText(event.timestamp))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Локальный журнал")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.refresh() }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button {
                        Task { await viewModel.refresh() }
                    } label: {
                        Label("Обновить", systemImage: "arrow.clockwise")
                    }
                    Button {
                        exportLog()
                    } label: {
                        Label("Экспорт JSON", systemImage: "square.and.arrow.up")
                    }
                    Button(role: .destructive) {
                        showClearConfirmation = true
                    } label: {
                        Label("Очистить", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .alert("Очистить локальный журнал?", isPresented: $showClearConfirmation) {
            Button("Отмена", role: .cancel) {}
            Button("Очистить", role: .destructive) {
                Task { await viewModel.clear() }
            }
        } message: {
            Text("Будут удалены сохранённые диагностические события на этом устройстве. Экспортированные файлы не изменяются.")
        }
        .alert("Экспорт недоступен", isPresented: Binding(
            get: { viewModel.exportError != nil },
            set: { if !$0 { viewModel.exportError = nil } }
        )) {
            Button("ОК", role: .cancel) {}
        } message: {
            Text(viewModel.exportError ?? "")
        }
        .alert("Ошибка локального журнала", isPresented: Binding(
            get: { viewModel.storageError != nil },
            set: { if !$0 { viewModel.storageError = nil } }
        )) {
            Button("ОК", role: .cancel) {}
        } message: {
            Text(viewModel.storageError ?? "")
        }
        .sheet(isPresented: $showShareSheet) {
            DiagnosticLogShareSheet(items: shareItems)
        }
    }

    private func exportLog() {
        guard let data = viewModel.exportData() else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("camrydiag-log-\(Int(Date().timeIntervalSince1970)).json")
        try? data.write(to: url)
        shareItems = [url]
        showShareSheet = true
    }

    private static func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .medium
        return formatter.string(from: date)
    }

    private func severityColor(_ severity: DiagnosticLogSeverity) -> Color {
        switch severity {
        case .debug: return .secondary
        case .info: return .blue
        case .warning: return .orange
        case .error: return .red
        }
    }
}

struct DiagnosticLogEventDetailView: View {
    let event: DiagnosticLogEvent

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                detail("Время", Self.isoText(event.timestamp))
                detail("Категория", event.category.rawValue)
                detail("Уровень", event.severity.rawValue)
                detail("Событие", event.name)
                detail("Сообщение", event.message)
                if let session = event.sessionIdentifier {
                    detail("Сессия", session)
                }
                if let operation = event.operationIdentifier {
                    detail("Операция", operation)
                }
                if let command = event.commandIdentifier {
                    detail("Команда", command)
                }
                if let errorClass = event.errorClass {
                    detail("Класс ошибки", errorClass.rawValue)
                }
                if !event.metadata.isEmpty {
                    detail("Метаданные", event.metadata.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: "\n"))
                }
                if let request = event.rawRequest {
                    detail("rawRequest", request)
                }
                if let response = event.rawResponse {
                    detail("rawResponse", response)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .navigationTitle("Событие")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func detail(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.body)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static func isoText(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }
}

struct DiagnosticLogShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
