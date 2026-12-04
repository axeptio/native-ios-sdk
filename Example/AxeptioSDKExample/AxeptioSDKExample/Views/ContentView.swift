import AxeptioSDK
import FamilyControls
import HealthKit
import Photos
import SwiftUI

struct ContentView: View {
    @AppStorage("configuration")
    private var configuration: ConfigurationData = .default

    // test: SIM-082 sets it to open a flow while ATT is still unanswered.
    @AppStorage("skipConsentAutoPresentation")
    private var skipConsentAutoPresentation = false

    @State private var showConfigurationModal = false
    @State private var sdkEntryPoint: RootEntryPointType?
    @State private var eventLog = EventLog()
    @State private var remainingDays: Int?
    @State private var vendorsSummary = ""
    @State private var googleConsentMode = ""
    @State private var gppString = ""

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Example App")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(
                            action: { showConfigurationModal = true },
                            label: { Image(systemName: "gearshape") }
                        )
                    }
                }
                .task {
                    // Listening starts before initialize, which reports some errors right away.
                    eventLog.startListening()
                    defer { eventLog.stopListening() }
                    async let statuses: Void = eventLog.followConsentStatus()

                    await initializeSDK()

                    if !skipConsentAutoPresentation, await Axeptio.shared.shouldDisplayConsents {
                        sdkEntryPoint = .cookieAndAttOnly
                    }
                    await refreshConsentValues()

                    await statuses
                }
                .onChange(of: configuration) {
                    Task {
                        await initializeSDK()
                        await refreshConsentValues()
                    }
                }
        }
        .fullScreenCover(item: $sdkEntryPoint, onDismiss: { Task { await refreshConsentValues() } }) {
            RootView(entryPoint: $0)
        }
        .sheet(isPresented: $showConfigurationModal) {
            ConfigurationView(currentConfiguration: configuration) {
                configuration = $0
            }
        }
    }

    private var content: some View {
        List {
            Section {
                getCell(for: .openMainFlow)
                getCell(for: .openCookieFlow)
                getCell(for: .openPermissionsFlow)
                getCell(for: .openCookieChoicesOnly)
            } header: {
                Text("Flows")
            }

            Section {
                LabeledContent("Days before consent expires", value: remainingDays.map { "\($0) days" } ?? "…")
                LabeledContent("Vendors", value: vendorsSummary)
                LabeledContent("Google Consent Mode", value: googleConsentMode)
                LabeledContent("GPP string", value: gppString)
                Button("Clear consent data", role: .destructive) {
                    Axeptio.shared.clearConsentData()
                    Task { await refreshConsentValues() }
                }
            } header: {
                Text("Consent")
            }

            Section {
                EventLogView(log: eventLog)
            } header: {
                Text("Events")
            }
        }
        .listStyle(.plain)
    }

    private func getCell(for type: ActionType) -> some View {
        ActionCellView(
            type: type,
            didTapCell: { sdkEntryPoint = type.entryPoint }
        )
    }

    /// Re-reads the consent values; they're saved on the device, so they show even when loading
    /// failed (offline).
    private func refreshConsentValues() async {
        remainingDays = await Axeptio.shared.getRemainingDaysForConsent()

        let consents = Axeptio.shared.brandsVendorConsents.isEmpty
            ? Axeptio.shared.tcfVendorConsents
            : Axeptio.shared.brandsVendorConsents
        let accepted = consents.values.filter { $0 }.count

        vendorsSummary = switch accepted {
        case _ where consents.isEmpty: "No consent saved"
        case consents.count: "All accepted"
        case 0: "None accepted"
        default: "\(accepted) of \(consents.count) accepted"
        }

        googleConsentMode = await Axeptio.shared.googleConsentMode.map(EventLog.describe) ?? "none"
        gppString = UserDefaults.standard.string(forKey: "IABGPP_HDR_GppString") ?? "none"
    }

    private func initializeSDK() async {
        await Axeptio.shared.initialize(
            with: configuration.localConfiguration,
            permissions: [
                .init(
                    type: .notifications(options: [.alert, .badge, .sound]),
                    description: "In order to improve your experience, we need to count and measure events on this website."
                ),
                .init(
                    type: .camera,
                    description: "Our mission is to help you have the most delightful experience while browsing our pages."
                ),
                .init(
                    type: .microphone,
                    description: "Any website can lag or crash. To limit these kinds of incidents, we would like to load third-party scripts that enable us to monitor performances and errors occurring during your visit."
                ),
                .init(
                    type: .location,
                    title: "Nearby places",
                    description: "CRM are tools used by our team to handle lead qualification and customer relationship management. With the help of these tools, we're able to keep track of our prospects precisely and effectively."
                ),
                .init(
                    type: .contacts,
                    description: "Reads and saves contacts to suggest friends, auto-fill details, and enable in-app messaging."
                ),
                .init(
                    type: .photoLibrary(accessLevel: .readWrite),
                    description: "Accesses your photos and videos to save and let you share media."
                ),
                .init(
                    type: .calendar(accessLevel: .full),
                    description: "Reads your calendar to help with scheduling, check your availability, and create new meetings."
                ),
                .init(
                    type: .bluetooth,
                    description: "Detects and connects to nearby Bluetooth devices and accessories."
                ),
                .init(
                    type: .fitness,
                    description: "Detects when you're walking, running, or cycling to track workouts automatically."
                ),
                .init(
                    type: .health(
                        read: [
                            .category(.appetiteChanges),
                            .quantity(.appleExerciseTime),
                            .quantity(.appleMoveTime),
                            .workout,
                            .characteristic(.bloodType),
                            .clinical(.allergyRecord)
                        ],
                        share: [
                            .category(.acne),
                            .quantity(.flightsClimbed),
                            .category(.bladderIncontinence),
                            .workout
                        ]
                    ),
                    description: "Reads and stores health data like steps, heart rate, and sleep to track your wellbeing."
                ),
                .init(
                    type: .familyControls(member: .individual),
                    description: "Accesses your screen time usage to help you manage your digital habits."
                )
            ],
            onConsentsUpdated: nil,
            onError: { _ in }
        )
    }
}

#Preview {
    ContentView()
}
