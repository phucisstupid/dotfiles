#import <AppKit/AppKit.h>
#import <ApplicationServices/ApplicationServices.h>
#include <string.h>

static int fail(NSString *message) {
  fprintf(stderr, "open-new-window: %s\n", message.UTF8String);
  return EXIT_FAILURE;
}

static NSURL *terminalURL(NSWorkspace *workspace, NSString *name) {
  if (name.isAbsolutePath) return [NSURL fileURLWithPath:name];

  // TERMINAL can be an app name. The newer lookup requires a bundle ID.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
  NSString *path = [workspace fullPathForApplication:name];
#pragma clang diagnostic pop
  return path ? [NSURL fileURLWithPath:path] : nil;
}

static BOOL openGhosttyWindow(void) {
  // Ghostty can read the folder after we exit. Reuse one named pasteboard so
  // consecutive shortcuts never clear a request that is still in flight.
  NSPasteboard *board = [NSPasteboard pasteboardWithName:@"dotfiles.aerospace.ghostty-home"];
  NSURL *home = [NSURL fileURLWithPath:NSHomeDirectory() isDirectory:YES];
  if (![[board stringForType:NSPasteboardTypeFileURL] isEqualToString:home.absoluteString]) {
    [board clearContents];
    if (![board writeObjects:@[ home ]]) return NO;
  }
  return NSPerformService(@"New Ghostty Window Here", board);
}

static id findNewWindow(id element, NSArray *attributes) {
  // Fetch all four attributes in one round trip to the target app.
  CFArrayRef result = NULL;
  if (AXUIElementCopyMultipleAttributeValues((__bridge AXUIElementRef)element,
                                             (__bridge CFArrayRef)attributes, 0,
                                             &result) != kAXErrorSuccess)
    return nil;

  NSArray *values = CFBridgingRelease(result);
  if (([values[0] isEqual:@"n"] || [values[0] isEqual:@"N"]) &&
      [values[1] isEqual:@(kAXMenuItemModifierNone)] && [values[2] isEqual:@YES]) {
    return element;
  }

  // Unsupported attributes can be AX errors or null.
  if ([values[3] isKindOfClass:NSArray.class]) {
    for (id child in values[3]) {
      id item = findNewWindow(child, attributes);
      if (item) return item;
    }
  }
  return nil;
}

static int pressNewWindow(NSRunningApplication *app) {
  NSDictionary *options = @{(__bridge NSString *)kAXTrustedCheckOptionPrompt : @YES};
  if (!AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options)) {
    return fail(@"Allow Accessibility access to open a new window");
  }

  AXUIElementRef target = AXUIElementCreateApplication(app.processIdentifier);
  CFTypeRef menu = NULL;
  AXUIElementCopyAttributeValue(target, kAXMenuBarAttribute, &menu);
  CFRelease(target);
  if (!menu) return fail(@"Could not read the app's menu bar");

  NSArray *attributes =
      @[ @"AXMenuItemCmdChar", @"AXMenuItemCmdModifiers", @"AXEnabled", @"AXChildren" ];
  id item = findNewWindow(CFBridgingRelease(menu), attributes);
  if (!item) return fail(@"No enabled Command-N menu item");
  if (AXUIElementPerformAction((__bridge AXUIElementRef)item, kAXPressAction) != kAXErrorSuccess) {
    return fail(@"Could not open a new window");
  }
  [app activateWithOptions:0];
  return EXIT_SUCCESS;
}

static int openNewWindow(NSRunningApplication *app, BOOL ghostty) {
  if (ghostty && openGhosttyWindow()) return EXIT_SUCCESS;
  return pressNewWindow(app);
}

int main(int argc, const char *argv[]) {
  // Pay the first execution cost without launching an app or touching a pasteboard.
  if (argc == 2 && strcmp(argv[1], "--warm-up") == 0) return EXIT_SUCCESS;

  @autoreleasepool {
    NSWorkspace *workspace = NSWorkspace.sharedWorkspace;
    BOOL browser = argc == 1;
    NSURL *url =
        browser
            ? [workspace URLForApplicationToOpenURL:[NSURL URLWithString:@"https://example.com"]]
            : terminalURL(workspace, @(argv[1]));
    if (!url) return fail(browser ? @"No default web browser found" : @"Terminal app not found");
    NSString *bundleID = [NSBundle bundleWithURL:url].bundleIdentifier;
    if (!bundleID) return fail(@"App has no bundle identifier");

    BOOL helium = browser && [bundleID isEqualToString:@"net.imput.helium"];
    BOOL ghostty = [bundleID isEqualToString:@"com.mitchellh.ghostty"];
    if (!helium) {
      NSRunningApplication *app =
          [NSRunningApplication runningApplicationsWithBundleIdentifier:bundleID].firstObject;
      if (app) return openNewWindow(app, ghostty);
    }

    NSWorkspaceOpenConfiguration *config = NSWorkspaceOpenConfiguration.configuration;
    if (helium) {
      // Helium forwards the request to its running instance.
      config.createsNewApplicationInstance = YES;
      config.arguments = @[ @"--new-window" ];
    } else if (ghostty) {
      // Restoring a session skips Ghostty's initial window. Use the service
      // in both cases so a clean launch doesn't create a second window.
      config.arguments = @[ @"--initial-window=false" ];
    }

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
                     exit(fail(@"Timed out waiting for application launch"));
                   });

    [workspace openApplicationAtURL:url
                      configuration:config
                  completionHandler:^(NSRunningApplication *app, NSError *error) {
                    if (error) exit(fail(error.localizedDescription));
                    if (!ghostty) exit(EXIT_SUCCESS);
                    // NSWorkspace completes on a concurrent queue. Use AppKit on the main thread.
                    dispatch_async(dispatch_get_main_queue(), ^{
                      exit(openNewWindow(app, YES));
                    });
                  }];
    CFRunLoopRun();
  }
}
