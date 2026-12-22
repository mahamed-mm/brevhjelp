import Foundation
import Testing

@testable import Brevhjelp

struct EndpointTests {
  @Test func debugEndpointIsLoopback() {
    #expect(AppEndpoint.url(from: Bundle.main.infoDictionary ?? [:])?.host() == "127.0.0.1")
  }

  @Test func emptyEndpointIsNil() {
    #expect(AppEndpoint.url(from: ["BHExplainEndpoint": ""]) == nil)
  }

  @Test func missingEndpointIsNil() {
    #expect(AppEndpoint.url(from: [:]) == nil)
  }
}
