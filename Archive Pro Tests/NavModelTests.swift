import Foundation
import Testing
@testable import Archive_Pro

struct NavModelTests {
    @Test
    func startsAtHome() {
        #expect(NavModel().selectedCategory == .home)
    }
    
    @Test
    func restoresHomeWhenNothingWasSelected() throws {
        let data = try JSONEncoder().encode(NavModel(selectedCategory: nil))
        #expect(try JSONDecoder().decode(NavModel.self, from: data).selectedCategory == .home)
    }
    
    @Test
    func restoresSelection() throws {
        let data = try JSONEncoder().encode(NavModel(selectedCategory: .about))
        #expect(try JSONDecoder().decode(NavModel.self, from: data).selectedCategory == .about)
    }
}
