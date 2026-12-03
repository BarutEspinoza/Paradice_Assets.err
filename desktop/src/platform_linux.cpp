// © 2026 Byleem Codex.
// Plataforma Linux (GTK 3 / WebKitGTK).
#include <gdk-pixbuf/gdk-pixbuf.h>
#include <gtk/gtk.h>
#include <spawn.h>
#include <sys/wait.h>
#include <unistd.h>
#include <climits>
#include <cstdlib>
#include <thread>
#include "platform.hpp"

extern char** environ;

namespace studio {
namespace plat {

static std::string run_chooser(void* window, GtkFileChooserAction action, const std::string& title, const std::string& initial,
                               const std::string& suggested, const Filters& filters) {
  GtkWindow* parent = window ? GTK_WINDOW(window) : nullptr;
  const bool save = action == GTK_FILE_CHOOSER_ACTION_SAVE;
  GtkWidget* dlg = gtk_file_chooser_dialog_new(title.c_str(), parent, action, "_Cancelar", GTK_RESPONSE_CANCEL,
                                               save ? "_Guardar" : "_Elegir", GTK_RESPONSE_ACCEPT, nullptr);
  if (save) {
    gtk_file_chooser_set_do_overwrite_confirmation(GTK_FILE_CHOOSER(dlg), TRUE);
    gtk_file_chooser_set_current_name(GTK_FILE_CHOOSER(dlg), suggested.c_str());
  }
  if (!initial.empty()) gtk_file_chooser_set_current_folder(GTK_FILE_CHOOSER(dlg), initial.c_str());
  for (const auto& f : filters) {
    GtkFileFilter* ff = gtk_file_filter_new();
    gtk_file_filter_set_name(ff, f.first.c_str());
    gtk_file_filter_add_pattern(ff, f.second.c_str());
    gtk_file_chooser_add_filter(GTK_FILE_CHOOSER(dlg), ff);
  }
  std::string out;
  if (gtk_dialog_run(GTK_DIALOG(dlg)) == GTK_RESPONSE_ACCEPT) {
    char* fn = gtk_file_chooser_get_filename(GTK_FILE_CHOOSER(dlg));
    if (fn) { out = fn; g_free(fn); }
  }
  gtk_widget_destroy(dlg);
  while (gtk_events_pending()) gtk_main_iteration();
  return out;
}

std::string pick_folder(void* window, const std::string& title, const std::string& initial) {
  return run_chooser(window, GTK_FILE_CHOOSER_ACTION_SELECT_FOLDER, title.empty() ? "Elegir carpeta" : title, initial, "", {});
}
std::string pick_open_file(void* window, const std::string& title, const std::string& initial, const Filters& filters) {
  return run_chooser(window, GTK_FILE_CHOOSER_ACTION_OPEN, title.empty() ? "Abrir" : title, initial, "", filters);
}
std::string pick_save_file(void* window, const std::string& title, const std::string& suggested_name, const Filters& filters) {
  return run_chooser(window, GTK_FILE_CHOOSER_ACTION_SAVE, title.empty() ? "Guardar" : title, "", suggested_name, filters);
}

bool open_folder(const std::string& path) {
  pid_t pid = 0;
  char* argv[] = {const_cast<char*>("xdg-open"), const_cast<char*>(path.c_str()), nullptr};
  if (posix_spawnp(&pid, "xdg-open", nullptr, nullptr, argv, environ) != 0) return false;
  std::thread([pid] { int st = 0; waitpid(pid, &st, 0); }).detach();
  return true;
}

std::string exe_dir() {
  char buf[PATH_MAX];
  const ssize_t n = readlink("/proc/self/exe", buf, sizeof buf - 1);
  if (n <= 0) return ".";
  buf[n] = 0;
  std::string s(buf);
  const size_t k = s.find_last_of('/');
  return k == std::string::npos ? "." : s.substr(0, k);
}
static std::string home() {
  const char* h = std::getenv("HOME");
  return h && *h ? h : "/tmp";
}
std::string documents_dir() {
  const char* x = std::getenv("XDG_DOCUMENTS_DIR");
  if (x && *x) return x;
  return home() + "/Documents";
}
std::string config_dir() {
  const char* x = std::getenv("XDG_CONFIG_HOME");
  return (x && *x ? std::string(x) : home() + "/.config") + "/pixmotor-studio";
}
std::string platform_name() { return "Linux"; }

void init_window(void* window, const unsigned char* png, size_t size) {
  if (!window || !png || !size) return;
  GdkPixbufLoader* l = gdk_pixbuf_loader_new();
  if (gdk_pixbuf_loader_write(l, png, size, nullptr) && gdk_pixbuf_loader_close(l, nullptr)) {
    GdkPixbuf* pb = gdk_pixbuf_loader_get_pixbuf(l);
    if (pb) gtk_window_set_icon(GTK_WINDOW(window), pb);
  }
  g_object_unref(l);
}
}  // namespace plat
}  // namespace studio
