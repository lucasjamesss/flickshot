import SwiftUI

@main
struct FlickshotApp: App {
    // Made at launch, not with the first screen: iOS can start the app in the background for Bluetooth alone.
    @StateObject private var model = PhoneModel()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(model)
                .preferredColorScheme(.dark)
                .onOpenURL { model.offer($0) }
        }
    }
}
