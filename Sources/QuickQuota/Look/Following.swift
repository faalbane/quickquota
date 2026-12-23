import Observation

/// Runs a piece of drawing now, and again whenever something it has looked at changes. This is what SwiftUI
/// does by itself, for the parts of the app that are not SwiftUI.
@MainActor
func follow(_ draw: @escaping @MainActor () -> Void) {
    withObservationTracking(draw) {
        Task { @MainActor in follow(draw) }
    }
}
