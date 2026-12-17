<img alt="Axeptio Native iOS SDK" src="https://github.com/user-attachments/assets/5799ac86-5d77-4a9e-9bdf-36d40881a449" width="600" height="300"/>

# Axeptio Native iOS SDK

[![Latest release](https://img.shields.io/github/v/release/axeptio/native-ios-sdk)](https://github.com/axeptio/native-ios-sdk/releases) [![License](https://img.shields.io/badge/license-Axeptio-blue.svg)](LICENSE) [![Swift](https://img.shields.io/badge/Swift-5.9%2B-orange)](https://swift.org) [![iOS](https://img.shields.io/badge/iOS-17%2B-blue)](https://developer.apple.com/ios/)

Collect and manage user consents natively in your iOS app. The SDK provides a complete, remotely configured consent experience - cookie consents and system permissions - in a single screen flow. Consents are stored on the device and synced with the Axeptio backend.

The [Native iOS integration guide](https://github.com/axeptio/headless-cmp-client/blob/master/docs/guides/native-ios.md) covers onboarding, the consent workflow, consent screens, accessibility and the analytics events the SDK sends.

## Contents

- [Features](#features)
- [Requirements](#requirements)
  - [Before you start](#before-you-start)
- [Quick Start](#quick-start)
  - [Installation](#installation)
  - [Usage](#usage)
  - [Requesting iOS permissions](#requesting-ios-permissions)
  - [ConsentStatus reference](#consentstatus-reference)
  - [When the SDK asks again](#when-the-sdk-asks-again)
  - [Consent queries](#consent-queries)
  - [Clearing consent data](#clearing-consent-data)
  - [SDK events](#sdk-events)
  - [Google Consent Mode v2](#google-consent-mode-v2)
  - [IAB TCF storage (Publisher flow)](#iab-tcf-storage-publisher-flow)
  - [IAB GPP storage (Brands flow)](#iab-gpp-storage-brands-flow)
- [Analytics events](#analytics-events)
  - [App Tracking Transparency](#app-tracking-transparency)
- [Handling errors](#handling-errors)
- [Localization](#localization)
- [Network and data collected](#network-and-data-collected)
- [Migrating from the WebView SDK](#migrating-from-the-webview-sdk)
- [Example App](#example-app)
- [Support](#support)
- [License](#license)

## Features

- **Two cookie flows** - Brands, or Publisher following the IAB TCF standard, resolved from your remote Axeptio configuration.
- **TCF compliant** - writes the TC string and all `IABTCF_*` values to `UserDefaults`, where third-party SDKs expect them.
- **System permissions** - request App Tracking Transparency, notifications, camera and more from one configurable flow.
- **Persistent syncing** - the device is the source of truth. Unsynced consents retry automatically on the next launch.
- **Consent state at hand** - check whether the flow should be shown, read the TC string and per-vendor consents, get notified when consents change.
- **Google Consent Mode v2** - hands you the four consent signals to forward to Firebase Analytics, without depending on Firebase itself.
- **Events** - stream the consent status with `async`/`await`, or register an `AxeptioEventListener` as with the WebView SDK.
- **26 languages** built in.

## Requirements

- iOS 17.0 or later
- Xcode 16 or later
- Swift 5.9 or later

### Before you start

You need an Axeptio project set up for mobile in the [Axeptio back-office](https://admin.axeptio.eu). The SDK is initialized with a `LocalConfigurationModel`:

| Parameter              | Required | What it is                                                                                                       |
| ---------------------- | -------- | ---------------------------------------------------------------------------------------------------------------- |
| `projectId`            | Yes      | Your Axeptio project identifier, from the back-office.                                                           |
| `version`              | Yes      | Your app's version, sent with every configuration request.                                                       |
| `authToken`            | Yes      | Your project's API token, issued by Axeptio Customer Success: one per app and environment (staging, production). Sent as a `Bearer` authorization header. An empty token fails before any request is sent; a token for another environment is rejected by the API with 401. Both reach `onError` as `.invalidAuthToken`. |
| `cookiesConfiguration` | Yes      | `.flowType(.brands)` or `.flowType(.publisher)` (IAB TCF), or `.configId(...)`: see [Configuration ID](#configuration-id-optional). |
| `environment`          | No       | `.production` (default) or `.staging`: see [Environment](#environment-optional).                                 |

If you are unsure which values to use, contact [Axeptio support](#support).

## Quick Start

### Installation

#### Swift Package Manager (recommended)

**In Xcode**

1. Open your project and choose **File → Add Package Dependencies…**
2. Enter the package URL:
   ```
   https://github.com/axeptio/native-ios-sdk.git
   ```
3. Pick the version rule (**Up to Next Major Version** is recommended), then click **Add Package**.
4. Add the **AxeptioSDK** product to your app target and finish.

**In a `Package.swift` manifest**

Add the package to your `dependencies`:

```swift
dependencies: [
    .package(url: "https://github.com/axeptio/native-ios-sdk.git", from: "1.6.0"),
],
```

Then add the product to the target that needs it:

```swift
.target(
    name: "YourApp",
    dependencies: [
        .product(name: "AxeptioSDK", package: "native-ios-sdk"),
    ]
),
```

#### Manual installation (XCFramework)

If you prefer not to use SPM, you can embed the prebuilt binary framework directly:

1. Get `AxeptioSDK.xcframework` from this repository (clone it, or download the repository archive).
2. In Xcode, select your project in the navigator, then your app target, and open the **General** tab.
3. Under **Frameworks, Libraries, and Embedded Content**, drag in `AxeptioSDK.xcframework`.
4. Set it to **Embed & Sign**.

### Usage

All interaction goes through the `Axeptio.shared` singleton.

Initialize once, early in your app's lifecycle - for example in your `@main` app's `init()` or in `application(_:didFinishLaunchingWithOptions:)`. The SDK starts fetching everything the consent flow needs, so the flow can usually be presented without a loading screen:

```swift
import AxeptioSDK

let config = LocalConfigurationModel(
    projectId: "your-project-id",
    version: "1.0.0",
    authToken: "your-api-token",
    cookiesConfiguration: .flowType(.brands)
)

Task {
    await Axeptio.shared.initialize(with: config, permissions: [], onConsentsUpdated: nil) { error in
        // React however you like - log it, show an alert, retry, etc.
        print("Axeptio error:", error.localizedDescription)
    }
}
```

`initialize` returns once the data is ready - await it when you want to act right after, or fire-and-forget and present the flow immediately.

#### Configuration ID (optional)

`.flowType(.brands)` resolves the configuration by geolocation, among the project's Brands configurations. `.flowType(.publisher)` takes the first TCF configuration in the device language, else the first TCF configuration. To pin one configuration, pass its identifier instead; geolocation is skipped and the flow type is read from that configuration:

```swift
cookiesConfiguration: .configId("your-configuration-id")
```

#### Environment (optional)

The SDK calls `https://headless-api.axeptio.tech` by default. Pass `environment: .staging` to call `https://staging-api.axeptio.tech` while you test:

```swift
LocalConfigurationModel(projectId: "your-project-id", version: "1.0.0", authToken: "your-api-token",
                        environment: .staging, cookiesConfiguration: .flowType(.brands))
```

### Requesting iOS permissions

The consent flow asks the user for App Tracking Transparency, so your app's Info.plist needs:

- `NSUserTrackingUsageDescription`

If you pass permissions to `initialize`, also add the usage-description key for each one - for example `NSCameraUsageDescription` for `.camera`, `NSMicrophoneUsageDescription` for `.microphone`.

Missing keys are reported through the `onError` handler and logged to the Xcode console.

#### Showing the consent flow

Check `shouldDisplayConsents` to know whether the user needs to (re)consent, then present:

```swift
// SwiftUI - use in a .fullScreenCover modifier
.fullScreenCover(isPresented: $showConsents) {
    Axeptio.shared.makeConsentFlow(for: .all)
}

// UIKit - present modally
Axeptio.shared.presentConsentFlow(from: someViewController, for: .all)
```

The flow advances through its steps and dismisses itself when done.

### ConsentStatus reference

| State                                  | Meaning                                                                                                      |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------ |
| `.notInitialized`                      | `initialize` hasn't finished yet.                                                                            |
| `.ready(shouldDisplayConsents: true)`  | Present the consent flow: no consent yet for this configuration, an expired one, or one the SDK asks again for (see [When the SDK asks again](#when-the-sdk-asks-again)). Also for a Brands `opt_out` configuration shown to the user: initialization saves an all-accepted consent, and the flow still displays until the user answers. |
| `.ready(shouldDisplayConsents: false)` | The stored consent is valid. Nothing to show.                                                                |
| `.configFetchFailed`                   | Loading the configuration failed; the error went to `onError`. Initialize again to retry.                    |

`consentStatus` streams where the SDK stands: the current status first, then every change. The states are the same as the Android SDK's `consentStatusFlow`:

```swift
.task {
    for await status in Axeptio.shared.consentStatus {
        switch status {
        case .ready(let shouldDisplayConsents):
            showConsents = shouldDisplayConsents // first time, expired, or the configuration asks again
        case .notInitialized:
            break // initialize hasn't finished yet
        case .configFetchFailed:
            break // the error went to onError; initialize again to retry
        }
    }
}
```

### When the SDK asks again

Like the Axeptio web CMPs, `.ready(shouldDisplayConsents: true)` comes back for a user who already consented only when:

| Reason                                                                   | Brands                                                                                                     | TCF (Publisher)                                                    |
| ------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------ |
| Consent lifetime passed                                                  | 190 days                                                                                                   | The configuration's `expirationTtlDays` (1 to 190 days), else 190  |
| The configuration asks for a new consent (its **askNewConsent** setting) | A vendor it configures has no choice from the user yet (a new vendor). A removed vendor doesn't count      | Its CMP version differs from the one the consent was given under  |
| Another configuration is resolved (e.g. another language or country)    | ✓                                                                                                          | ✓                                                                  |
| The configuration shows a Google Consent Mode step the consent never answered (saved before the step existed, or while its texts were missing) | ✓ | — |

Without **askNewConsent**, vendor-list or CMP-version changes never ask again. The choices on file are kept: the flow opens with them.

### Consent queries

| Property | Description |
| --- | --- |
| `isInitialized` | `true` once the SDK has finished loading its data. |
| `shouldDisplayConsents` | Whether the consent flow should be presented (`async`): no consent yet, an expired one (190 days), or a configuration with "ask for a new consent" on that changed since (a new vendor, or a new CMP version for TCF). |
| `axeptioToken` | The token identifying this user on the Axeptio backend. |
| `tcString` | The IAB TC string, also stored as `IABTCF_TCString` in `UserDefaults`. |
| `brandsVendorConsents` | Brands vendor consents, keyed by vendor name. |
| `tcfVendorConsents` | TCF vendor consents, keyed by vendor id. |
| `googleConsentMode` | The Google Consent Mode v2 signals of the stored consent (`async`), or `nil`: see [Google Consent Mode v2](#google-consent-mode-v2). |
| `getRemainingDaysForConsent(ttlDays:)` | Days before the consent expires (`async`): negative once expired, `ttlDays` (default 190) when there's none. Offline, counts from the last consent on the device. |

The vendor consents are saved on the device, so they're available before the SDK has loaded, and when it can't load (offline).

To react to changes as they happen, pass an `onConsentsUpdated` closure to `initialize` - it's called whenever the consent state on the device changes, with all the values above already up to date.

### Clearing consent data

`Axeptio.shared.clearConsentData()` forgets the user's choices on this device, `IABTCF_*` values included, and keeps `axeptioToken`. `shouldDisplayConsents` becomes `true`: `consentStatus` reports it once the SDK is initialized, and `onConsentsUpdated` and the event listeners are called - after `onGoogleConsentModeUpdate` with the four signals denied, when the loaded configuration has [Google Consent Mode](#google-consent-mode-v2) on. Use it for a "reset my choices" setting or on sign-out.

### SDK events

To get callbacks instead, register an `AxeptioEventListener`, as with the WebView SDK. Set only the closures you need; they run on the main actor:

```swift
let listener = AxeptioEventListener()
listener.onPopupClosedEvent = { /* the consent flow went away */ }
listener.onConsentsUpdated = { /* read the new values from Axeptio.shared */ }
listener.onError = { error in /* same errors as initialize's onError */ }
listener.onGoogleConsentModeUpdate = { consent in /* see Google Consent Mode v2 */ }
listener.onGppConsent = { event in /* see IAB GPP storage */ }
Axeptio.shared.setEventListener(listener)
// Later: Axeptio.shared.removeEventListener(listener)
```

`onPopupClosedEvent` fires once per presented consent flow, when it goes away: finished, dismissed early, or swiped down. That applies whether the flow was shown with `makeConsentFlow`, `presentConsentFlow` or `RootView`.

### Google Consent Mode v2

When your Axeptio configuration has Google Consent Mode on, the SDK reports the user's four Consent Mode v2 signals - `analytics_storage`, `ad_storage`, `ad_user_data` and `ad_personalization` - so you can forward them to Google Analytics for Firebase. The SDK doesn't depend on Firebase: you make the `setConsent` call.

Consent Mode is on for a Brands configuration whose Consent Mode step is displayed, and for a TCF configuration that has a Consent Mode block. The signals:

- **Brands:** the consent screens show the configuration's Consent Mode step, as the web CMP does: a "Data Sharing with Google" card on the purposes screen and, in "Let me choose", a section with one switch per signal and a "?" link to Google's policy, both first or last as the back office places them. "Accept all" grants the four signals, "Refuse all" denies them, and saved choices send each switch's signal. The step's texts come from the Axeptio API: while a configuration has none, the step isn't shown, "Accept all" grants the four signals and any other choice denies them, and the SDK logs a warning. A consent saved without the step - by SDK 1.3.0 or earlier, or while its texts were missing - is asked again once the step can be shown; its signals hold until the user answers.
- **TCF:** derived from the purposes the user consented to, like Axeptio's web TCF CMP: `ad_storage` on purpose 1, `ad_user_data` on purposes 1 and 7, `ad_personalization` on purposes 3 and 4, and `analytics_storage` on purposes 1, 2, 3, 4, 6 and 9 and special feature 1. Legitimate interests grant nothing.

**1. Default to denied** in your app's `Info.plist`, so Firebase collects nothing before the user decides:

```xml
<key>GOOGLE_ANALYTICS_DEFAULT_ALLOW_ANALYTICS_STORAGE</key>
<false/>
<key>GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_STORAGE</key>
<false/>
<key>GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_USER_DATA</key>
<false/>
<key>GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_PERSONALIZATION_SIGNALS</key>
<false/>
```

**2. Forward each update** from your [event listener](#sdk-events). `GoogleConsentType` and `GoogleConsentStatus` raw values are Firebase's `ConsentType` and `ConsentStatus` ones:

```swift
listener.onGoogleConsentModeUpdate = { consent in
    var settings: [ConsentType: ConsentStatus] = [:]
    for (type, status) in consent.toMap() {
        settings[ConsentType(rawValue: type.rawValue)] = ConsentStatus(rawValue: status.rawValue)
    }
    Analytics.setConsent(settings)
}
```

`onGoogleConsentModeUpdate` runs on the main actor, only while the configuration has Consent Mode on:

- for a new choice, just before its `onConsentsUpdated` (TCF: once its `IABTCF_*` values are written);
- once per `initialize`, once the configuration is loaded: the valid stored consent's signals, else the four denied - no consent yet, an expired one, one the SDK asks again for, or a Brands consent saved by an SDK without Google Consent Mode, which has none. A Brands consent that the Consent Mode step asks again for keeps its signals until the user answers. Firebase keeps what you set across launches, and this keeps it in step with the stored consent, fail-closed;
- with the four signals denied when `clearConsentData()` clears the consent - also when none was stored: Firebase keeps the signals an earlier launch set, which the clear must withdraw.

It is never called twice in a row with the same signals: a first refusal after a launch that denied them reports nothing new. It isn't replayed to a listener set later: read the current signals with `await Axeptio.shared.googleConsentMode`, which is `nil` when no valid consent holds signals and when Consent Mode is off.

**TCF apps:** forward the signals too. With Consent Mode on, the SDK also sets `IABTCF_EnableAdvertiserConsentMode` to `1`, as the web TCF CMP does: as soon as the configuration is loaded, and removed again once a configuration has Consent Mode off. Google's Firebase documentation doesn't describe how the Analytics SDK reads a TC string; according to other CMPs' integration guides, that key lets Firebase infer the three `ad_*` signals from it, but never `analytics_storage`. Forwarding all four doesn't depend on either.

### IAB TCF storage (Publisher flow)

In the Publisher flow the SDK writes the standard IAB TCF v2 keys to `UserDefaults.standard`, where ad and analytics SDKs that support TCF read them automatically:

`IABTCF_TCString`, `IABTCF_CmpSdkID`, `IABTCF_CmpSdkVersion`, `IABTCF_PolicyVersion`, `IABTCF_PublisherCC`, `IABTCF_gdprApplies`, `IABTCF_PurposeOneTreatment`, `IABTCF_UseNonStandardTexts`, `IABTCF_VendorConsents`, `IABTCF_VendorLegitimateInterests`, `IABTCF_DisclosedVendors`, `IABTCF_PurposeConsents`, `IABTCF_PurposeLegitimateInterests`, `IABTCF_SpecialFeaturesOptIns`, and `IABTCF_EnableAdvertiserConsentMode` (`1`) when the configuration has Google Consent Mode on.

`clearConsentData()` removes them.

### IAB GPP storage (Brands flow)

For a Brands configuration with the GPP banner, each consent builds the US National (section 7) GPP string, the same as the web and Android SDKs. The SDK stores it in the IAB in-app keys of `UserDefaults.standard` (`IABGPP_HDR_GppString`, `IABGPP_HDR_Version`, `IABGPP_HDR_Sections`, `IABGPP_GppSID`, `IABGPP_7_String`), where your ad SDKs read it, and sends it with the consent. Before the first choice, the keys hold a "did not opt out" string. They are removed by `clearConsentData()` and for a configuration without GPP, TCF included.

`onGppConsent` reports each choice: `.given` when the user accepted everything, `.refused` otherwise, then `.updated` when it changed a stored choice. The event carries the string, the MSPA mode and the consent type:

```swift
listener.onGppConsent = { event in
    print(event.type, event.gppString, event.mspaMode, event.consentType)
}
```

## Analytics events

The SDK sends the same consent-flow events as the WebView and Android SDKs:

- `app:open`, `app:close`
- `cookies:loaded`, right after each `app:open`, with the session metadata (SDK and app versions, configuration name, subscription, configuration load time, Google Consent Mode settings)
- `cookies:open`, `cookies:close`
- `cookies:consent:accept`, `cookies:consent:reject`, `cookies:consent:partial`
- `cookies:vendors:toggle:on|off` and `cookies:vendors:toggleall:on|off`
- `cookies:googleconsenttypes:toggle:on|off` and `cookies:googleconsenttypes:toggleall:on|off`, on the Google Consent Mode step
- `cookies:consent:auto-accept` and `cookies:expiration:change` (after 1.4.1)
- `app:att:authorized|denied`: see [App Tracking Transparency](#app-tracking-transparency)

Every event carries the Axeptio user token. Events logged before the SDK first loads its configuration wait on the device and are sent with the token once it exists.

Every event also describes the configuration in use (identifier, name, language, consent and display modes, deployment date) and the visitor's geolocation (country and subdivision when the configuration was resolved by geolocation, whether the fallback configuration was served, and the device language). An event logged while the configuration loads is completed once it has loaded; if it can't be loaded, the event isn't sent.

The full events contract, including the events the server records itself, is in the [integration guide](https://github.com/axeptio/headless-cmp-client/blob/master/docs/guides/native-ios.md#events).

### App Tracking Transparency

The consent flow asks the user for App Tracking Transparency, so `NSUserTrackingUsageDescription` is required in your Info.plist (see [Requesting iOS permissions](#requesting-ios-permissions)). As in the WebView SDK, the answer gates analytics:

- Events are sent only once the user has authorized App Tracking Transparency.
- Until then, only the ATT answer itself (`app:att:authorized` or `app:att:denied`) is sent; the other events wait on the device, up to 500.
- If tracking is denied, those events are deleted.

## Handling errors

The `onError` closure you pass to `initialize` receives an `AxeptioError` whenever the SDK hits a problem during any flow - missing Info.plist keys, configuration issues, network failures. Every error is also logged to the Xcode console.

## Localization

The SDK is localized in **26 languages**: English plus Bulgarian, Croatian, Czech, Danish, Dutch, Estonian, Finnish, French, German, Greek, Hungarian, Irish, Italian, Latvian, Lithuanian, Maltese, Norwegian Bokmål, Polish, Portuguese (Portugal), Romanian, Russian, Slovak, Slovenian, Spanish, and Swedish.

> **Important:** iOS only shows a framework's localization for languages your **app** also supports. iOS resolves the whole process - the SDK included - to the best match between the device language and your **app's** supported localizations. If your app isn't localized for a language, the SDK falls back to English even though the translation is bundled.

## Network and data collected

The SDK's API requests go over HTTPS to `https://headless-api.axeptio.tech`, or `https://staging-api.axeptio.tech` when initialized with `environment: .staging`. The images shown on the consent screens (hero illustration, vendor and category icons) are downloaded separately, from whatever hosts your Axeptio configuration references.

| Purpose | What is sent |
| --- | --- |
| Configuration | Project ID, configuration ID, app version, device language; headers `X-Axeptio-Token`, `X-SDK-Version`, `X-App-Version`, `X-App-Domain` (app name as a slug, e.g. `demo-app`) |
| Consent records | The user's vendor choices, the Axeptio user token and configuration ID, the GPP string for a GPP configuration; header `X-App-Domain` |
| TCF | Vendor list and TC string encoding requests (Publisher flow) |
| Usage analytics | Consent-flow events (see [Analytics events](#analytics-events)) with timestamp, app name as a slug (e.g. `demo-app`) and bundle id, a WebView-like user agent built from the device model and iOS version (also the request's `User-Agent` header), the Axeptio user token, project and configuration IDs, and the vendor choices |

The Axeptio user token is a random identifier the SDK generates on first launch (16 characters `[0-9a-z]`) and keeps on the device; a token created by an earlier SDK version is kept. The SDK doesn't read the advertising identifier.

The SDK ships a privacy manifest (`PrivacyInfo.xcprivacy`) declaring product-interaction data collected for analytics, not linked to the user and not used for tracking.

## Migrating from the WebView SDK

This SDK replaces the legacy WebView SDK `AxeptioIOSSDK` ([axeptio-ios-sdk](https://github.com/axeptio/axeptio-ios-sdk)). Its last version, 2.5.2, is LTS; older versions are deprecated. The two are separate products: do not include both in the same app.

| WebView SDK (`AxeptioSDK`) | Native SDK (this repository) |
| --- | --- |
| `clearConsent()` | `clearConsentData()` |
| `getRemainingDaysForConsent()` | `await getRemainingDaysForConsent()`: negative once expired, 190 when there's no consent (the WebView SDK returned 0) |
| `setEventListener` / `removeEventListener` | Same names, with an `AxeptioEventListener` |
| `onPopupClosedEvent` | `onPopupClosedEvent` |
| `onError` (`String`) | `onError` (`AxeptioError`) |
| Consent saved | `onConsentsUpdated`, or `consentStatus` becoming `.ready(shouldDisplayConsents: false)` |
| `onGoogleConsentModeUpdate(GoogleConsentV2)` | `onGoogleConsentModeUpdate(GoogleConsentV2)` - same type name; `consent.toMap()` keys the signals by type. Firebase isn't called for you: see [Google Consent Mode v2](#google-consent-mode-v2) |
| `onConsentCleared`, `onConfigServed`, `onCookiesVersionChanged`, `onCMPRestored` | Not supported yet |

## Example App

For a complete integration - including permission requests, an event log of `consentStatus` and an `AxeptioEventListener`, and reading consent values - see the example app:

1. Clone this repository:
   ```sh
   git clone https://github.com/axeptio/native-ios-sdk.git
   ```
2. Open `Example/AxeptioSDKExample/AxeptioSDKExample.xcodeproj` in Xcode.
3. Select a simulator (or your device) and press **Run** (⌘R).

The example references the SDK as a local Swift package, so Xcode resolves it automatically - no extra setup required.

## Support

For integration questions, bug reports or feature requests, contact Axeptio support at
**support@axeptio.eu** or visit the [help centre](https://support.axeptio.eu). Release notes are on the
[releases page](https://github.com/axeptio/native-ios-sdk/releases). To report a security vulnerability, see [SECURITY.md](SECURITY.md).

## License

The Axeptio iOS SDK is distributed under Axeptio's licensing terms — see [LICENSE](LICENSE).
