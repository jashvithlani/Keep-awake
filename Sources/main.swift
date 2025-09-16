import AppKit
import Cocoa
import IOKit.pwr_mgt
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
	private var statusItem: NSStatusItem!
	private var menu: NSMenu!
	private var isArmed = false
	private var displayAssertionID: IOPMAssertionID = 0
	private var systemAssertionID: IOPMAssertionID = 0
	private var globalMonitor: Any?
	private var armedAt: Date?
	private var isMenuOpen = false
	private let ignoreWindowAfterArming: TimeInterval = 1.0

	func applicationDidFinishLaunching(_ notification: Notification) {
		setupStatusItem()
	}

	func applicationWillTerminate(_ notification: Notification) {
		deactivate()
	}

	private func setupStatusItem() {
		statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
		if let button = statusItem.button {
			button.image = NSImage(systemSymbolName: "moon.zzz", accessibilityDescription: "Stay Awake One Shot")
			button.image?.isTemplate = true
		}

		menu = NSMenu()
		menu.autoenablesItems = false
		menu.delegate = self
		let toggleItem = NSMenuItem(title: "Arm (Keep Awake Until Next Action)", action: #selector(toggle), keyEquivalent: "a")
		toggleItem.target = self
		menu.addItem(toggleItem)
		let lockNowItem = NSMenuItem(title: "Lock Now", action: #selector(lockNow), keyEquivalent: "l")
		lockNowItem.target = self
		menu.addItem(lockNowItem)
		menu.addItem(NSMenuItem.separator())
		let accessItem = NSMenuItem(title: "Open Accessibility Settings", action: #selector(openAccessibilitySettings), keyEquivalent: "")
		accessItem.target = self
		menu.addItem(accessItem)
		menu.addItem(NSMenuItem.separator())
		let quitItem = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
		quitItem.target = self
		menu.addItem(quitItem)
		statusItem.menu = menu
	}

	func menuWillOpen(_ menu: NSMenu) {
		isMenuOpen = true
	}

	func menuDidClose(_ menu: NSMenu) {
		isMenuOpen = false
	}

	@objc private func toggle() {
		isArmed ? deactivate() : activate()
	}

	@objc private func lockNow() {
		if lockScreen() {
			deactivate()
		}
	}

	@objc private func openAccessibilitySettings() {
		if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
			NSWorkspace.shared.open(url)
		}
	}

	@objc private func quit() {
		NSApp.terminate(nil)
	}

	private func activate() {
		guard !isArmed else { return }
		isArmed = true
		armedAt = Date()
		updateMenuTitle()
		acquireNoSleepAssertions()
		installOneShotMonitor()
		if let button = statusItem.button {
			button.image = NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: "Armed")
			button.image?.isTemplate = true
		}
		_ = AXIsProcessTrusted() // Silent check only; no prompting
		print("[StayAwakeOneShot] Armed")
	}

	private func deactivate() {
		guard isArmed else { return }
		isArmed = false
		updateMenuTitle()
		releaseNoSleepAssertions()
		removeMonitor()
		if let button = statusItem.button {
			button.image = NSImage(systemSymbolName: "moon.zzz", accessibilityDescription: "Disarmed")
			button.image?.isTemplate = true
		}
		print("[StayAwakeOneShot] Disarmed")
	}

	private func updateMenuTitle() {
		menu.item(at: 0)?.title = isArmed ? "Disarm" : "Arm (Keep Awake Until Next Action)"
	}

	private func acquireNoSleepAssertions() {
		let reason = "Keep Mac awake until next user action" as CFString
		var res = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), reason, &displayAssertionID)
		if res != kIOReturnSuccess { displayAssertionID = 0 }
		res = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), reason, &systemAssertionID)
		if res != kIOReturnSuccess { systemAssertionID = 0 }
		print("[StayAwakeOneShot] Assertions display=\(displayAssertionID) system=\(systemAssertionID)")
	}

	private func releaseNoSleepAssertions() {
		if displayAssertionID != 0 { IOPMAssertionRelease(displayAssertionID); displayAssertionID = 0 }
		if systemAssertionID != 0 { IOPMAssertionRelease(systemAssertionID); systemAssertionID = 0 }
	}

	private func installOneShotMonitor() {
		removeMonitor()
		globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .keyDown, .flagsChanged]) { [weak self] _ in
			self?.userActivityDetected()
		}
	}

	private func removeMonitor() {
		if let gm = globalMonitor { NSEvent.removeMonitor(gm); globalMonitor = nil }
	}

	private func userActivityDetected() {
		guard isArmed else { return }
		if isMenuOpen { return }
		if let start = armedAt, Date().timeIntervalSince(start) < ignoreWindowAfterArming {
			return
		}
		print("[StayAwakeOneShot] User activity detected – locking")
		if lockScreen() {
			deactivate()
		} else {
			print("[StayAwakeOneShot] Lock failed – staying armed")
		}
	}

	private func runTask(_ launchPath: String, _ args: [String]) -> Bool {
		let task = Process()
		task.launchPath = launchPath
		task.arguments = args
		let pipe = Pipe()
		task.standardError = pipe
		do {
			try task.run()
			return true
		} catch {
			return false
		}
	}

	private func lockScreen() -> Bool {
		let cgPaths = [
			"/System/Library/CoreServices/Menu Extras/User.menu/Contents/Resources/CGSession",
			"/System/Library/CoreServices/CGSession"
		]
		for p in cgPaths {
			if FileManager.default.isExecutableFile(atPath: p) {
				if runTask(p, ["-suspend"]) { return true }
			}
		}
		if runTask("/usr/bin/pmset", ["displaysleepnow"]) { return true }
		// Only consider AppleScript keystroke successful if Accessibility is granted
		if AXIsProcessTrusted() {
			let script = "tell application \"System Events\" to keystroke \"q\" using {control down, command down}"
			let appleScript = NSAppleScript(source: script)
			var error: NSDictionary?
			_ = appleScript?.executeAndReturnError(&error)
			if let e = error { print("[StayAwakeOneShot] AppleScript error: \(e)"); return false }
			return true
		}
		return false
	}
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
