import Foundation

await runCleanupChecks()
await MainActor.run { runStoreChecks() }

print("\(checkCount - checkFailures)/\(checkCount) checks passed")
exit(checkFailures == 0 ? 0 : 1)
