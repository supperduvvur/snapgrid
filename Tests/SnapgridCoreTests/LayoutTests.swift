import CoreGraphics
import Testing
@testable import SnapgridCore

// A 1440x875 usable area sitting below a 25pt menu bar.
private let screen = CGRect(x: 0, y: 25, width: 1440, height: 875)
private let window = CGRect(x: 100, y: 100, width: 800, height: 600)

@Test func halves() {
    #expect(Layout.targetRect(for: .leftHalf, window: window, screen: screen) == CGRect(x: 0, y: 25, width: 720, height: 875))
    #expect(Layout.targetRect(for: .rightHalf, window: window, screen: screen) == CGRect(x: 720, y: 25, width: 720, height: 875))
    #expect(Layout.targetRect(for: .bottomHalf, window: window, screen: screen) == CGRect(x: 0, y: 463, width: 1440, height: 437))
}

@Test func halvesCycleThroughTwoThirdsAndOneThird() {
    let half = Layout.targetRect(for: .leftHalf, window: window, screen: screen)!
    let twoThirds = Layout.targetRect(for: .leftHalf, window: half, screen: screen)!
    let oneThird = Layout.targetRect(for: .leftHalf, window: twoThirds, screen: screen)!
    let back = Layout.targetRect(for: .leftHalf, window: oneThird, screen: screen)!
    #expect(twoThirds.width == 960)
    #expect(oneThird.width == 480)
    #expect(back == half)
    // Drag-snapping never cycles.
    #expect(Layout.targetRect(for: .leftHalf, window: half, screen: screen, allowCycling: false) == half)
}

@Test func quartersAndThirds() {
    #expect(Layout.targetRect(for: .bottomRight, window: window, screen: screen) == CGRect(x: 720, y: 463, width: 720, height: 437))
    #expect(Layout.targetRect(for: .centerThird, window: window, screen: screen) == CGRect(x: 480, y: 25, width: 480, height: 875))
    let portrait = CGRect(x: 0, y: 0, width: 1080, height: 1920)
    #expect(Layout.targetRect(for: .firstThird, window: window, screen: portrait) == CGRect(x: 0, y: 0, width: 1080, height: 640))
}

@Test func gapsAreEvenAtEdgesAndBetweenTiles() {
    let left = Layout.targetRect(for: .leftHalf, window: window, screen: screen, gap: 10)!
    let right = Layout.targetRect(for: .rightHalf, window: window, screen: screen, gap: 10)!
    #expect(left.minX == 10)
    #expect(left.minY == 35)
    #expect(right.minX - left.maxX == 10)
    #expect(screen.maxX - right.maxX == 10)
}

@Test func centerLargerSmaller() {
    #expect(Layout.targetRect(for: .center, window: window, screen: screen) == CGRect(x: 320, y: 163, width: 800, height: 600))
    #expect(Layout.targetRect(for: .larger, window: window, screen: screen) == CGRect(x: 70, y: 70, width: 860, height: 660))
    #expect(Layout.targetRect(for: .smaller, window: window, screen: screen) == CGRect(x: 130, y: 130, width: 740, height: 540))
    let full = Layout.targetRect(for: .maximize, window: window, screen: screen)!
    #expect(Layout.targetRect(for: .larger, window: full, screen: screen) == full)
}

@Test func moveBetweenDisplaysKeepsProportions() {
    let external = CGRect(x: 1440, y: 0, width: 2560, height: 1415)
    let half = Layout.targetRect(for: .leftHalf, window: window, screen: screen)!
    let moved = Layout.move(half, from: screen, to: external)
    #expect(moved == CGRect(x: 1440, y: 0, width: 1280, height: 1415))
}

@Test func actionsWithoutGeometryReturnNil() {
    for action in [WindowAction.restore, .nextDisplay, .previousDisplay] {
        #expect(Layout.targetRect(for: action, window: window, screen: screen) == nil)
    }
}
