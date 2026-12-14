import Testing
@testable import YabaiUI

struct AppSkeletonTest {
    private let period = AppSkeletonDefaults.periodMillis
    @Test func `the pulse starts and ends each period fully opaque`() {
        for time in [0, period, 5 * period] { #expect(abs(skeletonPulseAlpha(time) - 1) < 0.0001) }
    }
    @Test func `the pulse is faintest halfway through a period`() {
        #expect(abs(skeletonPulseAlpha(period / 2) - AppSkeletonDefaults.minAlpha) < 0.0001)
    }
    @Test func `the pulse goes down and comes back the same way`() {
        let quarter = period / 4
        #expect(abs(skeletonPulseAlpha(quarter) - skeletonPulseAlpha(period - quarter)) < 0.0001)
        #expect(skeletonPulseAlpha(quarter) < 1)
        #expect(skeletonPulseAlpha(quarter) > AppSkeletonDefaults.minAlpha)
    }
    @Test func `placeholders read the same clock so any two at the same time agree`() {
        let now: Int64 = 123_456_789
        #expect(abs(skeletonPulseAlpha(now) - skeletonPulseAlpha(now + 7 * period)) < 0.0001)
    }
}
