import ObjectiveC
import UIKit

/// What scenes answer when they are asked for their state, for as long as `body` runs. A test cannot
/// put its scene in another one. The scene keeps its class, because the system watches its
/// properties. Use it in suites that are `.serialized`.
@MainActor func withSceneState<Result>(
  _ state: UIScene.ActivationState, _ body: () async throws -> Result
) async rethrows -> Result {
  let getter = class_getInstanceMethod(
    UIScene.self, #selector(getter: UIScene.activationState))!
  let answer: @convention(block) (UIScene) -> Int = { _ in state.rawValue }
  let own = method_setImplementation(getter, imp_implementationWithBlock(answer))
  defer { imp_removeBlock(method_setImplementation(getter, own)) }
  return try await body()
}
