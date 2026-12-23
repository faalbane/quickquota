/// What the buttons in the card do.
struct CardActions {
    let refresh: @MainActor () -> Void
    let retry: @MainActor (Provider) -> Void
    let signIn: @MainActor (Tool) -> Void
    let openSettings: @MainActor () -> Void
    let showMenu: @MainActor () -> Void
}
