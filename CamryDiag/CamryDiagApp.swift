import SwiftUI

@main
@MainActor
struct CamryDiagApp: App {
    @StateObject private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            ContentView(
                viewModel: container.viewModel,
                logViewModel: container.logViewModel,
                profileViewModel: container.vehicleProfileViewModel
            )
        }
    }
}
