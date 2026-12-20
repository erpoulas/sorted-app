import Foundation
import Testing
@testable import Sorted

struct InstallerTests {
    private let apps = ["Spotify", "Google Chrome", "Code"]

    @Test(arguments: ["Spotify.dmg", "googlechrome.dmg", "Google Chrome 131.0.dmg", "Spotify-1.2.3-arm64 (1).dmg", "Spotify_Installer_v2.pkg"])
    func anInstallerForAnAppYouHaveIsFound(name: String) {
        #expect(InstallerFinder.isInstalled(URL(fileURLWithPath: "/\(name)"), apps: apps))
    }

    @Test(arguments: ["Code Runner.dmg", "Codecademy.dmg", "Family Photos.dmg", "1.2.3.dmg"])
    func aDifferentNameIsNotAMatch(name: String) {
        #expect(!InstallerFinder.isInstalled(URL(fileURLWithPath: "/\(name)"), apps: apps))
    }

    @Test func theScanListsInstallersOnTheirOwn() throws {
        let folder = try TemporaryFolder()
        for name in ["Spotify.dmg", "Mystery.pkg", "notes.txt"] { try folder.add(name) }
        let installers = try folder.scan(apps: apps).installers
        #expect(installers.count == 2)
        #expect(installers.filter(\.isInstalled).map(\.file.url.lastPathComponent) == ["Spotify.dmg"])
    }

    /// The tests run inside the app's sandbox, so this also proves the real app is allowed to look.
    @Test func theAppCanSeeWhatIsInstalled() {
        #expect(!InstallerFinder.installedApps().isEmpty)
    }
}
