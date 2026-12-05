import AppKit
import Foundation
import SwiftUI
import VeraDataCore

@MainActor
final class AppUpdates: ObservableObject {
    @Published private(set) var available: AppUpdate?
    @Published private(set) var isInstalling = false

    func monitor() async {
        guard Bundle.main.bundleURL.pathExtension == "app",
              let installed = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else { return }
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        while !Task.isCancelled {
            var request = URLRequest(url: AppUpdate.releasesURL, timeoutInterval: 15)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.setValue("VeraData/\(installed)", forHTTPHeaderField: "User-Agent")
            if let (data, response) = try? await session.data(for: request),
               let http = response as? HTTPURLResponse, http.statusCode == 200,
               http.url?.scheme == "https", http.url?.host == "api.github.com", !Task.isCancelled {
                do { available = try AppUpdate.newerRelease(installed: installed, data: data) }
                catch { /* Keep the last successful check if the response is invalid. */ }
            }
            do { try await Task.sleep(for: .seconds(4 * 60 * 60)) }
            catch { return }
        }
    }

    func install(state: AppState) async {
        guard let update = available, !isInstalling, canInstall(state) else { return }
        isInstalling = true
        defer { isInstalling = false }
        do {
            let installedURL = Bundle.main.bundleURL
            guard let installedVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else {
                throw DataIssue("Move VeraData to a writable Applications folder before updating.")
            }
            try AppUpdateInstaller.checkDestination(installedURL, version: installedVersion)
            let session = URLSession(configuration: .ephemeral)
            defer { session.invalidateAndCancel() }
            let (archive, response) = try await session.download(for: URLRequest(url: update.downloadURL, timeoutInterval: 60))
            defer { try? FileManager.default.removeItem(at: archive) }
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  http.url?.scheme == "https",
                  let host = http.url?.host, ["github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com"].contains(host) else {
                throw DataIssue("The update download failed.")
            }

            // Extraction and signature verification may take time; keep the main window responsive.
            let prepared = try await Task.detached(priority: .userInitiated) {
                try AppUpdateInstaller.prepare(update, archive: archive, installed: installedURL, installedVersion: installedVersion)
            }.value
            var installed = false
            defer { if !installed { prepared.discard() } }
            try Task.checkCancellation()
            guard canInstall(state) else {
                throw DataIssue("Close any open record edits or reviews before updating VeraData.")
            }

            let alert = NSAlert()
            alert.messageText = VeraText.format("Install VeraData %@?", update.version)
            alert.informativeText = VeraText.text("The verified update is ready. VeraData will replace the app and reopen. Your vault and preferences will remain unchanged.")
            alert.addButton(withTitle: VeraText.text("Install and Restart"))
            alert.addButton(withTitle: VeraText.text("Cancel"))
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            guard canInstall(state) else {
                throw DataIssue("Close any open record edits or reviews before updating VeraData.")
            }

            // All vault edits are saved synchronously; don't quit with a draft open.
            state.closeSearch(returnToOrigin: false)
            try prepared.installAndRelaunch()
            installed = true
            NSApp.terminate(nil)
        } catch is CancellationError {
            return
        } catch {
            state.problem = VeraText.format("VeraData could not be updated. %@", error.localizedDescription)
        }
    }

    private func canInstall(_ state: AppState) -> Bool {
        state.canSwitchVault && NSApp.modalWindow == nil && state.mainWindow?.attachedSheet == nil
    }
}
