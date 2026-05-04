import SwiftUI

@main
struct MeetingNotesMacApp: App {
    @StateObject private var viewModel = MeetingNotesViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 920, minHeight: 680)
        }
    }
}
