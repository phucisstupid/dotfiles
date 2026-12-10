ObjC.import("AppKit");
ObjC.import("ApplicationServices");

function open(args) {
  const task = $.NSTask.alloc.init;
  task.executableURL = $.NSURL.fileURLWithPath("/usr/bin/open");
  task.arguments = args;
  const error = Ref();
  if (!task.launchAndReturnError(error)) {
    throw new Error(ObjC.unwrap(error[0].localizedDescription));
  }
  task.waitUntilExit;
  if (task.terminationStatus !== 0) throw new Error("Could not open app");
}

function attribute(element, name) {
  const value = Ref();
  if ($.AXUIElementCopyAttributeValue(element, name, value) === 0) {
    return ObjC.castRefToObject(value[0]);
  }
}

function findNewWindow(element) {
  const key = ObjC.unwrap(attribute(element, "AXMenuItemCmdChar"));
  // In an Accessibility menu, modifier mask 0 means Command only.
  if (key && key.toLowerCase() === "n" &&
      ObjC.unwrap(attribute(element, "AXMenuItemCmdModifiers")) === 0 &&
      ObjC.unwrap(attribute(element, "AXEnabled"))) return element;

  const children = attribute(element, "AXChildren");
  if (children) {
    for (let i = 0; i < children.count; i++) {
      const item = findNewWindow(children.objectAtIndex(i));
      if (item) return item;
    }
  }
}

function run(args) {
  const [terminal] = args;
  const workspace = $.NSWorkspace.sharedWorkspace;
  let path;
  if (terminal === undefined) {
    const https = $.NSURL.URLWithString("https://example.com");
    path = ObjC.unwrap(workspace.URLForApplicationToOpenURL(https).path);
    if (!path) throw new Error("No default web browser found");
  } else {
    path = terminal.startsWith("/") ? terminal : ObjC.unwrap(workspace.fullPathForApplication(terminal));
    if (!path) throw new Error("App not found: " + terminal);
  }
  const id = ObjC.unwrap($.NSBundle.bundleWithPath(path).bundleIdentifier);
  if (!id) throw new Error("App has no bundle identifier: " + path);

  // Helium forwards the new-window request to its running process.
  if (terminal === undefined && id === "net.imput.helium") {
    open(["-n", "-a", path, "--args", "--new-window"]);
    return;
  }

  const app = $.NSRunningApplication.runningApplicationsWithBundleIdentifier(id).firstObject;
  if (app.isNil()) {
    // Let normal startup open the first window.
    open(["-a", path]);
    return;
  }

  const options = $.NSDictionary.dictionaryWithObjectForKey($(true), "AXTrustedCheckOptionPrompt");
  if (!$.AXIsProcessTrustedWithOptions(options)) {
    throw new Error("Allow Accessibility access to open a new window in " + path);
  }
  const target = $.AXUIElementCreateApplication(app.processIdentifier);
  const menu = attribute(target, "AXMenuBar");
  const item = menu && findNewWindow(menu);
  if (!item) throw new Error("No enabled Command-N menu item in " + path);
  if ($.AXUIElementPerformAction(item, "AXPress") !== 0) {
    throw new Error("Could not open a new window in " + path);
  }
  app.activateWithOptions(0);
}
