import Foundation

@main
struct Dump {
    static func main() throws {
        let index = UsageIndex.local()
        let snapshot = index.scan()
        let data = try JSONEncoder().encode(snapshot)
        if CommandLine.arguments.contains("--summary") {
            var totals = Tokens()
            var models = [String:Int](), kinds = [String:Int]()
            var projects = Set<String>(), days = Set<String>()
            for s in snapshot.sessions {
                projects.insert(s.project)
                kinds[s.kind, default: 0] += 1
                for r in s.rows {
                    models[r.model,default: 0] += r.tokens.total
                    days.insert(r.day)
                    totals.add(r.tokens)
                }
            }
            print(snapshot.today, snapshot.updated, snapshot.zone, "sessions", snapshot.sessions.count,
                  "days", days.count, "projects", projects.count, "forks", snapshot.forks,
                  "removed", snapshot.excluded, "skips", snapshot.skipped, "invalid", snapshot.malformed,
                  "cacheError", snapshot.cacheError)
            print(totals.total, totals, models, kinds)
        } else {
            FileHandle.standardOutput.write(data)
        }
    }
}
