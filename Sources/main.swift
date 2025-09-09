import AppKit
import Cocoa
import IOKit.pwr_mgt

final class AppDelegate: NSObject, NSApplicationDelegate {
	private var statusItem: NSStatusItem!
	private var menu: NSMenu!
	private var isArmed = false
	private var assertionID: IOPMAssertionID = 0
	private var globalMonitor: Any?
	private var localMonitorKey: Any?
	private var localMonitorMouse: Any?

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
			button.target = self
			button.action = #selector(toggle)
		}

		menu = NSMenu()
		menu.autoenablesItems = false
		let toggleItem = NSMenuItem(title: "Arm (Keep Awake Until Next Action)", action: #selector(toggle), keyEquivalent: "a")
		toggleItem.target = self
		menu.addItem(toggleItem)
		menu.addItem(NSMenuItem.separator())
		let quitItem = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
		quitItem.target = self
		menu.addItem(quitItem)
		statusItem.menu = menu
	}

	@objc private func toggle() {
		isArmed ? deactivate() : activate()
	}

	@objc private func quit() {
		NSApp.terminate(nil)
	}

	private func activate() {
		guard !isArmed else { return }
		isArmed = true
		updateMenuTitle()
		acquireNoSleepAssertion()
		installOneShotMonitors()
		if let button = statusItem.button {
			button.image = NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: "Armed")
			button.image?.isTemplate = true
		}
	}

	private func deactivate() {
		guard isArmed else { return }
		isArmed = false
		updateMenuTitle()
		releaseNoSleepAssertion()
		removeMonitors()
		if let button = statusItem.button {
			button.image = NSImage(systemSymbolName: "moon.zzz", accessibilityDescription: "Disarmed")
			button.image?.isTemplate = true
		}
	}

	private func updateMenuTitle() {
		menu.item(at: 0)?.title = isArmed ? "Disarm" : "Arm (Keep Awake Until Next Action)"
	}

	private func acquireNoSleepAssertion() {
		let reasonForActivity = "Keep Mac awake until next user action" as CFString
		let result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), reasonForActivity, &assertionID)
		if result != kIOReturnSuccess {
			assertionID = 0
		}
	}

	private func releaseNoSleepAssertion() {
		if assertionID != 0 {
			IOPMAssertionRelease(assertionID)
			assertionID = 0
		}
	}

	private func installOneShotMonitors() {
		removeMonitors()
		localMonitorKey = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
			self?.userActivityDetected()
			return event
		}
		localMonitorMouse = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .mouseMoved, .otherMouseDown, .scrollWheel]) { [weak self] event in
			self?.userActivityDetected()
			return event
		}
		globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .rightMouseDown, .keyDown, .flagsChanged, .otherMouseDown, .scrollWheel]) { [weak self] _ in
			self?.userActivityDetected()
		}
	}

	private func removeMonitors() {
		if let gm = globalMonitor { NSEvent.removeMonitor(gm); globalMonitor = nil }
		if let lmK = localMonitorKey { NSEvent.removeMonitor(lmK); localMonitorKey = nil }
		if let lmM = localMonitorMouse { NSEvent.removeMonitor(lmM); localMonitorMouse = nil }
	}

	private func userActivityDetected() {
		if isArmed {
			deactivate()
			lockScreen()
		}
	}

	private func lockScreen() {
		let script = "tell application \"System Events\" to keystroke \"q\" using {control down, command down}"
		let appleScript = NSAppleScript(source: script)
		var error: NSDictionary?
		_ = appleScript?.executeAndReturnError(&error)
	}
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
