// © 2026 Byleem Codex.
// Plataforma macOS (WKWebView): paneles NSOpenPanel/NSSavePanel, Finder, rutas del usuario y menú de la app.
#import <Cocoa/Cocoa.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <mach-o/dyld.h>
#include <climits>
#include <cstdlib>
#include "platform.hpp"

namespace studio {
namespace plat {

static NSString* ns(const std::string& s) { return [NSString stringWithUTF8String:s.c_str()]; }
static std::string str(NSString* s) { return s ? std::string([s UTF8String]) : std::string(); }

static NSArray<UTType*>* types_from(const Filters& filters) {
  NSMutableArray<UTType*>* a = [NSMutableArray array];
  for (const auto& f : filters) {
    std::string pat = f.second;   // "*.json"
    const size_t dot = pat.find_last_of('.');
    if (dot == std::string::npos) continue;
    UTType* t = [UTType typeWithFilenameExtension:ns(pat.substr(dot + 1))];
    if (t) [a addObject:t];
  }
  return a;
}

std::string pick_folder(void*, const std::string& title, const std::string& initial) {
  @autoreleasepool {
    NSOpenPanel* p = [NSOpenPanel openPanel];
    p.canChooseFiles = NO;
    p.canChooseDirectories = YES;
    p.canCreateDirectories = YES;
    p.allowsMultipleSelection = NO;
    p.message = ns(title);
    if (!initial.empty()) p.directoryURL = [NSURL fileURLWithPath:ns(initial)];
    if ([p runModal] == NSModalResponseOK && p.URL) return str(p.URL.path);
  }
  return "";
}
std::string pick_open_file(void*, const std::string& title, const std::string& initial, const Filters& filters) {
  @autoreleasepool {
    NSOpenPanel* p = [NSOpenPanel openPanel];
    p.canChooseFiles = YES;
    p.canChooseDirectories = NO;
    p.allowsMultipleSelection = NO;
    p.message = ns(title);
    NSArray<UTType*>* t = types_from(filters);
    if (t.count) p.allowedContentTypes = t;
    if (!initial.empty()) p.directoryURL = [NSURL fileURLWithPath:ns(initial)];
    if ([p runModal] == NSModalResponseOK && p.URL) return str(p.URL.path);
  }
  return "";
}
std::string pick_save_file(void*, const std::string& title, const std::string& name, const Filters& filters) {
  @autoreleasepool {
    NSSavePanel* p = [NSSavePanel savePanel];
    p.message = ns(title);
    p.nameFieldStringValue = ns(name);
    p.canCreateDirectories = YES;
    NSArray<UTType*>* t = types_from(filters);
    if (t.count) p.allowedContentTypes = t;
    if ([p runModal] == NSModalResponseOK && p.URL) return str(p.URL.path);
  }
  return "";
}

bool open_folder(const std::string& path) {
  @autoreleasepool {
    return [[NSWorkspace sharedWorkspace] openURL:[NSURL fileURLWithPath:ns(path) isDirectory:YES]] == YES;
  }
}

std::string exe_dir() {
  char buf[PATH_MAX];
  uint32_t n = sizeof buf;
  if (_NSGetExecutablePath(buf, &n) != 0) return ".";
  char real[PATH_MAX];
  if (!realpath(buf, real)) return ".";
  std::string s(real);
  const size_t k = s.find_last_of('/');
  return k == std::string::npos ? "." : s.substr(0, k);
}
std::string documents_dir() {
  @autoreleasepool {
    NSArray* a = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    return a.count ? str(a[0]) : std::string(std::getenv("HOME") ? std::getenv("HOME") : "/tmp");
  }
}
std::string config_dir() {
  @autoreleasepool {
    NSArray* a = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES);
    return (a.count ? str(a[0]) : std::string(std::getenv("HOME") ? std::getenv("HOME") : "/tmp")) + "/Pixmotor Studio";
  }
}
std::string platform_name() { return "macOS"; }

void init_window(void*, const unsigned char*, size_t) {
  @autoreleasepool {
    // Menú mínimo: sin él no funcionan ⌘Q ni copiar/pegar en los campos de texto.
    NSMenu* bar = [[NSMenu alloc] init];
    NSMenuItem* appItem = [[NSMenuItem alloc] init];
    [bar addItem:appItem];
    NSMenu* app = [[NSMenu alloc] init];
    [app addItemWithTitle:@"Salir de Pixmotor Studio" action:@selector(terminate:) keyEquivalent:@"q"];
    appItem.submenu = app;
    NSMenuItem* editItem = [[NSMenuItem alloc] init];
    [bar addItem:editItem];
    NSMenu* edit = [[NSMenu alloc] initWithTitle:@"Edición"];
    [edit addItemWithTitle:@"Deshacer" action:@selector(undo:) keyEquivalent:@"z"];
    NSMenuItem* redo = [edit addItemWithTitle:@"Rehacer" action:@selector(redo:) keyEquivalent:@"Z"];
    redo.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift;
    [edit addItem:[NSMenuItem separatorItem]];
    [edit addItemWithTitle:@"Cortar" action:@selector(cut:) keyEquivalent:@"x"];
    [edit addItemWithTitle:@"Copiar" action:@selector(copy:) keyEquivalent:@"c"];
    [edit addItemWithTitle:@"Pegar" action:@selector(paste:) keyEquivalent:@"v"];
    [edit addItemWithTitle:@"Seleccionar todo" action:@selector(selectAll:) keyEquivalent:@"a"];
    editItem.submenu = edit;
    [NSApp setMainMenu:bar];
  }
}
}  // namespace plat
}  // namespace studio
