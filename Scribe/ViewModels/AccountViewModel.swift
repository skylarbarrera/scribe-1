import AppKit
import Foundation

@Observable
final class AccountViewModel {
    var showFolderPicker = false

    func chooseSaveLocation(state: AppState) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.title = "Choose Save Location"
        panel.prompt = "Select"

        if panel.runModal() == .OK, let url = panel.url {
            state.savePath = url.path
        }
    }
}
