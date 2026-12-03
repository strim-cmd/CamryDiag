import Foundation
import SwiftUI

@MainActor
final class AppContainer: ObservableObject {
    let viewModel: DiagnosticsViewModel
    let logViewModel: DiagnosticLogViewModel
    let vehicleProfileUseCase: VehicleProfileUseCaseProtocol
    let vehicleProfileViewModel: VehicleProfileViewModel

    init(
        logStore: DiagnosticFileLogStore = DiagnosticFileLogStore(),
        vehicleProfileStore: VehicleProfileStoring = JSONVehicleProfileStore()
    ) {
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
        let vehicleProfileUseCase = VehicleProfileUseCase(store: vehicleProfileStore)
        self.vehicleProfileUseCase = vehicleProfileUseCase
        self.vehicleProfileViewModel = VehicleProfileViewModel(useCase: vehicleProfileUseCase)
    }
}
