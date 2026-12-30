import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var lab: LabStore
    @EnvironmentObject private var camera: CameraController

    var body: some View {
        TabView(selection: $lab.selectedTab) {
            Tab("Camera", systemImage: "camera", value: RFTab.camera) {
                CameraView()
            }

            Tab("Stocks", systemImage: "film.stack", value: RFTab.library) {
                NavigationStack {
                    FilmLibraryView()
                }
            }

            Tab("Rolls", systemImage: "photo.on.rectangle.angled", value: RFTab.archive) {
                NavigationStack {
                    RollArchiveView()
                }
            }

            Tab("Lab", systemImage: "slider.horizontal.3", value: RFTab.lab) {
                NavigationStack {
                    DarkroomView()
                }
            }
        }
        .tint(RFTheme.accent)
        .rfTabBarMinimizeOnScroll()
        .preferredColorScheme(lab.appearance.colorScheme)
        .alert("Catalog Load Error", isPresented: Binding(
            get: { lab.catalogLoadError != nil },
            set: { if !$0 { lab.catalogLoadError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(lab.catalogLoadError ?? "Unknown profile error.")
        }
    }
}
