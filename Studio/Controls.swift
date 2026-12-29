import AppKit
import GameController

enum PadInput { case left, right, up, down, play }

extension Panel {
  func navigate(_ key: PadInput) {
    switch key {
    case .left, .up: pick((choice + 2) % 3)
    case .right, .down: pick((choice + 1) % 3)
    case .play: launch()
    }
  }

  func connectPads() {
    for pad in GCController.controllers() {
      if let gamepad = pad.extendedGamepad {
        bind(gamepad.dpad, gamepad.buttonA, gamepad.buttonX)
      } else if let micro = pad.microGamepad {
        bind(micro.dpad, micro.buttonA, micro.buttonX)
      }
    }
    refresh()
  }

  private func bind(
    _ dpad: GCControllerDirectionPad, _ a: GCControllerButtonInput, _ x: GCControllerButtonInput
  ) {
    let map: [(GCControllerButtonInput, PadInput)] = [
      (dpad.left, .left), (dpad.right, .right),
      (dpad.up, .up), (dpad.down, .down), (a, .play),
    ]
    for (button, command) in map {
      button.pressedChangedHandler = { [weak self] _, _, pressed in
        guard pressed else { return }
        DispatchQueue.main.async {
          guard let s = self, s.window?.isKeyWindow == true, s.window?.attachedSheet == nil,
            NSApp.isActive, NSApp.modalWindow == nil, !s.opening
          else { return }
          s.navigate(command)
        }
      }
    }
  }
}
