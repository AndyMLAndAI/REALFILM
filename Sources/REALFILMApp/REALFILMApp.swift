import SwiftUI

@main
struct REALFILMApp: App {
    @StateObject private var lab = LabStore()
    @StateObject private var camera = CameraController()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(lab)
                .environmentObject(camera)
        }
    }
}
