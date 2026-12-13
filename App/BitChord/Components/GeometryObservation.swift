import SwiftUI

/// A SwiftUI geometry observer that works with the app's iOS 17 deployment target.
/// `View.onGeometryChange` was introduced in iOS 18, so this uses preferences instead.
private struct GeometryObservationValues<Value: Equatable>: PreferenceKey {
    static var defaultValue: [UUID: Value] { [:] }

    static func reduce(value: inout [UUID: Value], nextValue: () -> [UUID: Value]) {
        value.merge(nextValue()) { _, latest in latest }
    }
}

private struct GeometryObservation<Value: Equatable>: ViewModifier {
    let transform: (GeometryProxy) -> Value
    let action: (Value) -> Void

    @State private var observerID = UUID()
    @State private var lastValue: Value?

    func body(content: Content) -> some View {
        content
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: GeometryObservationValues<Value>.self,
                        value: [observerID: transform(proxy)]
                    )
                }
            }
            .onPreferenceChange(GeometryObservationValues<Value>.self) { values in
                guard let value = values[observerID], value != lastValue else { return }
                lastValue = value
                action(value)
            }
    }
}

extension View {
    /// Reports the transformed geometry when it first appears and whenever it changes.
    func observeGeometryChange<Value: Equatable>(
        of transform: @escaping (GeometryProxy) -> Value,
        action: @escaping (Value) -> Void
    ) -> some View {
        modifier(GeometryObservation(transform: transform, action: action))
    }
}
