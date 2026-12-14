import SwiftUI

@main
struct VietnameseBookReaderApp: App {
    @StateObject private var library = LibraryStore()
    @StateObject private var player = SpeechPlayer()

    var body: some Scene {
        WindowGroup {
            LibraryView()
                .environmentObject(library)
                .environmentObject(player)
        }
    }
}
