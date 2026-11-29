import Foundation
import SwiftUI

@MainActor
final class AppContainer: ObservableObject {
    let viewModel: DiagnosticsViewModel
    let logViewModel: DiagnosticLogViewModel

    init() {
        let logStore = DiagnosticFileLogStore()
        let logger = logStore
        let bundle = Bundle.main
        let logExporter = DiagnosticLogExporter(
            appVersion: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
            buildNumber: bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        )
        let transport = NWELMTransport()
        let client = ELM327Client(transport: transport, logger: logger)
        let session = ELMDiagnosticSession(client: client)
        let useCase = DiagnosticsUseCase(session: session, logger: logger)
        self.viewModel = DiagnosticsViewModel(useCase: useCase, logger: logger)
        self.logViewModel = DiagnosticLogViewModel(reader: logStore, exporter: logExporter)
    }
}
