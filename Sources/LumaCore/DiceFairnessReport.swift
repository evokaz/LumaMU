import Foundation

public struct DiceFairnessReport: Sendable, Equatable {
    public var rollCount: Int
    public var counts: [Int]
    public var average: Double

    public init(rollCount: Int, counts: [Int], average: Double) {
        self.rollCount = rollCount
        self.counts = counts
        self.average = average
    }

    public static func run(rollCount: Int = 1_000_000, seed: UInt64 = 0xB317) -> Self {
        let count = max(1, rollCount)
        var state = seed
        var sides = Array(repeating: 0, count: 6)
        var total = 0
        for _ in 0..<count {
            state = state &* 2862933555777941757 &+ 3037000493
            let side = Int((state >> 32) % 6)
            sides[side] += 1
            total += side + 1
        }
        return .init(rollCount: count, counts: sides, average: Double(total) / Double(count))
    }

    public var displayText: String {
        let expected = Double(rollCount) / 6
        let sides = counts.enumerated().map { index, count in
            "Side \(index + 1) odds: \(String(format: "%.5f", Double(count) / expected))"
        }
        return (["Die fairness test, for \(rollCount) rolls:"] + sides + [
            "Average of all rolls: \(String(format: "%.5f", average))",
        ]).joined(separator: "\n")
    }
}
