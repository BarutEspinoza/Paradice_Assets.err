// © 2026 Byleem Codex.
#include "escala.hpp"

namespace pm {

RealFit RealTable::parse_fit(const Json& j, const std::string& where) {
  RealFit f;
  if (j.is_num()) { f.valid = true; f.dim = 'h'; f.m = j.num(); }
  else if (j.is_object()) {
    for (const char* k : {"h", "l", "max"})
      if (const Json* v = j.find(k)) {
        if (!v->is_num()) throw Error(E_ASSET, where + "." + k + ": debe ser un número (metros)");
        f.valid = true; f.dim = k[0] == 'm' ? 'x' : k[0]; f.m = v->num();
      }
  }
  if (f.valid && !(f.m > 0)) throw Error(E_ASSET, where + ": el tamaño debe ser > 0");
  return f;
}

RealFit RealTable::fit_from_json(const Json& j) const { return parse_fit(j, "size_m"); }

RealTable::Node RealTable::parse_node(const Json& j, const std::string& where) {
  Node n;
  if (!j.is_object()) throw Error(E_ASSET, where + ": debe ser un objeto");
  n.fit = parse_fit(j, where);
  if (const Json* r = j.find("range")) {
    auto rd = [&](const char* k, bool& has, double* v) {
      if (const Json* a = r->find(k)) {
        if (!a->is_array() || a->size() != 2 || !a->at(0).is_num() || !a->at(1).is_num() || a->at(0).num() > a->at(1).num())
          throw Error(E_ASSET, where + ".range." + k + ": debe ser [min, max] en metros");
        has = true; v[0] = a->at(0).num(); v[1] = a->at(1).num();
      }
    };
    rd("h", n.range.has_h, n.range.h);
    rd("l", n.range.has_l, n.range.l);
    rd("max", n.range.has_x, n.range.x);
  }
  return n;
}

void RealTable::load_text(const std::string& text, const std::string& source) {
  Json j;
  std::string err;
  if (!Json::parse(text.data(), text.size(), j, err)) throw Error(E_PARSE, source + ": " + err);
  if (!j.is_object()) throw Error(E_ASSET, source + ": debe ser un objeto");
  entries_.clear(); recipes_.clear(); categories_.clear(); archetypes_.clear();
  pitch_ = j.get_num("camera_pitch_deg", 40.0);
  auto load = [&](const char* key, std::map<std::string, Node>& m) {
    if (const Json* s = j.find(key)) {
      if (!s->is_object()) throw Error(E_ASSET, source + ":" + key + ": debe ser un objeto");
      for (const auto& kv : s->members()) m[kv.first] = parse_node(kv.second, source + ":" + key + "." + kv.first);
    }
  };
  load("entries", entries_);
  load("recipes", recipes_);
  load("categories", categories_);
  load("archetypes", archetypes_);
  loaded_ = true;
}

static const RealFit kNoFit;
static const RealRange kNoRange;

RealFit RealTable::entry_fit(const std::string& id) const { auto i = entries_.find(id); return i == entries_.end() ? kNoFit : i->second.fit; }
RealFit RealTable::recipe_fit(const std::string& id) const { auto i = recipes_.find(id); return i == recipes_.end() ? kNoFit : i->second.fit; }
RealFit RealTable::archetype_fit(const std::string& n) const { auto i = archetypes_.find(n); return i == archetypes_.end() ? kNoFit : i->second.fit; }
RealRange RealTable::archetype_range(const std::string& n) const { auto i = archetypes_.find(n); return i == archetypes_.end() ? kNoRange : i->second.range; }
RealRange RealTable::entry_range(const std::string& id) const { auto i = entries_.find(id); return i == entries_.end() ? kNoRange : i->second.range; }
RealRange RealTable::recipe_range(const std::string& id) const { auto i = recipes_.find(id); return i == recipes_.end() ? kNoRange : i->second.range; }

RealFit RealTable::category_fit(const std::string& cat) const {
  std::string c = cat;
  for (;;) {
    auto i = categories_.find(c);
    if (i != categories_.end() && i->second.fit.valid) return i->second.fit;
    const size_t s = c.rfind('/');
    if (s == std::string::npos) return kNoFit;
    c.resize(s);
  }
}
RealRange RealTable::category_range(const std::string& cat) const {
  std::string c = cat;
  for (;;) {
    auto i = categories_.find(c);
    if (i != categories_.end() && i->second.range.any()) return i->second.range;
    const size_t s = c.rfind('/');
    if (s == std::string::npos) return kNoRange;
    c.resize(s);
  }
}

}  // namespace pm
