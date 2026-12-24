import Foundation

/// Marcador de una liga de Sleeper. Nunca devuelve `.halted`: su API no pide sesión y todo fallo se lanza.
public actor SleeperScoreSource: ScoreSource {
    private struct SlowData {
        let week: Int
        let rosters: [Roster]
        let leagueUsers: [LeagueUser]
        let players: [String: Player]
        let fetchedAt: Date
    }

    private let api: any SleeperAPI
    private let leagueId: String
    private let userId: String
    private let resolver: any MatchupResolving
    private let players: @Sendable () async throws -> [String: Player]
    private let clock: any PollingClock

    private var slow: SlowData?

    /// - Parameter players: normalmente `{ try await cache.players(using: api) }` (FN-006: máx. 1 descarga al día).
    public init(
        api: any SleeperAPI,
        leagueId: String,
        userId: String,
        resolver: any MatchupResolving,
        players: @escaping @Sendable () async throws -> [String: Player],
        clock: any PollingClock = SystemPollingClock()
    ) {
        self.api = api
        self.leagueId = leagueId
        self.userId = userId
        self.resolver = resolver
        self.players = players
        self.clock = clock
    }

    /// Semana, rosters, usuarios y jugadores cambian despacio: se piden cada 30 min, no en cada tick.
    public func prepare() async throws -> ScorePreparation {
        if let slow, clock.now().timeIntervalSince(slow.fetchedAt) < PollingPolicy.slowRefreshInterval.timeInterval {
            return .ready(week: slow.week)
        }
        return .ready(week: try await loadSlowData().week)
    }

    public func fetch(week: Int, teamStates: [String: TeamPlayState]) async throws -> ScoreFetchOutcome {
        // Sin mirar la antigüedad: si los 30 min vencen durante la espera del turno, se renuevan en el ciclo siguiente.
        let data: SlowData
        if let slow { data = slow } else { data = try await loadSlowData() }
        let matchups = try await api.matchups(leagueId: leagueId, week: week)
        let input = MatchupInput(
            week: week, userId: userId, rosters: data.rosters, leagueUsers: data.leagueUsers,
            matchups: matchups, players: data.players, teamStates: teamStates)
        guard let resolved = try resolver.resolve(input) else { return .noMatchup(week: week) }
        return .snapshot(resolved)
    }

    private func loadSlowData() async throws -> SlowData {
        let now = clock.now()
        let state = try await api.nflState()
        let rosters = try await api.rosters(leagueId: leagueId)
        let leagueUsers = try await api.leagueUsers(leagueId: leagueId)
        let players = try await players()
        let data = SlowData(
            week: state.week, rosters: rosters, leagueUsers: leagueUsers, players: players, fetchedAt: now)
        slow = data
        return data
    }
}
