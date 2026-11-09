import Foundation

/// Moves a user's Mac-specific state from the original app identity into the
/// matching LumaMU identity. The Windows Config.txt format itself is untouched.
enum LegacySettingsMigration {
    enum MigrationError: LocalizedError {
        case unavailablePreferencesDomain(String)
        case invalidLegacyConfigurationRoot(String)

        var errorDescription: String? {
            switch self {
            case let .unavailablePreferencesDomain(domain):
                "LumaMU could not access the preferences domain \(domain)."
            case let .invalidLegacyConfigurationRoot(path):
                "The existing BeipMU configuration root at \(path) is not a directory."
            }
        }
    }

    static func migrate(
        context: RuntimeStateContext,
        fileManager: FileManager = .default,
        legacyDomainName: String? = nil,
        destinationDomainName: String? = nil
    ) throws {
        guard !context.isUITesting else { return }

        let configurationName: String
        let oldRootName: String
        let newRootName: String
        let oldDefaultDomain: String
        let newDefaultDomain: String
        switch context.configuration {
        case .release:
            configurationName = "release"
            oldRootName = "BeipMU"
            newRootName = "LumaMU"
            oldDefaultDomain = "org.beipmu.BeipMU"
            newDefaultDomain = "org.lumamu.LumaMU"
        case .debug:
            configurationName = "debug"
            oldRootName = "BeipMU-Debug"
            newRootName = "LumaMU-Debug"
            oldDefaultDomain = "org.beipmu.BeipMU.Debug"
            newDefaultDomain = "org.lumamu.LumaMU.Debug"
        case .uiTest:
            return
        }

        let marker = context.applicationSupportDirectory
            .appendingPathComponent(".LumaMU-settings-migration-\(configurationName)-v1")
        guard !fileManager.fileExists(atPath: marker.path) else { return }
        try fileManager.createDirectory(
            at: context.applicationSupportDirectory,
            withIntermediateDirectories: true
        )

        let source = context.applicationSupportDirectory.appendingPathComponent(oldRootName, isDirectory: true)
        let destination = context.applicationSupportDirectory.appendingPathComponent(newRootName, isDirectory: true)
        try copyConfigurationIfNeeded(from: source, to: destination, fileManager: fileManager)

        let oldDomain = legacyDomainName ?? oldDefaultDomain
        let newDomain = destinationDomainName ?? context.defaultsDomainName ?? newDefaultDomain
        try migratePreferences(from: oldDomain, to: newDomain)

        do {
            try Data("completed\n".utf8).write(to: marker, options: .atomic)
        } catch {
            throw error
        }
    }

    private static func copyConfigurationIfNeeded(
        from source: URL,
        to destination: URL,
        fileManager: FileManager
    ) throws {
        guard !fileManager.fileExists(atPath: destination.path),
              fileManager.fileExists(atPath: source.path) else { return }
        let sourceAttributes = try fileManager.attributesOfItem(atPath: source.path)
        guard sourceAttributes[.type] as? FileAttributeType == .typeDirectory else {
            throw MigrationError.invalidLegacyConfigurationRoot(source.path)
        }

        let stage = destination.deletingLastPathComponent()
            .appendingPathComponent(".LumaMU-migration-stage-\(UUID().uuidString)", isDirectory: true)
        do {
            try fileManager.copyItem(at: source, to: stage)
            // Another process may have created the new root during the copy.
            // In that case its state wins and the staged copy is discarded.
            if fileManager.fileExists(atPath: destination.path) {
                try? fileManager.removeItem(at: stage)
                return
            }
            try fileManager.moveItem(at: stage, to: destination)
        } catch {
            try? fileManager.removeItem(at: stage)
            // A concurrent successful migration is equivalent to our own
            // successful commit; never merge over the destination.
            if fileManager.fileExists(atPath: destination.path) { return }
            throw error
        }
    }

    private static func migratePreferences(from sourceDomain: String, to destinationDomain: String) throws {
        guard let destinationDefaults = UserDefaults(suiteName: destinationDomain) else {
            throw MigrationError.unavailablePreferencesDomain(destinationDomain)
        }

        let sourceValues = UserDefaults.standard.persistentDomain(forName: sourceDomain) ?? [:]
        var destinationValues = UserDefaults.standard.persistentDomain(forName: destinationDomain) ?? [:]
        for (oldKey, value) in sourceValues {
            let newKey = translatedPreferenceKey(oldKey)
            if destinationValues[newKey] == nil {
                destinationValues[newKey] = value
            }
        }
        UserDefaults.standard.setPersistentDomain(destinationValues, forName: destinationDomain)
        _ = destinationDefaults.synchronize()
    }

    static func translatedPreferenceKey(_ key: String) -> String {
        key
            .replacingOccurrences(of: "BeipMU", with: "LumaMU")
            .replacingOccurrences(of: "org.beipmu", with: "org.lumamu")
            .replacingOccurrences(of: "com.beipmu", with: "com.lumamu")
    }
}
