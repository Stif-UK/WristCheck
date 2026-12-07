import UIKit
import Flutter
import UniformTypeIdentifiers
import rive_native

@main
@objc class AppDelegate: FlutterAppDelegate, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
  private static let safChannelName = "com.stifdev.wristcheck/saf"
  private static let stagingDirPrefix = "saf_restore_"
  private static let staleStagingInterval: TimeInterval = 60 * 60

  let flutterEngine = FlutterEngine(name: "my_flutter_engine")

  private var pendingDirectoryResult: FlutterResult?
  private var pickedSecurityScopedURLs: [String: URL] = [:]

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    flutterEngine.run()

    // Fake call to ensure Rive symbols are linked in production
    // This prevents the linker from stripping the library when building for the App Store.
    let _ = RiveNativePlugin.self

    let result = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    GeneratedPluginRegistrant.register(with: self.flutterEngine)

    let safChannel = FlutterMethodChannel(
      name: Self.safChannelName,
      binaryMessenger: flutterEngine.binaryMessenger
    )
    safChannel.setMethodCallHandler { [weak self] call, flutterResult in
      guard let self = self else { return }
      switch call.method {
      case "pickDirectoryUri":
        self.launchDirectoryPicker(result: flutterResult)
      case "stageSafDirectory":
        guard let args = call.arguments as? [String: Any],
              let uriString = args["uri"] as? String,
              !uriString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
          flutterResult(FlutterError(
            code: "invalid_args",
            message: "Missing directory URI.",
            details: nil
          ))
          return
        }
        self.stageDirectory(uriString: uriString, result: flutterResult)
      default:
        flutterResult(FlutterMethodNotImplemented)
      }
    }

    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    }
    return result
  }

  // MARK: - Directory Picker & Security-Scoped Staging

  private func topViewController() -> UIViewController? {
    let keyWindow = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow } ?? self.window

    var top = keyWindow?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }

  private func launchDirectoryPicker(result: @escaping FlutterResult) {
    if pendingDirectoryResult != nil {
      result(FlutterError(
        code: "already_active",
        message: "Directory picker is already active.",
        details: nil
      ))
      return
    }

    guard let presenter = topViewController() else {
      result(FlutterError(
        code: "picker_unavailable",
        message: "Unable to find active view controller to present directory picker.",
        details: nil
      ))
      return
    }

    pendingDirectoryResult = result
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.folder])
    picker.allowsMultipleSelection = false
    picker.delegate = self
    picker.presentationController?.delegate = self
    presenter.present(picker, animated: true)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let result = pendingDirectoryResult
    pendingDirectoryResult = nil
    guard let url = urls.first else {
      result?(nil)
      return
    }
    pickedSecurityScopedURLs[url.absoluteString] = url
    result?(url.absoluteString)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let result = pendingDirectoryResult
    pendingDirectoryResult = nil
    result?(nil)
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    let result = pendingDirectoryResult
    pendingDirectoryResult = nil
    result?(nil)
  }

  private func stageDirectory(uriString: String, result: @escaping FlutterResult) {
    let retainedURL = pickedSecurityScopedURLs.removeValue(forKey: uriString)
    guard let folderURL = retainedURL ?? URL(string: uriString) else {
      result(FlutterError(
        code: "invalid_args",
        message: "Invalid directory URI.",
        details: nil
      ))
      return
    }

    DispatchQueue.global(qos: .userInitiated).async {
      self.cleanupStaleStagingDirs()

      let didStartAccessing = folderURL.startAccessingSecurityScopedResource()
      defer {
        if didStartAccessing {
          folderURL.stopAccessingSecurityScopedResource()
        }
      }

      let fileManager = FileManager.default
      let stagingDir = fileManager.temporaryDirectory.appendingPathComponent(
        "\(Self.stagingDirPrefix)\(Int(Date().timeIntervalSince1970 * 1000))_\(UUID().uuidString)",
        isDirectory: true
      )

      do {
        try fileManager.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        let stagingCanonical = stagingDir.standardizedFileURL.path

        var dirCoordError: NSError?
        var dirListingError: Error?
        var itemURLs: [URL] = []

        let coordinator = NSFileCoordinator()
        coordinator.coordinate(readingItemAt: folderURL, options: [], error: &dirCoordError) { coordinatedFolderURL in
          do {
            itemURLs = try fileManager.contentsOfDirectory(
              at: coordinatedFolderURL,
              includingPropertiesForKeys: [.isDirectoryKey],
              options: []
            )
          } catch {
            dirListingError = error
          }
        }

        if let dirCoordError = dirCoordError {
          throw dirCoordError
        }
        if let dirListingError = dirListingError {
          throw dirListingError
        }

        var downloadErrors: [[String: String]] = []

        for itemURL in itemURLs {
          let rawName = itemURL.lastPathComponent
          let isEvictedICloudItem = rawName.hasPrefix(".") && rawName.hasSuffix(".icloud")

          let resolvedName: String
          let sourceURL: URL

          if isEvictedICloudItem {
            let startIdx = rawName.index(after: rawName.startIndex)
            let endIdx = rawName.index(rawName.endIndex, offsetBy: -".icloud".count)
            guard startIdx < endIdx else { continue }
            let unhidden = String(rawName[startIdx..<endIdx])
            if unhidden.isEmpty || unhidden.hasPrefix(".") { continue }
            resolvedName = unhidden
            sourceURL = folderURL.appendingPathComponent(unhidden)
          } else {
            if rawName.isEmpty || rawName == "." || rawName == ".." || rawName.hasPrefix(".") {
              continue
            }
            let resourceValues = try? itemURL.resourceValues(forKeys: [.isDirectoryKey])
            if resourceValues?.isDirectory == true {
              continue
            }
            resolvedName = rawName
            sourceURL = itemURL
          }

          let baseName = (resolvedName as NSString).lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
          if baseName.isEmpty || baseName == "." || baseName == ".." || baseName.hasPrefix(".") {
            continue
          }

          let outURL = self.resolveUniqueStagingFile(in: stagingDir, fileName: baseName)
          let outCanonical = outURL.standardizedFileURL.path
          guard outCanonical.hasPrefix("\(stagingCanonical)/") else {
            continue
          }

          let lowerName = baseName.lowercased()
          let isThumb = lowerName.hasSuffix("_thumb.png")
          let isImage = lowerName.hasSuffix(".jpg") || lowerName.hasSuffix(".jpeg") || lowerName.hasSuffix(".png")

          if !isThumb && isImage {
            if isEvictedICloudItem {
              try? fileManager.startDownloadingUbiquitousItem(at: itemURL)
            }

            var fileCoordError: NSError?
            var copyError: Error?

            let fileCoordinator = NSFileCoordinator()
            fileCoordinator.coordinate(readingItemAt: sourceURL, options: [], error: &fileCoordError) { readableURL in
              do {
                if fileManager.fileExists(atPath: outURL.path) {
                  try fileManager.removeItem(at: outURL)
                }
                try fileManager.copyItem(at: readableURL, to: outURL)
              } catch {
                copyError = error
              }
            }

            if let err = fileCoordError ?? copyError {
              try? fileManager.removeItem(at: outURL)
              downloadErrors.append([
                "fileName": baseName,
                "reason": "Failed to read file from selected folder: \(err.localizedDescription)"
              ])
            }
          } else {
            // Create a 0-byte marker so Dart's scanner still records thumbnails
            // and unsupported files in totalFilesScanned/rejectedFiles without
            // downloading large non-image files from iCloud/File Providers.
            fileManager.createFile(atPath: outURL.path, contents: Data())
          }
        }

        let payload: [String: Any] = [
          "stagingDir": stagingDir.path,
          "downloadErrors": downloadErrors
        ]
        DispatchQueue.main.async {
          result(payload)
        }
      } catch {
        try? fileManager.removeItem(at: stagingDir)
        DispatchQueue.main.async {
          result(FlutterError(
            code: "saf_read_failed",
            message: error.localizedDescription,
            details: nil
          ))
        }
      }
    }
  }

  private func resolveUniqueStagingFile(in stagingDir: URL, fileName: String) -> URL {
    var candidate = stagingDir.appendingPathComponent(fileName)
    let fileManager = FileManager.default
    if !fileManager.fileExists(atPath: candidate.path) {
      return candidate
    }

    let nsName = fileName as NSString
    let ext = nsName.pathExtension
    let stem = nsName.deletingPathExtension
    var suffix = 1
    while fileManager.fileExists(atPath: candidate.path) {
      let nextName = ext.isEmpty ? "\(stem)_\(suffix)" : "\(stem)_\(suffix).\(ext)"
      candidate = stagingDir.appendingPathComponent(nextName)
      suffix += 1
    }
    return candidate
  }

  private func cleanupStaleStagingDirs() {
    let fileManager = FileManager.default
    let tempDir = fileManager.temporaryDirectory
    let cutoff = Date().addingTimeInterval(-Self.staleStagingInterval)
    guard let entries = try? fileManager.contentsOfDirectory(
      at: tempDir,
      includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
      options: []
    ) else { return }

    for entry in entries where entry.lastPathComponent.hasPrefix(Self.stagingDirPrefix) {
      let values = try? entry.resourceValues(forKeys: [.isDirectoryKey, .contentModificationDateKey])
      if values?.isDirectory == true,
         let modDate = values?.contentModificationDate,
         modDate < cutoff {
        try? fileManager.removeItem(at: entry)
      }
    }
  }

  // MARK: UISceneSession Lifecycle
  override func application(
    _ application: UIApplication,
    configurationForConnecting connectingSceneSession: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
  }
}
