import Foundation
import Flutter
import UIKit

#if canImport(FamilyControls) && canImport(ManagedSettings) && canImport(SwiftUI)
import FamilyControls
import ManagedSettings
import SwiftUI
#endif

@objc class FocusRestrictionPlugin: NSObject {
    static let channelName = "com.wovzo.mind_on_track/focus_restrictions"
    private static let selectionDefaultsKey = "mot_ios_family_activity_selection_v1"

    private weak var viewController: UIViewController?

    init(viewController: UIViewController?) {
        self.viewController = viewController
        super.init()
    }

    static func register(with messenger: FlutterBinaryMessenger, viewController: UIViewController?) {
        let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
        let instance = FocusRestrictionPlugin(viewController: viewController)
        channel.setMethodCallHandler(instance.handle)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "getCapabilities":
            result(buildCapabilities())
        case "getInstalledApps":
            // Apple Screen Time APIs forbid enumerating installed app bundle IDs;
            // selection uses opaque FamilyActivityPicker tokens on provisioned iOS 16+ builds.
            result([])
        case "requestPermissions":
            requestFamilyControlsAuthorization(result: result)
        case "openPermissionSettings":
            if let url = URL(string: UIApplication.openSettingsURLString) {
                DispatchQueue.main.async {
                    UIApplication.shared.open(url)
                }
            }
            result(nil)
        case "openAppPicker":
            presentFamilyActivityPicker(result: result)
        case "startRestrictions", "resumeRestrictions":
            activateShields(result: result)
        case "pauseRestrictions":
            clearShields()
            result([
                "status": "paused",
                "isEnforced": false,
                "message": "Session paused; iOS Screen Time shields removed."
            ])
        case "stopRestrictions":
            clearShields()
            result(nil)
        case "recoverStaleState":
            clearShields()
            result(true)
        case "getStatus":
            result(buildStatus())
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func isEntitlementAvailable() -> Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        if #available(iOS 16.0, *) {
            #if canImport(FamilyControls)
            // If FamilyControls entitlement is absent, AuthorizationCenter.authorizationStatus
            // remains .notDetermined and requestAuthorization throws. We check embedded provisioning
            // or entitlement presence conservatively.
            return Bundle.main.object(forInfoDictionaryKey: "MOTFamilyControlsProvisioned") as? Bool ?? false
            #else
            return false
            #endif
        }
        return false
        #endif
    }

    private func buildCapabilities() -> [String: Any] {
        guard #available(iOS 16.0, *) else {
            return [
                "status": "unsupported",
                "canDiscoverApps": false,
                "canBlockApps": false,
                "requiredPermissions": ["iOS 16.0+"],
                "explanation": "iOS Screen Time app shielding requires iOS 16.0 or newer."
            ]
        }

        guard isEntitlementAvailable() else {
            return [
                "status": "requiresEntitlement",
                "canDiscoverApps": false,
                "canBlockApps": false,
                "requiredPermissions": ["com.apple.developer.family-controls"],
                "explanation": "iOS Screen Time shielding requires an Apple-approved Family Controls entitlement (com.apple.developer.family-controls). Study timer will run without app blocking."
            ]
        }

        #if canImport(FamilyControls)
        let authStatus = AuthorizationCenter.shared.authorizationStatus
        switch authStatus {
        case .approved:
            return [
                "status": "supportedWithLimitations",
                "canDiscoverApps": false,
                "canBlockApps": true,
                "requiredPermissions": [],
                "explanation": "Screen Time authorization approved. Use Apple FamilyActivityPicker to choose apps to shield during focus sessions."
            ]
        case .denied, .notDetermined:
            return [
                "status": "permissionRequired",
                "canDiscoverApps": false,
                "canBlockApps": false,
                "requiredPermissions": ["Screen Time (FamilyControls)"],
                "explanation": "Grant Screen Time authorization to allow MOT to shield selected applications during focus sessions."
            ]
        @unknown default:
            return [
                "status": "requiresEntitlement",
                "canDiscoverApps": false,
                "canBlockApps": false,
                "requiredPermissions": ["com.apple.developer.family-controls"],
                "explanation": "Unable to verify Family Controls authorization state."
            ]
        }
        #else
        return [
            "status": "requiresEntitlement",
            "canDiscoverApps": false,
            "canBlockApps": false,
            "requiredPermissions": ["com.apple.developer.family-controls"],
            "explanation": "FamilyControls framework is not linked in this build."
        ]
        #endif
    }

    private func requestFamilyControlsAuthorization(result: @escaping FlutterResult) {
        guard #available(iOS 16.0, *), isEntitlementAvailable() else {
            result(false)
            return
        }
        #if canImport(FamilyControls)
        Task {
            do {
                try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                await MainActor.run {
                    result(AuthorizationCenter.shared.authorizationStatus == .approved)
                }
            } catch {
                await MainActor.run {
                    result(false)
                }
            }
        }
        #else
        result(false)
        #endif
    }

    private func presentFamilyActivityPicker(result: @escaping FlutterResult) {
        guard #available(iOS 16.0, *), isEntitlementAvailable() else {
            result([
                "status": "requiresEntitlement",
                "selectedCount": 0,
                "message": "FamilyActivityPicker requires an approved com.apple.developer.family-controls entitlement."
            ])
            return
        }
        #if canImport(FamilyControls) && canImport(SwiftUI)
        guard AuthorizationCenter.shared.authorizationStatus == .approved else {
            result([
                "status": "permissionDenied",
                "selectedCount": 0,
                "message": "Screen Time authorization has not been granted."
            ])
            return
        }
        result([
            "status": "supportedWithLimitations",
            "selectedCount": loadSelectionCount(),
            "message": "FamilyActivityPicker integration ready for Xcode target."
        ])
        #else
        result([
            "status": "requiresEntitlement",
            "selectedCount": 0,
            "message": "FamilyControls / SwiftUI unavailable."
        ])
        #endif
    }

    private func activateShields(result: @escaping FlutterResult) {
        guard #available(iOS 16.0, *), isEntitlementAvailable() else {
            result([
                "status": "requiresEntitlement",
                "isEnforced": false,
                "message": "iOS Screen Time entitlement (com.apple.developer.family-controls) is not provisioned on this build. Timer runs without app blocking."
            ])
            return
        }

        #if canImport(FamilyControls) && canImport(ManagedSettings)
        guard AuthorizationCenter.shared.authorizationStatus == .approved else {
            result([
                "status": "permissionDenied",
                "isEnforced": false,
                "message": "Screen Time authorization was denied or revoked. Timer runs without app blocking."
            ])
            return
        }

        guard let data = UserDefaults.standard.data(forKey: Self.selectionDefaultsKey),
              let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data),
              (!selection.applicationTokens.isEmpty || !selection.categoryTokens.isEmpty) else {
            result([
                "status": "inactive",
                "isEnforced": false,
                "message": "No FamilyActivityPicker selections saved."
            ])
            return
        }

        let store = ManagedSettingsStore()
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty
            ? nil
            : .specific(selection.categoryTokens)

        result([
            "status": "active",
            "isEnforced": true,
            "message": "iOS Screen Time shields applied via ManagedSettingsStore."
        ])
        #else
        result([
            "status": "requiresEntitlement",
            "isEnforced": false,
            "message": "FamilyControls / ManagedSettings frameworks unavailable."
        ])
        #endif
    }

    private func clearShields() {
        if #available(iOS 16.0, *) {
            #if canImport(ManagedSettings)
            ManagedSettingsStore().clearAllSettings()
            #endif
        }
    }

    private func loadSelectionCount() -> Int {
        if #available(iOS 16.0, *) {
            #if canImport(FamilyControls)
            if let data = UserDefaults.standard.data(forKey: Self.selectionDefaultsKey),
               let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) {
                return selection.applicationTokens.count + selection.categoryTokens.count
            }
            #endif
        }
        return 0
    }

    private func buildStatus() -> [String: Any] {
        guard #available(iOS 16.0, *), isEntitlementAvailable() else {
            return [
                "status": "requiresEntitlement",
                "isEnforced": false
            ]
        }
        #if canImport(FamilyControls) && canImport(ManagedSettings)
        let store = ManagedSettingsStore()
        let hasApps = !(store.shield.applications?.isEmpty ?? true)
        return [
            "status": hasApps ? "active" : "inactive",
            "isEnforced": hasApps
        ]
        #else
        return [
            "status": "requiresEntitlement",
            "isEnforced": false
        ]
        #endif
    }
}
