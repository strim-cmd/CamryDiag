import Foundation
import SwiftUI

@MainActor
final class AppContainer: ObservableObject {
    let viewModel: DiagnosticsViewModel

    init() {
        let transport = NWELMTransport()
        let client = ELM327Client(transport: transport)
        let session = ELMDiagnosticSession(client: client)
        let useCase = DiagnosticsUseCase(session: session)
        self.viewModel = DiagnosticsViewModel(useCase: useCase)
    }
}
