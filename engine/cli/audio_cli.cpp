// © 2026 Byleem Codex.
// pixmotor-cli audio render|batch|validate.
#include "audio_cli.hpp"

#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <mutex>
#include <set>
#ifdef PIXMOTOR_THREADS
#include <thread>
#endif

#include "audio/audio.hpp"

using namespace pm;
namespace fs = std::filesystem;

namespace {

struct Job {
  audio::RecipeFile file;
  audio::RecipeInfo info;
  int variants = 1;
  std::vector<double> seconds;
};

std::string wav_name(const std::string& id, int v) {
  char n[24];
  std::snprintf(n, sizeof n, "_%02d.wav", v + 1);
  return id + n;
}

void run_parallel(size_t count, int jobs, const std::function<void(size_t)>& fn) {
#ifdef PIXMOTOR_THREADS
  if (jobs <= 0) jobs = (int)std::thread::hardware_concurrency();
  if (jobs > 1 && count > 1) {
    std::atomic<size_t> next{0};
    std::vector<std::thread> pool;
    for (int t = 0; t < jobs && (size_t)t < count; t++)
      pool.emplace_back([&] { for (size_t i; (i = next++) < count;) fn(i); });
    for (auto& t : pool) t.join();
    return;
  }
#endif
  (void)jobs;
  for (size_t i = 0; i < count; i++) fn(i);
}

}  // namespace

int cmd_audio(const std::string& sub, const std::string& target, const AudioOptions& opt) {
  if (sub != "render" && sub != "batch" && sub != "validate")
    throw Error(E_ARG, "audio espera un subcomando: render, batch, validate");
  std::string src = target;
  if (src.empty()) {
    if (sub != "validate") throw Error(E_ARG, "audio " + sub + " necesita una receta o directorio");
    src = opt.catalog + "/sonidos/recetas";
  }
  // "render" admite la ruta o el id de una receta del catálogo.
  std::error_code ec;
  std::vector<audio::RecipeFile> files;
  if (sub == "render" && !fs::exists(fs::u8path(src), ec)) {
    for (auto& f : audio::load_recipes(opt.catalog + "/sonidos/recetas"))
      if (f.json.get_str("id", "") == target) files.push_back(f);
    if (files.empty()) throw Error(E_NOTFOUND, "no hay receta \"" + target + "\"");
  } else {
    files = audio::load_recipes(src);
  }
  if (sub == "render" && files.size() != 1) throw Error(E_ARG, "render admite una sola receta (usa batch)");
  if (files.empty()) throw Error(E_NOTFOUND, "no hay recetas en " + src);

  std::vector<std::string> errors;
  std::vector<Job> jobs;
  std::set<std::string> ids;
  for (auto& f : files) {
    try {
      Job j;
      j.info = audio::recipe_info(f.json);
      if (!ids.insert(j.info.id).second) throw Error(E_ASSET, f.path + ": id duplicado " + j.info.id);
      j.variants = opt.variants > 0 ? opt.variants : j.info.variants;
      j.seconds.assign((size_t)j.variants, 0);
      j.file = std::move(f);
      jobs.push_back(std::move(j));
    } catch (const Error& e) {
      errors.push_back(f.path + ": " + e.what());
    }
  }
  const bool write = sub != "validate";
  if (write && opt.out.empty()) throw Error(E_ARG, "falta --out DIR");
  std::vector<std::pair<size_t, int>> work;
  for (size_t i = 0; i < jobs.size(); i++) {
    if (write) fs::create_directories(fs::u8path(opt.out) / fs::u8path(jobs[i].file.subdir));
    for (int v = 0; v < jobs[i].variants; v++) work.push_back({i, v});
  }
  std::mutex mu;
  run_parallel(work.size(), opt.jobs, [&](size_t w) {
    Job& j = jobs[work[w].first];
    const int v = work[w].second;
    try {
      const audio::Sound s = audio::render(j.file.json, opt.seed, v);
      j.seconds[(size_t)v] = s.seconds();
      if (write) {
        const std::vector<uint8_t> wav = audio::encode_wav(s);
        const fs::path p = fs::u8path(opt.out) / fs::u8path(j.file.subdir) / wav_name(j.info.id, v);
        std::ofstream f(p, std::ios::binary);
        f.write((const char*)wav.data(), (std::streamsize)wav.size());
        if (!f) throw Error(E_IO, "no se pudo escribir " + p.u8string());
      }
      for (const std::string& problem : audio::check_sound(s)) {
        std::lock_guard<std::mutex> lock(mu);
        errors.push_back(wav_name(j.info.id, v) + ": " + problem);
      }
    } catch (const std::exception& e) {
      std::lock_guard<std::mutex> lock(mu);
      errors.push_back(j.file.path + " (variante " + std::to_string(v + 1) + "): " + e.what());
    }
  });
  if (sub == "batch") {
    Json list = Json::array();
    for (const Job& j : jobs) {
      Json e = Json::object(), names = Json::array(), secs = Json::array();
      for (int v = 0; v < j.variants; v++) {
        names.push((j.file.subdir.empty() ? "" : j.file.subdir + "/") + wav_name(j.info.id, v));
        secs.push(j.seconds[(size_t)v]);
      }
      e.set("id", j.info.id);
      e.set("categoria", j.info.category);
      e.set("loop", j.info.loop);
      e.set("archivos", names);
      e.set("segundos", secs);
      list.push(e);
    }
    Json m = Json::object();
    m.set("semilla", Json::uint(opt.seed));
    m.set("sonidos", list);
    std::ofstream f(fs::u8path(opt.out) / "sonidos.json", std::ios::binary);
    f << m.dump(1) << "\n";
  }
  for (const std::string& e : errors) std::fprintf(stderr, "error: %s\n", e.c_str());
  std::printf("audio %s: %zu recetas, %zu sonidos, %zu problemas%s%s\n", sub.c_str(), jobs.size(), work.size(), errors.size(),
              write ? " -> " : "", write ? opt.out.c_str() : "");
  return errors.empty() ? 0 : 1;
}
