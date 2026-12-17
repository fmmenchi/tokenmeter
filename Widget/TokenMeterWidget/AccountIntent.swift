import AppIntents
import TokenMeterCore
import WidgetKit

/// An account a widget can show: a card of the panel, named by its id and title (ADR 0018).
struct AccountEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Account"
    static let defaultQuery = AccountQuery()

    let id: String
    let title: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }
}

/// The accounts on offer are the cards of the snapshot the widget reads: the panel's, in its order, a hidden one left out.
struct AccountQuery: EntityQuery {
    func entities(for identifiers: [AccountEntity.ID]) async throws -> [AccountEntity] {
        accounts().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [AccountEntity] { accounts() }

    private func accounts() -> [AccountEntity] {
        (SnapshotStore.appGroupStore()?.read()?.providers ?? []).map { AccountEntity(id: $0.provider.rawValue, title: $0.title) }
    }
}

/// A group of models of the chosen account, for a card whose windows are of groups (ADR 0022): named by the group's name.
struct GroupEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Group"
    static let defaultQuery = GroupQuery()

    let id: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(id)") }
}

/// The groups on offer are those of the account chosen above, in the card's order; none for a card without groups.
struct GroupQuery: EntityQuery {
    @IntentParameterDependency<ChooseAccountIntent>(\.$account) var chosen

    func entities(for identifiers: [GroupEntity.ID]) async throws -> [GroupEntity] {
        groups().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [GroupEntity] { groups() }

    private func groups() -> [GroupEntity] {
        guard let snapshot = SnapshotStore.appGroupStore()?.read(),
              let card = WidgetGauges.card(withID: chosen?.account.id, in: snapshot) else { return [] }
        return WidgetGauges.groups(of: card).map { GroupEntity(id: $0) }
    }
}

/// What the person sets with Edit on a widget: the account it shows, and for a card with groups of models the group (ADR
/// 0022). None set, the widget shows the first card and its first group.
struct ChooseAccountIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Account"
    static let description = IntentDescription("The account this widget shows, and its group of models when it has several.")

    @Parameter(title: "Account")
    var account: AccountEntity?

    @Parameter(title: "Group")
    var group: GroupEntity?
}
